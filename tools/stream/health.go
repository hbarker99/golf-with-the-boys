package main

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"log"
	"net"
	"net/http"
	"strings"
	"sync"
	"time"

	"github.com/gorilla/websocket"
	webrtcice "github.com/pion/ice/v4"
	"github.com/pion/interceptor"
	"github.com/pion/webrtc/v4"
)

// Tells the host when the link can go to people. It finds out by being the first guest: it
// opens the public link, says the code, and waits for the picture and the sound to come out of
// the relay on the internet, like they would for somebody far away. Nobody sees that guest.
//
// Hosting doesn't wait for any of this, and nothing here can stop it.
type health struct {
	house *house
	eyes  *feed
	ears  *feed
	heard func() bool // whether the game has sent any sound yet
	tell  func(map[string]any)

	lock sync.Mutex
	// link: wait, slow (Cloudflare takes its time), ok, bad, unsure (couldn't look) or near (only works on this computer).
	// picture and sound: wait, ok or bad. way: wait, ok, inside (no relay, so not for every
	// network) or bad.
	now  map[string]string
	shut bool // the tunnel has gone
}

const (
	noLink     = time.Minute      // for the tunnel to come up
	noFeed     = 25 * time.Second // for the first picture and sound
	probeTime  = 20 * time.Second
	probePause = 5 * time.Second
	lookAgain  = 30 * time.Second
)

func newHealth(h *house, eyes, ears *feed, heard func() bool, tell func(map[string]any)) *health {
	made := &health{house: h, eyes: eyes, ears: ears, heard: heard, tell: tell,
		now: map[string]string{"link": "wait", "picture": "wait", "sound": "wait", "way": "wait"}}
	secret := make([]byte, 10)
	_, _ = rand.Read(secret)
	h.probe = hex.EncodeToString(secret)
	made.say()
	go calmly(made.feeds)
	go calmly(func() {
		time.Sleep(noLink)
		if made.is("link") == "wait" {
			made.set("link", "bad")
		}
	})
	return made
}

// Whatever goes wrong in here, the game goes on.
func calmly(what func()) {
	defer func() {
		if oops := recover(); oops != nil {
			log.Printf("health: %v", oops)
		}
	}()
	what()
}

func (c *health) is(what string) string {
	c.lock.Lock()
	defer c.lock.Unlock()
	return c.now[what]
}

func (c *health) set(what, how string) {
	c.lock.Lock()
	if c.now[what] == how || what == "link" && c.shut {
		c.lock.Unlock()
		return
	}
	c.now[what] = how
	c.lock.Unlock()
	log.Printf("health: %s %s", what, how)
	c.say()
}

func (c *health) say() {
	c.lock.Lock()
	defer c.lock.Unlock()
	whole := map[string]any{"t": "health"}
	for what, how := range c.now {
		whole[what] = how
	}
	c.tell(whole)
}

func (c *health) closed() {
	c.set("link", "bad")
	c.lock.Lock()
	c.shut = true
	c.lock.Unlock()
}

// Whether the picture and the sound are being made, for as long as this runs.
func (c *health) feeds() {
	began := time.Now()
	good := map[string]time.Time{}
	for now := range time.Tick(time.Second) {
		for what, fine := range map[string]bool{"picture": c.eyes.steady(), "sound": c.ears.steady() && c.heard()} {
			if fine {
				good[what] = now
				c.set(what, "ok")
			} else if last, was := good[what]; was && now.Sub(last) > 3*time.Second || !was && now.Sub(began) > noFeed {
				c.set(what, "bad")
			}
		}
	}
}

