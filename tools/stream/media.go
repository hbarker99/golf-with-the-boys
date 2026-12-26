package main

import (
	"bufio"
	"encoding/binary"
	"fmt"
	"io"
	"log"
	"math"
	"net"
	"os/exec"
	"strings"
	"sync"
	"time"

	"github.com/pion/rtp"
	"github.com/pion/webrtc/v4"
)

// The picture and the sound are each made once, by ffmpeg, and the same packets go to
// everybody. So another device costs upload, but no more work for this computer.

type picture struct {
	ffmpeg  string
	source  string // window, game, x11 or test
	target  string // what the window's program is called, or which X display
	encoder string // the first of these that works is kept: h264_qsv,h264_nvenc,…
	width   int
	height  int
	fps     int
	kbit    int

	tried int
	// Asks the game to send its own pictures.
	ask func()
}

func (p picture) args(port int) []string {
	args := []string{"-hide_banner", "-loglevel", "warning", "-fflags", "nobuffer", "-flags", "low_delay"}
	size := fmt.Sprintf("%dx%d", p.width, p.height)
	// Bars at the sides rather than a stretched picture. The page can hide bars, but not squashed golfers.
	fit := fmt.Sprintf("fps=%d,scale=%d:%d:force_original_aspect_ratio=decrease:flags=fast_bilinear,pad=%d:%d:(ow-iw)/2:(oh-ih)/2", p.fps, p.width, p.height, p.width, p.height)
	switch p.source {
	case "window":
		grab := fmt.Sprintf("gfxcapture=window_exe='%s':width=%d:height=%d:resize_mode=scale_aspect:max_framerate=%d:capture_cursor=0,hwdownload,format=bgra,fps=%d,format=nv12",
			p.target, p.width, p.height, p.fps, p.fps)
		args = append(args, "-filter_complex", grab)
	case "game":
		// Whenever the game has one ready, so the clock on the wall says when it was.
		args = append(args, "-use_wallclock_as_timestamps", "1", "-f", "rawvideo", "-pix_fmt", "rgba", "-s", size, "-framerate", fmt.Sprint(p.fps),
			"-i", "pipe:0", "-vf", "format=nv12", "-fps_mode", "vfr")
	case "x11":
		args = append(args, "-f", "x11grab", "-draw_mouse", "0", "-framerate", fmt.Sprint(p.fps), "-i", p.target, "-vf", fit+",format=nv12")
	default:
		args = append(args, "-re", "-f", "lavfi", "-i", fmt.Sprintf("testsrc2=s=%s:r=%d", size, p.fps), "-vf", "format=nv12")
	}
	encoder, _, _ := strings.Cut(p.encoder, ",")
	args = append(args, "-an", "-c:v", encoder)
	switch encoder {
	case "libx264":
		args = append(args, "-preset", "ultrafast", "-tune", "zerolatency", "-profile:v", "baseline", "-pix_fmt", "yuv420p")
	case "h264_qsv":
		args = append(args, "-preset", "veryfast", "-async_depth", "1", "-look_ahead", "0", "-profile:v", "baseline", "-forced_idr", "1")
	case "h264_nvenc":
		args = append(args, "-preset", "p2", "-tune", "ull", "-zerolatency", "1", "-rc", "cbr", "-profile:v", "baseline", "-forced-idr", "1")
	case "h264_amf":
		args = append(args, "-usage", "ultralowlatency", "-rc", "cbr", "-profile:v", "constrained_baseline")
	case "h264_mf":
		args = append(args, "-hw_encoding", "1", "-scenario", "display_remoting", "-rate_control", "cbr")
	}
	rate := fmt.Sprintf("%dk", p.kbit)
	// Without localaddr ffmpeg listens on the whole network, and Windows asks about that.
	return append(args, "-bf", "0", "-b:v", rate, "-maxrate", rate, "-bufsize", fmt.Sprintf("%dk", p.kbit/6),
		// Somebody who joins, or whose picture broke, waits for one of these.
		"-g", fmt.Sprint(p.fps),
		"-bsf:v", "dump_extra=freq=keyframe",
		"-f", "rtp", fmt.Sprintf("rtp://127.0.0.1:%d?pkt_size=1200&localaddr=127.0.0.1", port))
}

