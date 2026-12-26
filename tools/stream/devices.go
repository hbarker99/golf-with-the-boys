package main

import (
	"crypto/rand"
	"crypto/subtle"
	"encoding/json"
	"log"
	"net"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"sync"
	"time"

	"github.com/gorilla/websocket"
	webrtcice "github.com/pion/ice/v4"
	"github.com/pion/interceptor"
	"github.com/pion/rtcp"
	"github.com/pion/webrtc/v4"
)

const (
	mostDevices  = 12
	mostMessage  = 16 << 10
	mostWrong    = 12
	wrongForgets = 5 * time.Minute
)

var goodID = regexp.MustCompile(`^[a-z0-9]{6,20}$`)

type device struct {
	id     string
	pass   string // for asking for the picture through the tunnel
	title  string
	socket *websocket.Conn
	out    chan any
	gone   chan struct{}
	once   sync.Once
	peer   *webrtc.PeerConnection
	early  []webrtc.ICECandidateInit
	loss   float64
	heard  time.Time
	viewer *viewer
	// For choosing its size of picture: see ladder.go.
	slow     bool
	climbed  bool
	moved    time.Time
	calm     time.Time
	patience time.Duration
}

type house struct {
	api    *webrtc.API
	ice    []webrtc.ICEServer
	code   string
	game   *link
	tracks []webrtc.TrackLocal
	door   *door
	film   *film
	// Whether the picture may go through the tunnel. Cloudflare's free one doesn't allow it.
	round bool

	lock    sync.Mutex
	devices map[string]*device
	// What the game last said, for whoever arrives next.
	news  map[string]json.RawMessage
	wrong map[string][]time.Time
}

func newHouse(code string, ice []webrtc.ICEServer, near bool, way *door, game *link, tracks ...webrtc.TrackLocal) (*house, error) {
	media := &webrtc.MediaEngine{}
	feedback := []webrtc.RTCPFeedback{{Type: "nack"}, {Type: "nack", Parameter: "pli"}}
	if err := media.RegisterCodec(webrtc.RTPCodecParameters{RTPCodecCapability: videoKind(feedback), PayloadType: 102}, webrtc.RTPCodecTypeVideo); err != nil {
		return nil, err
	}
	if err := media.RegisterCodec(webrtc.RTPCodecParameters{RTPCodecCapability: soundKind(), PayloadType: 111}, webrtc.RTPCodecTypeAudio); err != nil {
		return nil, err
	}
	extras := &interceptor.Registry{}
	// Lost packets are asked for again, and everyone says how much gets lost.
	if err := webrtc.ConfigureNack(media, extras); err != nil {
		return nil, err
	}
	if err := webrtc.ConfigureRTCPReports(extras); err != nil {
		return nil, err
	}
	how := webrtc.SettingEngine{}
	if near {
		how.SetIncludeLoopbackCandidate(true)
		how.SetIPFilter(net.IP.IsLoopback)
		how.SetICEMulticastDNSMode(webrtcice.MulticastDNSModeDisabled)
		how.SetNetworkTypes([]webrtc.NetworkType{webrtc.NetworkTypeUDP4})
	}
	if way != nil {
		how.SetICEUDPMux(way.mux)
	}
	api := webrtc.NewAPI(webrtc.WithMediaEngine(media), webrtc.WithInterceptorRegistry(extras), webrtc.WithSettingEngine(how))
	return &house{api: api, ice: ice, door: way, code: code, game: game, tracks: tracks,
		devices: map[string]*device{}, news: map[string]json.RawMessage{}, wrong: map[string][]time.Time{}}, nil
}

func videoKind(feedback []webrtc.RTCPFeedback) webrtc.RTPCodecCapability {
	return webrtc.RTPCodecCapability{MimeType: webrtc.MimeTypeH264, ClockRate: 90000,
		SDPFmtpLine: "level-asymmetry-allowed=1;packetization-mode=1;profile-level-id=42e01f", RTCPFeedback: feedback}
}

func soundKind() webrtc.RTPCodecCapability {
	return webrtc.RTPCodecCapability{MimeType: webrtc.MimeTypeOpus, ClockRate: 48000, Channels: 2, SDPFmtpLine: "minptime=10;useinbandfec=1;stereo=1"}
}