// Looks at the link from outside until it works all the way, and then now and then whether it
// still does. sure means that the page was already seen from outside.
func (c *health) watch(address string, sure bool) {
	near := strings.HasPrefix(address, "http://127.0.0.1")
	missed := 0
	for try := 1; ; try++ {
		got, way := c.probe(address)
		switch {
		case near:
			c.set("link", "near")
		case got:
			c.set("link", "ok")
			missed = 0
		case sure && try >= 2:
			c.set("link", "bad")
		case !sure && try >= 2:
			c.set("link", "unsure")
		}
		if way != "bad" || got && try >= 3 {
			c.set("way", way)
		}
		if got && way != "bad" {
			break
		}
		if try < 3 {
			time.Sleep(probePause)
		} else {
			time.Sleep(lookAgain)
		}
	}
	if near {
		return
	}
	for range time.Tick(lookAgain) {
		if err := c.page(address); err == nil {
			missed = 0
			c.set("link", "ok")
		} else if missed++; missed >= 3 {
			c.set("link", "bad")
		}
	}
}

// Asks Cloudflare's own name servers, like reach.go, and the usual ones if those can't be asked.
func fromOutside(ctx context.Context, network, address string) (net.Conn, error) {
	limit, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	if names, err := net.DefaultResolver.LookupNS(limit, "trycloudflare.com"); err == nil && len(names) > 0 && strings.Contains(address, ".trycloudflare.com:") {
		there := &net.Dialer{Timeout: 5 * time.Second, Resolver: asking(net.JoinHostPort(names[0].Host, "53"))}
		if line, err := there.DialContext(ctx, network, address); err == nil {
			return line, nil
		}
	}
	return (&net.Dialer{Timeout: 5 * time.Second}).DialContext(ctx, network, address)
}

func (c *health) page(address string) error {
	client := &http.Client{Timeout: 10 * time.Second, Transport: &http.Transport{DialContext: fromOutside, DisableKeepAlives: true}}
	reply, err := client.Get(address)
	if err != nil {
		return err
	}
	_ = reply.Body.Close()
	if reply.StatusCode != http.StatusOK {
		return fmt.Errorf("the page says %d", reply.StatusCode)
	}
	return nil
}

// Through the relay only, if there is one. Without one, or when it doesn't work, this only
// shows that a guest in this house gets a picture.
func (c *health) probe(address string) (joined bool, way string) {
	relayed := c.house.relay != nil && c.house.relay.now() != nil
	if relayed {
		in, err := c.join(address, true)
		if err == nil {
			return true, "ok"
		}
		log.Printf("health: through the relay: %v", err)
		joined = in
	}
	in, err := c.join(address, false)
	if err != nil {
		log.Printf("health: %v", err)
		return joined || in, "bad"
	}
	return true, "inside"
}