// What to try after ffmpeg gave up at once: the next encoder, for computers that don't
// have the first. If it was the window that couldn't be filmed, the game sends its own
// pictures instead, which costs it some speed.
func (p *picture) next(said string) {
	p.tried++
	all := strings.Count(p.encoder, ",") + 1
	blind := strings.Contains(said, "gfxcapture") || strings.Contains(said, "CreateFreeThreaded") || strings.Contains(said, "No such filter")
	if p.source == "window" && p.ask != nil && (blind || p.tried >= all) {
		log.Print("can't film the window, so the game sends its pictures")
		p.source, p.fps, p.tried = "game", min(p.fps, 30), 0
		p.width, p.height, p.kbit = 1280, 720, min(p.kbit, 6000)
		p.ask()
		return
	}
	if first, rest, more := strings.Cut(p.encoder, ","); more {
		p.encoder = rest + "," + first
	}
}

// Keeps an ffmpeg going and passes its packets on, joined up so that a new ffmpeg
// looks like the old one carrying on.
type feed struct {
	name  string
	track *webrtc.TrackLocalStaticRTP
	port  int
	rate  uint32 // timestamps a second

	lock  sync.Mutex
	stdin io.WriteCloser
	kill  func()
	args  func(port int) []string
	bin   string
	ended bool
	// Something to try differently after failing straight away.
	other func(said string)
	// Somebody else who wants the packets.
	also func(packet *rtp.Packet)

	packets uint64
	last    time.Time
}

func newFeed(name, bin string, track *webrtc.TrackLocalStaticRTP, rate uint32, args func(int) []string, also func(*rtp.Packet)) (*feed, error) {
	socket, err := net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1)})
	if err != nil {
		return nil, err
	}
	// A whole picture arrives at once.
	_ = socket.SetReadBuffer(8 << 20)
	made := &feed{name: name, bin: bin, track: track, rate: rate, args: args, also: also, port: socket.LocalAddr().(*net.UDPAddr).Port}
	go made.forward(socket)
	return made, nil
}

func (f *feed) forward(socket *net.UDPConn) {
	buffer := make([]byte, 2048)
	var from uint32
	var seqGap uint16
	var timeGap uint32
	var seq uint16
	var stamp uint32
	started := false
	for {
		size, err := socket.Read(buffer)
		if err != nil {
			return
		}
		var packet rtp.Packet
		if packet.Unmarshal(buffer[:size]) != nil || packet.Version != 2 || packet.PayloadType >= 72 && packet.PayloadType <= 76 {
			continue
		}
		if !started || packet.SSRC != from {
			if started {
				away := time.Since(f.last)
				seqGap = seq + 1 - packet.SequenceNumber
				timeGap = stamp + uint32(away.Seconds()*float64(f.rate)) + 1 - packet.Timestamp
			}
			started = true
			from = packet.SSRC
		}
		packet.SequenceNumber += seqGap
		packet.Timestamp += timeGap
		seq, stamp = packet.SequenceNumber, packet.Timestamp
		f.lock.Lock()
		f.packets++
		f.last = time.Now()
		f.lock.Unlock()
		// Devices that have gone are not a problem of this packet.
		_ = f.track.WriteRTP(&packet)
		if f.also != nil {
			f.also(&packet)
		}
	}
}

