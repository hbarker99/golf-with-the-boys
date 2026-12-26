// bot joins a game like a browser would, watches the picture and plays badly.
// For tests: bot -url http://127.0.0.1:1234 -code ABCDE -players 3 -for 60s
package main

import (
	"encoding/json"
	"flag"
	"fmt"
	"log"
	"math/rand/v2"
	"net"
	"net/http"
	"os"
	"strings"
	"sync"
	"time"

	"github.com/gorilla/websocket"
	"github.com/pion/ice/v4"
	"github.com/pion/interceptor"
	"github.com/pion/webrtc/v4"
)

func main() {
	url := flag.String("url", "", "the page")
	code := flag.String("code", "", "")
	id := flag.String("id", "bot001", "")
	count := flag.Int("players", 3, "")
	long := flag.Duration("for", time.Minute, "")
	drop := flag.Duration("drop", 0, "leave without a word after this long, and come back 3 s later")
	lazy := flag.Bool("lazy", false, "only watch")
	diary := flag.String("log", "", "a file for what it saw, instead of the console")
	flag.Parse()
	if *diary != "" {
		if file, err := os.Create(*diary); err == nil {
			log.SetOutput(file)
		}
	}
	log.SetFlags(log.Ltime | log.Lmicroseconds)
	log.SetPrefix(*id + " ")
	end := time.Now().Add(*long)
	if *drop > 0 {
		play(*url, *code, *id, *count, time.Now().Add(*drop), *lazy)
		log.Print("dropped")
		time.Sleep(3 * time.Second)
	}
	play(*url, *code, *id, *count, end, *lazy)
}

type turn struct {
	Player int
	Device string
	Name   string
}