// Is a guest until both the picture and the sound have come through.
func (c *health) join(address string, relayed bool) (joined bool, err error) {
	defer func() {
		if oops := recover(); oops != nil {
			err = fmt.Errorf("%v", oops)
		}
	}()
	limit, cancel := context.WithTimeout(context.Background(), probeTime)
	defer cancel()
	dial := &websocket.Dialer{NetDialContext: fromOutside, HandshakeTimeout: 10 * time.Second}
	socket, _, err := dial.DialContext(limit, "ws"+strings.TrimPrefix(address, "http")+"/ws", http.Header{"Origin": {address}})
	if err != nil {
		return false, fmt.Errorf("the link doesn't answer: %w", err)
	}
	defer socket.Close()
	go func() {
		<-limit.Done()
		_ = socket.Close()
	}()
	var lock sync.Mutex
	say := func(message any) {
		lock.Lock()
		defer lock.Unlock()
		_ = socket.SetWriteDeadline(time.Now().Add(5 * time.Second))
		_ = socket.WriteJSON(message)
	}
	say(hello{T: "hello", Code: c.house.code, ID: c.house.probe, Title: "health"})

	api, err := guestSide(c.house.near)
	if err != nil {
		return false, err
	}
	arrived := make(chan string, 2)
	var peer *webrtc.PeerConnection
	defer func() {
		if peer != nil {
			_ = peer.Close()
		}
	}()
	go func() {
		seen := map[string]bool{}
		for len(seen) < 2 {
			select {
			case what := <-arrived:
				seen[what] = true
			case <-limit.Done():
				return
			}
		}
		// Both are here, so the reading below can stop.
		cancel()
	}()
	var done sync.Map
	var early []webrtc.ICECandidateInit
	for {
		var said struct {
			T, Why, SDP string
			Ice         []struct {
				URLs                 []string
				Username, Credential string
			}
			Candidate webrtc.ICECandidateInit
		}
		_, body, err := socket.ReadMessage()
		if err != nil {
			_, eyes := done.Load("video")
			_, ears := done.Load("audio")
			switch {
			case eyes && ears:
				return true, nil
			case !joined:
				return false, fmt.Errorf("no welcome on the other side: %w", err)
			case !eyes && !ears:
				return true, fmt.Errorf("joined, but no picture or sound came")
			case !eyes:
				return true, fmt.Errorf("joined, but no picture came")
			}
			return true, fmt.Errorf("joined, but no sound came")
		}
		if json.Unmarshal(body, &said) != nil {
			continue
		}
		switch said.T {
		case "no":
			return false, fmt.Errorf("turned away: %s", said.Why)
		case "welcome":
			joined = true
		case "offer":
			if peer != nil {
				continue
			}
			how := webrtc.Configuration{}
			for _, each := range said.Ice {
				if !relayed || each.Username != "" {
					how.ICEServers = append(how.ICEServers, webrtc.ICEServer{URLs: each.URLs, Username: each.Username, Credential: each.Credential})
				}
			}
			if relayed {
				how.ICETransportPolicy = webrtc.ICETransportPolicyRelay
			}
			if peer, err = api.NewPeerConnection(how); err != nil {
				return joined, err
			}
			peer.OnICECandidate(func(found *webrtc.ICECandidate) {
				if found != nil {
					say(map[string]any{"t": "ice", "candidate": found.ToJSON()})
				}
			})
			peer.OnTrack(func(track *webrtc.TrackRemote, _ *webrtc.RTPReceiver) {
				for {
					packet, _, err := track.ReadRTP()
					if err != nil {
						return
					}
					// A picture that stands on its own, so there is really something to see.
					kind := track.Kind().String()
					if kind == "video" && !standsAlone(packet.Payload) {
						continue
					}
					if _, before := done.LoadOrStore(kind, true); !before {
						arrived <- kind
					}
				}
			})
			if err := peer.SetRemoteDescription(webrtc.SessionDescription{Type: webrtc.SDPTypeOffer, SDP: said.SDP}); err != nil {
				return joined, err
			}
			for _, each := range early {
				_ = peer.AddICECandidate(each)
			}
			answer, err := peer.CreateAnswer(nil)
			if err != nil {
				return joined, err
			}
			if err := peer.SetLocalDescription(answer); err != nil {
				return joined, err
			}
			say(map[string]any{"t": "answer", "sdp": answer.SDP})
		case "ice":
			if peer == nil {
				early = append(early, said.Candidate)
			} else {
				_ = peer.AddICECandidate(said.Candidate)
			}
		}
	}
}

func guestSide(near bool) (*webrtc.API, error) {
	media := &webrtc.MediaEngine{}
	if err := media.RegisterDefaultCodecs(); err != nil {
		return nil, err
	}
	extras := &interceptor.Registry{}
	if err := webrtc.RegisterDefaultInterceptors(media, extras); err != nil {
		return nil, err
	}
	how := webrtc.SettingEngine{}
	how.SetICEMulticastDNSMode(webrtcice.MulticastDNSModeDisabled)
	if near {
		how.SetIncludeLoopbackCandidate(true)
		how.SetIPFilter(net.IP.IsLoopback)
		how.SetNetworkTypes([]webrtc.NetworkType{webrtc.NetworkTypeUDP4})
	}
	return webrtc.NewAPI(webrtc.WithMediaEngine(media), webrtc.WithInterceptorRegistry(extras), webrtc.WithSettingEngine(how)), nil
}