func sameSite(r *http.Request) bool {
	from, err := url.Parse(r.Header.Get("Origin"))
	return err == nil && from.Host == r.Host
}

var upgrade = websocket.Upgrader{CheckOrigin: sameSite, HandshakeTimeout: 10 * time.Second}

// Guessing the code gets slow quickly. The tunnel says who is really asking.
func (h *house) tooManyGuesses(who string, add bool) bool {
	h.lock.Lock()
	defer h.lock.Unlock()
	kept := h.wrong[who][:0]
	for _, at := range h.wrong[who] {
		if time.Since(at) < wrongForgets {
			kept = append(kept, at)
		}
	}
	if add {
		kept = append(kept, time.Now())
	}
	h.wrong[who] = kept
	return len(kept) >= mostWrong
}

func asker(r *http.Request) string {
	host, _, _ := net.SplitHostPort(r.RemoteAddr)
	if ip := net.ParseIP(host); ip != nil && ip.IsLoopback() && r.Header.Get("Cf-Connecting-Ip") != "" {
		return r.Header.Get("Cf-Connecting-Ip")
	}
	return host
}

type hello struct {
	T       string          `json:"t"`
	Code    string          `json:"code"`
	ID      string          `json:"id"`
	Title   string          `json:"title"`
	Players json.RawMessage `json:"players"`
}

func (h *house) serve(w http.ResponseWriter, r *http.Request) {
	socket, err := upgrade.Upgrade(w, r, nil)
	if err != nil {
		return
	}
	defer socket.Close()
	socket.SetReadLimit(mostMessage)
	_ = socket.SetReadDeadline(time.Now().Add(15 * time.Second))
	var first hello
	if socket.ReadJSON(&first) != nil || first.T != "hello" {
		return
	}
	who := asker(r)
	if h.tooManyGuesses(who, false) {
		_ = socket.WriteJSON(map[string]string{"t": "no", "why": "guesses"})
		return
	}
	given := strings.ToUpper(strings.TrimSpace(first.Code))
	if subtle.ConstantTimeCompare([]byte(given), []byte(h.code)) != 1 {
		h.tooManyGuesses(who, true)
		_ = socket.WriteJSON(map[string]string{"t": "no", "why": "code"})
		return
	}
	if !goodID.MatchString(first.ID) {
		return
	}
	title := []rune(first.Title)
	made := &device{id: first.ID, pass: rand.Text(), title: string(title[:min(len(title), 24)]), socket: socket, out: make(chan any, 64), gone: make(chan struct{}), heard: time.Now(), patience: climbs}
	h.lock.Lock()
	old := h.devices[made.id]
	if old == nil && len(h.devices) >= mostDevices {
		h.lock.Unlock()
		_ = socket.WriteJSON(map[string]string{"t": "no", "why": "full"})
		return
	}
	h.devices[made.id] = made
	news := make([]json.RawMessage, 0, len(h.news))
	for _, each := range h.news {
		news = append(news, each)
	}
	h.lock.Unlock()
	if old != nil {
		// The same device again, in another tab or after losing its connection.
		old.say(map[string]string{"t": "no", "why": "elsewhere"})
		time.AfterFunc(300*time.Millisecond, old.close)
	}
	go made.write()
	welcome := map[string]any{"t": "welcome", "id": made.id}
	if h.round {
		welcome["pass"] = made.pass
	}
	made.say(welcome)
	for _, each := range news {
		made.say(each)
	}
	log.Printf("%s joined", made.id)
	h.tell(map[string]any{"t": "arrive", "device": made.id, "title": made.title, "players": first.Players})
	if err := h.call(made); err != nil {
		log.Printf("%s: %v", made.id, err)
	}
	h.listen(made)
	made.close()
	if made.peer != nil {
		_ = made.peer.Close()
	}
	h.lock.Lock()
	still := h.devices[made.id] == made
	if still {
		delete(h.devices, made.id)
	}
	h.lock.Unlock()
	if still {
		log.Printf("%s left", made.id)
		h.tell(map[string]any{"t": "leave", "device": made.id})
	}
}

func (h *house) tell(message any) {
	if h.game != nil {
		_ = h.game.send(message)
	}
}

func (d *device) say(message any) {
	select {
	case d.out <- message:
	case <-d.gone:
	default:
		// It has stopped listening.
		d.close()
	}
}