func play(url, code, id string, count int, end time.Time, lazy bool) {
	header := http.Header{"Origin": {url}}
	socket, _, err := websocket.DefaultDialer.Dial("ws"+strings.TrimPrefix(url, "http")+"/ws", header)
	if err != nil {
		log.Fatal(err)
	}
	defer socket.Close()
	var lock sync.Mutex
	say := func(message any) {
		lock.Lock()
		defer lock.Unlock()
		_ = socket.WriteJSON(message)
	}
	players := []map[string]any{}
	for i := range count {
		players = append(players, map[string]any{"name": fmt.Sprintf("%s %d", id, i+1), "look": map[string]any{"color": "5aa2e8", "pattern": "Band"}})
	}
	say(map[string]any{"t": "hello", "code": code, "id": id, "title": id, "players": players})

	media := &webrtc.MediaEngine{}
	_ = media.RegisterDefaultCodecs()
	extras := &interceptor.Registry{}
	_ = webrtc.RegisterDefaultInterceptors(media, extras)
	how := webrtc.SettingEngine{}
	how.SetIncludeLoopbackCandidate(true)
	how.SetIPFilter(net.IP.IsLoopback)
	// Or it listens on the network, and Windows asks about that.
	how.SetICEMulticastDNSMode(ice.MulticastDNSModeDisabled)
	how.SetNetworkTypes([]webrtc.NetworkType{webrtc.NetworkTypeUDP4})
	peer, err := webrtc.NewAPI(webrtc.WithMediaEngine(media), webrtc.WithInterceptorRegistry(extras), webrtc.WithSettingEngine(how)).NewPeerConnection(webrtc.Configuration{})
	if err != nil {
		log.Fatal(err)
	}
	defer peer.Close()
	turns := make(chan turn, 64)
	var pads *webrtc.DataChannel
	open := make(chan struct{})
	peer.OnDataChannel(func(channel *webrtc.DataChannel) {
		pads = channel
		channel.OnOpen(func() { close(open) })
	})
	peer.OnICECandidate(func(found *webrtc.ICECandidate) {
		if found != nil {
			say(map[string]any{"t": "ice", "candidate": found.ToJSON()})
		}
	})
	peer.OnTrack(func(track *webrtc.TrackRemote, _ *webrtc.RTPReceiver) { watch(track, end) })
	go func() {
		defer close(turns)
		for {
			var said struct {
				turn
				T         string
				Why       string
				SDP       string
				Names     []string
				Candidate webrtc.ICECandidateInit
			}
			_, body, err := socket.ReadMessage()
			if err != nil {
				return
			}
			_ = json.Unmarshal(body, &said)
			switch said.T {
			case "no":
				log.Printf("turned away: %s", said.Why)
				return
			case "you":
				log.Printf("in as %v", said.Names)
			case "beat":
				say(map[string]string{"t": "beat"})
			case "offer":
				if peer.SetRemoteDescription(webrtc.SessionDescription{Type: webrtc.SDPTypeOffer, SDP: said.SDP}) != nil {
					continue
				}
				answer, err := peer.CreateAnswer(nil)
				if err == nil && peer.SetLocalDescription(answer) == nil {
					say(map[string]any{"t": "answer", "sdp": answer.SDP})
				}
			case "ice":
				_ = peer.AddICECandidate(said.Candidate)
			case "turn":
				turns <- said.turn
			}
		}
	}()
	select {
	case <-open:
	case <-time.After(10 * time.Second):
		log.Print("the line never opened")
	}
	pad := func(bits int, power, aim float64) {
		body, _ := json.Marshal(map[string]any{"t": "pad", "l": 90, "b": bits, "a": []float64{power, 0, aim, 0, 0, 0}})
		if pads != nil {
			_ = pads.SendText(string(body))
		}
	}
	hold := func(power, aim float64, long time.Duration) {
		for until := time.Now().Add(long); time.Now().Before(until); time.Sleep(50 * time.Millisecond) {
			pad(0, power, aim)
		}
		pad(0, 0, 0)
	}
	tap := func() {
		pad(1, 0, 0)
		time.Sleep(120 * time.Millisecond)
		pad(0, 0, 0)
	}
	var now turn
	var next time.Time
	goes := 0
	for time.Now().Before(end) {
		select {
		case said, more := <-turns:
			if !more {
				log.Print("line closed")
				return
			}
			now, next = said, time.Now().Add(700*time.Millisecond)
		case <-time.After(50 * time.Millisecond):
		}
		if now.Device != id || lazy || time.Now().Before(next) {
			continue
		}
		tap()
		time.Sleep(400 * time.Millisecond)
		hold(0, rand.Float64()-0.5, 200*time.Millisecond)
		hold(1, 0, time.Duration(150+rand.IntN(250))*time.Millisecond)
		tap()
		goes++
		log.Printf("%s has hit", now.Name)
		next = time.Now().Add(6 * time.Second)
	}
	log.Printf("goes taken: %d", goes)
}

func watch(track *webrtc.TrackRemote, end time.Time) {
	kind := track.Kind().String()
	packets, bytes, frames, gaps, missing := 0, 0, 0, 0, 0
	var last, longest time.Duration
	var seq uint16
	began := time.Now()
	for time.Now().Before(end.Add(-300 * time.Millisecond)) {
		_ = track.SetReadDeadline(end)
		packet, _, err := track.ReadRTP()
		if err != nil {
			break
		}
		if packets > 0 {
			missing += int(int16(packet.SequenceNumber - seq - 1))
		}
		seq = packet.SequenceNumber
		packets++
		bytes += len(packet.Payload)
		if packet.Marker {
			frames++
			at := time.Since(began)
			if frames > 1 {
				longest = max(longest, at-last)
				if at-last > 100*time.Millisecond {
					gaps++
				}
			}
			last = at
		}
	}
	took := time.Since(began).Seconds()
	log.Printf("%s: %.1f pictures a second, %.2f Mbps, %d packets, %d missing, %d gaps over 0.1 s, longest %d ms",
		kind, float64(frames)/took, float64(bytes)*8/took/1e6, packets, missing, gaps, longest.Milliseconds())
}
