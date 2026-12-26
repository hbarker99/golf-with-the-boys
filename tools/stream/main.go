// golfstream shows the game to web browsers and hands their controllers back to it.
//
// The game starts it and it stops with the game. It never touches the computer's own
// keyboard, mouse or controllers: what players press only ever goes to the game.
package main

import (
	"bufio"
	"embed"
	"encoding/json"
	"flag"
	"io"
	"io/fs"
	"log"
	"net"
	"net/http"
	"os"
	"os/exec"
	"regexp"
	"strings"
	"sync/atomic"
	"time"

	"github.com/pion/webrtc/v4"
)

//go:embed web
var pages embed.FS

func main() {
	game := flag.String("game", "", "where the game is listening, such as 127.0.0.1:5000")
	listen := flag.String("listen", "127.0.0.1:0", "where the web page is served")
	code := flag.String("code", "", "what players have to type in")
	tunnel := flag.String("tunnel", "", "cloudflared, for a link that works from anywhere")
	servers := flag.String("ice", "", "a JSON file with more STUN or TURN servers")
	rate := flag.Int("rate", 44100, "samples a second in the game's sound")
	var p picture
	flag.StringVar(&p.ffmpeg, "ffmpeg", "ffmpeg", "ffmpeg")
	flag.StringVar(&p.source, "source", "window", "window, game, x11 or test")
	flag.StringVar(&p.target, "target", "", "the window's program, or the X display")
	flag.StringVar(&p.encoder, "encoder", "h264_qsv,h264_nvenc,h264_amf,h264_mf,libx264", "ffmpeg's names for the encoders to try, in order")
	flag.IntVar(&p.width, "width", 1920, "")
	flag.IntVar(&p.height, "height", 1080, "")
	flag.IntVar(&p.fps, "fps", 60, "")
	flag.IntVar(&p.kbit, "kbit", 10000, "for each device")
	near := flag.Bool("near", false, "only for this computer, for tests")
	knock := flag.Bool("router", true, "ask the router to let the picture through while this runs")
	round := flag.Bool("round", false, "send the picture through the tunnel when there is no straight way. Not allowed on Cloudflare's free one")
	diary := flag.String("log", "", "a file to keep notes in")
	flag.Parse()
	if *diary != "" {
		if file, err := os.Create(*diary); err == nil {
			log.SetOutput(io.MultiWriter(file, os.Stderr))
		}
	}
	// Not in the arguments, which other programs can read.
	token := os.Getenv("GOLF_TOKEN")
	if len(*code) < 4 {
		log.Fatal("the code is too short")
	}

	var to *link
	if *game != "" {
		var err error
		if to, err = dialGame(*game, token); err != nil {
			log.Fatal(err)
		}
	}
	tell := func(message map[string]any) {
		if to != nil {
			_ = to.send(message)
		}
	}
	fail := func(err error) {
		if err != nil {
			tell(map[string]any{"t": "problem", "what": "start", "text": err.Error()})
			log.Fatal(err)
		}
	}
	var troubled atomic.Bool
	problem := func(what string) func(string) {
		return func(text string) {
			log.Printf("%s: %s", what, text)
			troubled.Store(what == "picture" || troubled.Load())
			tell(map[string]any{"t": "problem", "what": what, "text": text})
		}
	}

	ice := []webrtc.ICEServer{{URLs: []string{"stun:stun.cloudflare.com:3478", "stun:stun.l.google.com:19302"}}}
	if *near {
		ice = nil
	}
	if *servers != "" {
		body, err := os.ReadFile(*servers)
		fail(err)
		var more []webrtc.ICEServer
		fail(json.Unmarshal(body, &more))
		ice = append(ice, more...)
	}
	var way *door
	if *knock && !*near {
		var err error
		if way, err = openDoor(nil, note()); err != nil {
			log.Printf("router: %v", err)
		} else {
			log.Print("router: open")
		}
	}
	video, err := webrtc.NewTrackLocalStaticRTP(videoKind(nil), "picture", "picture")
	fail(err)
	// Its own stream, or the browser holds the picture back to match the sound.
	sound, err := webrtc.NewTrackLocalStaticRTP(soundKind(), "sound", "sound")
	fail(err)
	h, err := newHouse(strings.ToUpper(*code), ice, *near, way, to, video, sound)
	fail(err)
	h.film = newFilm(*rate)
	h.round = *round

	eyes, err := newFeed("picture", p.ffmpeg, video, 90000, func(port int) []string { return p.args(port) }, h.film.packet)
	fail(err)
	ears, err := newFeed("sound", p.ffmpeg, sound, 48000, soundArgs(*rate), nil)
	fail(err)
	p.ask = func() { tell(map[string]any{"t": "film", "width": p.width, "height": p.height, "fps": p.fps}) }
	if p.source == "game" {
		p.fps = min(p.fps, 30)
		p.width, p.height = min(p.width, 1280), min(p.height, 720)
		p.ask()
	}
	eyes.other = p.next
	go eyes.run(problem("picture"))
	go ears.run(problem("sound"))
	heard := &steady{}
	go heard.run(*rate, func(samples []byte) {
		h.film.samples(samples)
		ears.write(samples)
	})

	files, _ := fs.Sub(pages, "web")
	mux := http.NewServeMux()
	mux.HandleFunc("/ws", h.serve)
	mux.HandleFunc("/film", h.serveFilm)
	mux.Handle("/", http.FileServer(http.FS(files)))
	port, err := net.Listen("tcp", *listen)
	fail(err)
	server := &http.Server{Handler: headers(mux), ReadHeaderTimeout: 10 * time.Second}
	go func() { fail(server.Serve(port)) }()
	local := "http://" + port.Addr().String()
	log.Printf("page at %s", local)
	tell(map[string]any{"t": "ready", "local": local, "tunnel": *tunnel != ""})

	var open *exec.Cmd
	if *tunnel != "" {
		open = openTunnel(*tunnel, local, func(address string) { tell(map[string]any{"t": "open", "address": address}) }, problem("link"))
	}
	go watchQuality(h, eyes, &p, tell)
	go func() {
		// A window that is minimised isn't drawn, and nobody gets an error about it.
		still := false
		for range time.Tick(time.Second) {
			if now := eyes.stuck(); now != still {
				still = now
				log.Printf("no new pictures: %v", still)
				whole, _ := json.Marshal(map[string]any{"t": "still", "on": still})
				h.spread("still", whole, "")
			}
		}
	}()
	go func() {
		// Says so when the picture is back.
		for range time.Tick(2 * time.Second) {
			if troubled.Load() && eyes.steady() && troubled.CompareAndSwap(true, false) {
				tell(map[string]any{"t": "fine"})
			}
		}
	}()

	stop := func() {
		if way != nil {
			way.shut()
		}
		eyes.stop()
		ears.stop()
		if open != nil && open.Process != nil {
			_ = open.Process.Kill()
		}
	}
	if to == nil {
		select {}
	}
	show := eyes.latest()
	_ = to.listen(func(parts map[string]json.RawMessage) {
		var kind, device string
		_ = json.Unmarshal(parts["t"], &kind)
		_ = json.Unmarshal(parts["to"], &device)
		switch kind {
		case "kick":
			h.kick(device)
		case "":
		default:
			whole, _ := json.Marshal(parts)
			h.spread(kind, whole, device)
		}
	}, heard.add, func(body []byte) {
		if len(body) == p.width*p.height*4 {
			show(body)
		}
	})
	stop()
}