func (d *device) close() {
	d.once.Do(func() {
		close(d.gone)
		_ = d.socket.Close()
	})
}

func (d *device) write() {
	beat := time.NewTicker(5 * time.Second)
	defer beat.Stop()
	for {
		var err error
		_ = d.socket.SetWriteDeadline(time.Now().Add(10 * time.Second))
		select {
		case message := <-d.out:
			err = d.socket.WriteJSON(message)
		case <-beat.C:
			err = d.socket.WriteJSON(map[string]string{"t": "beat"})
		case <-d.gone:
			return
		}
		if err != nil {
			d.close()
			return
		}
	}
}

func (h *house) listen(d *device) {
	for {
		_ = d.socket.SetReadDeadline(time.Now().Add(20 * time.Second))
		_, body, err := d.socket.ReadMessage()
		if err != nil {
			return
		}
		var said struct {
			T         string                   `json:"t"`
			SDP       string                   `json:"sdp"`
			Candidate *webrtc.ICECandidateInit `json:"candidate"`
			Players   json.RawMessage          `json:"players"`
		}
		if json.Unmarshal(body, &said) != nil {
			continue
		}
		switch said.T {
		case "answer":
			if d.peer != nil && d.peer.SetRemoteDescription(webrtc.SessionDescription{Type: webrtc.SDPTypeAnswer, SDP: said.SDP}) == nil {
				for _, each := range d.early {
					_ = d.peer.AddICECandidate(each)
				}
				d.early = nil
			}
		case "ice":
			if d.peer == nil || said.Candidate == nil {
				continue
			}
			log.Printf("%s: can be reached by %s", d.id, wayOf(said.Candidate.Candidate))
			if d.peer.RemoteDescription() == nil {
				d.early = append(d.early, *said.Candidate)
			} else {
				_ = d.peer.AddICECandidate(*said.Candidate)
			}
		case "players":
			h.tell(map[string]any{"t": "arrive", "device": d.id, "title": d.title, "players": said.Players})
		case "again":
			// The picture never came or went away, so ring again.
			if err := h.call(d); err != nil {
				log.Printf("%s: %v", d.id, err)
			}
		case "report":
			// Numbers only, so that nobody can write whatever they like in the log.
			var numbers struct{ Fps, Late, Decode, Lost, Freezes, Trip, Width float64 }
			if json.Unmarshal(body, &numbers) == nil {
				log.Printf("%s: %.0f pictures a second, %.0f wide, held back %.0f ms, %.1f ms to unpack, %.0f lost, %.0f freezes, %.0f ms there and back",
					d.id, numbers.Fps, numbers.Width, numbers.Late, numbers.Decode, numbers.Lost, numbers.Freezes, numbers.Trip)
				if numbers.Trip > 500 || numbers.Late > 400 {
					// Piling up somewhere, even if nothing gets lost.
					h.lock.Lock()
					d.slow = true
					h.lock.Unlock()
				}
			}
		case "ping":
			d.say(json.RawMessage(body))
		case "pad":
			h.pad(d, body)
		}
	}
}

// Which sort of way in it is, without writing down anybody's address.
func wayOf(candidate string) string {
	words := strings.Fields(candidate)
	if len(words) < 8 {
		return "nothing"
	}
	kind := map[string]string{"host": "its own network", "srflx": "its router", "relay": "a relay"}[words[7]]
	if strings.Contains(words[4], ":") {
		kind += " (IPv6)"
	}
	return kind + " over " + strings.ToLower(words[2])
}

func (h *house) pad(d *device, body []byte) {
	h.tell(map[string]any{"t": "pad", "device": d.id, "pad": json.RawMessage(body)})
}