// Runs until stop. If ffmpeg gives up, it is started again a little later.
func (f *feed) run(problem func(string)) {
	failed := 0
	for wait := time.Second / 2; ; {
		f.lock.Lock()
		if f.ended {
			f.lock.Unlock()
			return
		}
		command := exec.Command(f.bin, f.args(f.port)...)
		hideWindow(command)
		stdin, _ := command.StdinPipe()
		errors, _ := command.StderrPipe()
		err := command.Start()
		if err == nil {
			f.stdin = stdin
			f.kill = func() { _ = command.Process.Kill() }
		}
		f.lock.Unlock()
		began := time.Now()
		said, all := "", ""
		if err == nil {
			lines := bufio.NewScanner(errors)
			for lines.Scan() {
				said = lines.Text()
				all += said + "\n"
				log.Printf("%s: %s", f.name, said)
			}
			err = command.Wait()
		}
		f.lock.Lock()
		f.stdin = nil
		ended := f.ended
		f.lock.Unlock()
		if ended {
			return
		}
		if time.Since(began) > 10*time.Second {
			wait = time.Second / 4
			failed = 0
		} else {
			failed++
			log.Printf("%s stopped: %v", f.name, err)
			if f.other != nil {
				f.other(all)
			}
			if failed%5 == 0 {
				problem(strings.TrimSpace(fmt.Sprintf("%v. %s", err, said)))
			}
		}
		time.Sleep(wait)
		wait = min(wait*3/2, 5*time.Second)
	}
}

// The latest picture goes in as soon as ffmpeg has room. Older ones are dropped, because
// a late picture is worse than none.
func (f *feed) latest() func([]byte) {
	waiting := make(chan []byte, 1)
	go func() {
		for each := range waiting {
			f.write(each)
		}
	}()
	return func(body []byte) {
		select {
		case <-waiting:
		default:
		}
		waiting <- body
	}
}

// It worked, and then there was nothing for a while.
func (f *feed) stuck() bool {
	f.lock.Lock()
	defer f.lock.Unlock()
	return f.packets > 0 && time.Since(f.last) > 2*time.Second
}

func (f *feed) steady() bool {
	f.lock.Lock()
	defer f.lock.Unlock()
	return time.Since(f.last) < time.Second
}

func (f *feed) restart() {
	f.lock.Lock()
	defer f.lock.Unlock()
	if f.kill != nil {
		f.kill()
	}
}

func (f *feed) stop() {
	f.lock.Lock()
	f.ended = true
	f.lock.Unlock()
	f.restart()
}

// The game's sound comes a picture at a time, and not at all while it is quiet or busy.
// ffmpeg gets it at an even pace, with silence in the holes.
type steady struct {
	lock    sync.Mutex
	waiting []byte
	playing bool
}

func (s *steady) add(sound []byte) {
	s.lock.Lock()
	defer s.lock.Unlock()
	for at := 0; at+4 <= len(sound); at += 4 {
		value := math.Float32frombits(binary.LittleEndian.Uint32(sound[at:]))
		s.waiting = binary.LittleEndian.AppendUint16(s.waiting, uint16(int16(max(-1, min(1, value))*32767)))
	}
}

func (s *steady) run(rate int, write func([]byte)) {
	const step = 10 * time.Millisecond
	piece := rate / 100 * 4
	began := time.Now()
	for n := 1; ; n++ {
		time.Sleep(time.Until(began.Add(time.Duration(n) * step)))
		out := make([]byte, piece)
		s.lock.Lock()
		if len(s.waiting) > 12*piece {
			// Fallen behind. Skip to what is happening now.
			s.waiting = append([]byte(nil), s.waiting[len(s.waiting)-4*piece:]...)
		}
		if !s.playing {
			s.playing = len(s.waiting) >= 3*piece
		}
		if s.playing {
			s.waiting = s.waiting[copy(out, s.waiting):]
			s.playing = len(s.waiting) > 0
		}
		s.lock.Unlock()
		write(out)
	}
}

func (f *feed) write(samples []byte) {
	f.lock.Lock()
	to := f.stdin
	f.lock.Unlock()
	if to != nil {
		_, _ = to.Write(samples)
	}
}

func soundArgs(rate int) func(int) []string {
	return func(port int) []string {
		return []string{"-hide_banner", "-loglevel", "warning", "-fflags", "nobuffer", "-probesize", "32", "-analyzeduration", "0",
			"-f", "s16le", "-ar", fmt.Sprint(rate), "-ch_layout", "stereo", "-i", "pipe:0",
			"-ar", "48000", "-c:a", "libopus", "-application", "lowdelay", "-frame_duration", "10", "-b:a", "96k", "-vbr", "off",
			"-flush_packets", "1", "-f", "rtp", fmt.Sprintf("rtp://127.0.0.1:%d?localaddr=127.0.0.1", port)}
	}
}
