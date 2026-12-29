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

	"github.com/pion/rtp"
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
	flag.IntVar(&p.fps, "fps", 60, "")
	tall := flag.Int("top", len(sizes)-1, "the best size to send, from 0 to 5")
	near := flag.Bool("near", false, "only for this computer, for tests")
	knock := flag.Bool("router", true, "ask the router to let the picture through while this runs")
	round := flag.Bool("round", false, "send the picture through the tunnel when there is no straight way. Not allowed on Cloudflare's free one")
	pass := flag.String("relay", "", "the file with the key for a relay, if it isn't relay.txt next to this program")
	try := flag.Bool("try-relay", false, "only see whether the relay's key works, and say so in the log")
	awful := flag.String("bad", "", "a bad line to try things on, with -near: see bad.go")
	diary := flag.String("log", "", "a file to keep notes in")
	flag.Parse()
	if *diary != "" {
		if file, err := os.Create(*diary); err == nil {
			log.SetOutput(io.MultiWriter(file, os.Stderr))
		}
	}
	if *try {
		r, err := findRelay(*pass)
		switch {
		case err != nil:
			log.Fatalf("relay: %v", err)
		case r == nil:
			log.Fatal("relay: there is no relay.txt")
		case r.now() == nil:
			os.Exit(1)
		}
		return
	}
	if err := endTogether(); err != nil {
		log.Printf("ffmpeg may stay behind after a crash: %v", err)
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
	// Its own stream, or the browser holds the picture back to match the sound.
	sound, err := webrtc.NewTrackLocalStaticRTP(soundKind(), "sound", "sound")
	fail(err)
	h, err := newHouse(strings.ToUpper(*code), ice, *near, *awful, way, to, sound)
	fail(err)
	if !*near {
		if h.relay, err = findRelay(*pass); err != nil {
			log.Printf("relay: %v", err)
		} else if h.relay != nil {
			go h.relay.now()
		}
	}
	h.film = newFilm(*rate)
	h.round = *round

	ears, err := newFeed("sound", p.ffmpeg, 48000, soundArgs(*rate), func(packet *rtp.Packet) { _ = sound.WriteRTP(packet) })
	fail(err)
	ears.want(true)
	p.ask = func() { tell(map[string]any{"t": "film", "width": gameWide, "height": gameHigh, "fps": p.fps}) }
	if p.source == "game" {
		p.fps = min(p.fps, 30)
		p.ask()
	}
	eyes, err := newLadder(h, &p, max(0, min(*tall, len(sizes)-1)))
	fail(err)
	go eyes.run(problem("picture"))
	base := eyes.rungs[first].feed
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
	mux.HandleFunc("/stock", h.serveStock)
	mux.Handle("/", http.FileServer(http.FS(files)))
	port, err := net.Listen("tcp", *listen)
	fail(err)
	server := &http.Server{Handler: headers(mux), ReadHeaderTimeout: 10 * time.Second}
	go func() { fail(server.Serve(port)) }()
	local := "http://" + port.Addr().String()
	log.Printf("page at %s", local)
	tell(map[string]any{"t": "ready", "local": local, "tunnel": *tunnel != ""})
	well := newHealth(h, base, ears, heard.any, tell)

	var open *exec.Cmd
	if *tunnel != "" {
		open = openTunnel(*tunnel, local, func(address string, sure bool) {
			tell(map[string]any{"t": "open", "address": address})
			go calmly(func() { well.watch(address, sure) })
		}, func(text string) {
			problem("link")(text)
			well.closed()
		})
	} else {
		go calmly(func() { well.watch(local, true) })
	}
	go func() {
		// A window that is minimised isn't drawn, and nobody gets an error about it.
		still := false
		for range time.Tick(time.Second) {
			if now := base.stuck(); now != still {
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
			if troubled.Load() && base.steady() && troubled.CompareAndSwap(true, false) {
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
	show := eyes.show()
	_ = to.listen(func(parts map[string]json.RawMessage) {
		var kind, device string
		_ = json.Unmarshal(parts["t"], &kind)
		_ = json.Unmarshal(parts["to"], &device)
		switch kind {
		case "kick":
			h.kick(device)
		case "":
		case "pace":
			whole, _ := json.Marshal(parts)
			eyes.pace(whole)
		default:
			whole, _ := json.Marshal(parts)
			h.spread(kind, whole, device)
		}
	}, heard.add, func(body []byte) {
		if len(body) == gameWide*gameHigh*4 {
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

func openTunnel(bin, local string, found func(string, bool), problem func(string)) *exec.Cmd {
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