// Rings the device's browser with the picture and the sound.
func (h *house) call(d *device) error {
	if d.peer != nil {
		_ = d.peer.Close()
	}
	d.early = nil
	peer, err := h.api.NewPeerConnection(webrtc.Configuration{ICEServers: h.ice})
	if err != nil {
		return err
	}
	h.lock.Lock()
	d.peer = peer
	h.lock.Unlock()
	view, err := newViewer(first)
	if err != nil {
		return err
	}
	h.lock.Lock()
	d.viewer = nil // until the new one is through
	h.lock.Unlock()
	for _, track := range append([]webrtc.TrackLocal{view.track}, h.tracks...) {
		sender, err := peer.AddTrack(track)
		if err != nil {
			return err
		}
		go h.reports(d, sender, track.Kind() == webrtc.RTPCodecTypeVideo)
	}
	pads, err := peer.CreateDataChannel("pads", nil)
	if err != nil {
		return err
	}
	pads.OnMessage(func(message webrtc.DataChannelMessage) {
		if len(message.Data) > 1024 {
			return
		}
		var said struct {
			T string `json:"t"`
		}
		if json.Unmarshal(message.Data, &said) != nil {
			return
		}
		if said.T == "ping" {
			_ = pads.SendText(string(message.Data))
		} else if said.T == "pad" {
			h.pad(d, message.Data)
		}
	})
	peer.OnICECandidate(func(found *webrtc.ICECandidate) {
		if found != nil {
			log.Printf("%s: offered %s", d.id, wayOf(strings.TrimPrefix(found.ToJSON().Candidate, "candidate:")+" "))
			d.say(map[string]any{"t": "ice", "candidate": found.ToJSON()})
		}
	})
	peer.OnICEConnectionStateChange(func(state webrtc.ICEConnectionState) {
		log.Printf("%s: way %s", d.id, state)
		if state == webrtc.ICEConnectionStateConnected && peer.SCTP() != nil {
			if pair, err := peer.SCTP().Transport().ICETransport().GetSelectedCandidatePair(); err == nil && pair != nil {
				log.Printf("%s: through %s here and %s there", d.id, pair.Local.Typ, pair.Remote.Typ)
			}
		}
	})
	peer.OnConnectionStateChange(func(state webrtc.PeerConnectionState) {
		log.Printf("%s: %s", d.id, state)
		if state == webrtc.PeerConnectionStateConnected {
			h.lock.Lock()
			if d.peer == peer {
				now := time.Now()
				d.viewer, d.climbed, d.slow, d.loss, d.moved, d.calm = view, false, false, 0, now, now.Add(settle)
				view.begin()
			}
			h.lock.Unlock()
		}
		h.tell(map[string]any{"t": "picture", "device": d.id, "state": state.String()})
	})
	offer, err := peer.CreateOffer(nil)
	if err != nil {
		return err
	}
	if err := peer.SetLocalDescription(offer); err != nil {
		return err
	}
	servers := []map[string]any{}
	for _, each := range h.ice {
		servers = append(servers, map[string]any{"urls": each.URLs, "username": each.Username, "credential": each.Credential})
	}
	d.say(map[string]any{"t": "offer", "sdp": offer.SDP, "ice": servers})
	if h.door != nil {
		d.say(map[string]any{"t": "ice", "candidate": map[string]any{"candidate": h.door.way(), "sdpMid": "0", "sdpMLineIndex": 0}})
	}
	return nil
}

func (h *house) reports(d *device, sender *webrtc.RTPSender, video bool) {
	for {
		packets, _, err := sender.ReadRTCP()
		if err != nil {
			return
		}
		for _, packet := range packets {
			if report, ok := packet.(*rtcp.ReceiverReport); ok && video {
				for _, each := range report.Reports {
					h.lock.Lock()
					d.heard = time.Now()
					if d.heard.After(d.calm) {
						d.loss = d.loss*0.7 + float64(each.FractionLost)/256*0.3
					}
					h.lock.Unlock()
				}
			}
		}
	}
}

func (h *house) watching() []*viewer {
	h.lock.Lock()
	defer h.lock.Unlock()
	all := make([]*viewer, 0, len(h.devices))
	for _, each := range h.devices {
		if each.viewer != nil {
			all = append(all, each.viewer)
		}
	}
	return all
}

// Something the game wants everyone to know. With "to" it is for one device.
func (h *house) spread(kind string, whole json.RawMessage, to string) {
	h.lock.Lock()
	var all []*device
	for id, each := range h.devices {
		if to == "" || to == id {
			all = append(all, each)
		}
	}
	if to == "" {
		h.news[kind] = whole
	}
	h.lock.Unlock()
	for _, each := range all {
		each.say(whole)
	}
}

func (h *house) kick(id string) {
	h.lock.Lock()
	found := h.devices[id]
	h.lock.Unlock()
	if found != nil {
		found.say(map[string]string{"t": "no", "why": "kicked"})
		time.AfterFunc(300*time.Millisecond, found.close)
	}
}