func headers(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Security-Policy", "default-src 'self'; connect-src 'self' ws: wss:; img-src 'self' data:; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'")
		w.Header().Set("X-Content-Type-Options", "nosniff")
		// The code is in the link.
		w.Header().Set("Referrer-Policy", "no-referrer")
		w.Header().Set("Cache-Control", "no-cache")
		next.ServeHTTP(w, r)
	})
}

var tunnelAddress = regexp.MustCompile(`https://[a-z0-9-]+\.trycloudflare\.com`)

func openTunnel(bin, local string, found func(string), problem func(string)) *exec.Cmd {
	command := exec.Command(bin, "tunnel", "--no-autoupdate", "--url", local)
	hideWindow(command)
	out, _ := command.StderrPipe()
	if err := command.Start(); err != nil {
		problem("The link to the outside world didn't start: " + err.Error())
		return nil
	}
	go func() {
		address := ""
		ready := false
		lines := bufio.NewScanner(out)
		for lines.Scan() {
			line := lines.Text()
			if at := tunnelAddress.FindString(line); at != "" && address == "" && !strings.Contains(at, "//api.") {
				address = at
			}
			ready = ready || strings.Contains(line, "Registered tunnel connection")
			if address != "" && ready {
				log.Printf("open at %s", address)
				go showWhenThere(address, found)
				ready = false
				address = "-"
			}
			if strings.Contains(line, " ERR ") {
				log.Printf("tunnel: %s", line)
			}
		}
		_ = command.Wait()
		problem("The link to the outside world closed.")
	}()
	return command
}

// When a device keeps losing packets, everyone's picture gets a bit lighter. It is the
// same picture for all of them, so it can't be done for one.
func watchQuality(h *house, eyes *feed, p *picture, tell func(map[string]any)) {
	bad := 0
	for range time.Tick(time.Second) {
		who, loss := h.worst()
		if loss > 0.1 {
			bad += 2
		} else if loss > 0.05 {
			bad++
		} else {
			bad = 0
		}
		if bad >= 6 && p.kbit > 1500 {
			bad = -4
			p.kbit = max(1500, p.kbit*2/3)
			if p.kbit < 5000 && p.width > 1280 {
				// Few details, drawn well, beat many drawn badly.
				p.width, p.height = 1280, 720
			}
			log.Printf("%s loses %.0f%%, so down to %d kbit", who, loss*100, p.kbit)
			tell(map[string]any{"t": "quality", "kbit": p.kbit})
			eyes.restart()
		}
	}
}
