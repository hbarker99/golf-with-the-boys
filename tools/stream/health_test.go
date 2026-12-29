package main

import (
	"net"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/pion/rtp"
	"github.com/pion/turn/v5"
	"github.com/pion/webrtc/v4"
)

// A house with a picture and a sound that aren't much to look at.
func pretendHouse(t *testing.T, eyes, ears bool) (*house, string) {
	t.Helper()
	sound, _ := webrtc.NewTrackLocalStaticRTP(soundKind(), "sound", "sound")
	h, err := newHouse("TESTS", nil, true, "", nil, nil, sound)
	if err != nil {
		t.Fatal(err)
	}
	h.probe = "0123456789abcdef0123"
	mux := http.NewServeMux()
	mux.HandleFunc("/ws", h.serve)
	page := httptest.NewServer(mux)
	done := make(chan struct{})
	go func() {
		beat := time.NewTicker(20 * time.Millisecond)
		defer beat.Stop()
		for n := uint16(0); ; n++ {
			select {
			case <-done:
				return
			case <-beat.C:
			}
			if eyes {
				for _, each := range h.watching() {
					each.packet(first, &rtp.Packet{Header: rtp.Header{Version: 2, SequenceNumber: n, Timestamp: uint32(n) * 1800, Marker: true}, Payload: []byte{0x67, 1, 2, 3}})
				}
			}
			if ears {
				_ = sound.WriteRTP(&rtp.Packet{Header: rtp.Header{Version: 2, SequenceNumber: n, Timestamp: uint32(n) * 960}, Payload: []byte{1, 2, 3}})
			}
		}
	}()
	t.Cleanup(func() { close(done); page.Close() })
	return h, page.URL
}

func pretendRelay(t *testing.T, password string) []webrtc.ICEServer {
	t.Helper()
	line, err := net.ListenPacket("udp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	server, err := turn.NewServer(turn.ServerConfig{Realm: "golf",
		AuthHandler: func(who *turn.RequestAttributes) (string, []byte, bool) {
			return who.Username, turn.GenerateAuthKey(who.Username, who.Realm, "right"), true
		},
		PacketConnConfigs: []turn.PacketConnConfig{{PacketConn: line, RelayAddressGenerator: &turn.RelayAddressGeneratorStatic{RelayAddress: net.IPv4(127, 0, 0, 1), Address: "127.0.0.1"}}}})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = server.Close() })
	return []webrtc.ICEServer{{URLs: []string{"turn:" + line.LocalAddr().String() + "?transport=udp"}, Username: "guest", Credential: password}}
}

func TestProbe(t *testing.T) {
	for _, each := range []struct {
		name       string
		eyes, ears bool
		relay      string
		joined     bool
		way        string
	}{{"all well", true, true, "right", true, "ok"}, {"no relay", true, true, "", true, "inside"}, {"a relay that says no", true, true, "wrong", true, "inside"},
		{"no picture", false, true, "", true, "bad"}, {"no sound", true, false, "", true, "bad"}} {
		t.Run(each.name, func(t *testing.T) {
			t.Parallel()
			h, page := pretendHouse(t, each.eyes, each.ears)
			if each.relay != "" {
				h.relay = &relay{servers: pretendRelay(t, each.relay), since: time.Now()}
			}
			c := &health{house: h, now: map[string]string{}, tell: func(map[string]any) {}}
			if joined, way := c.probe(page); joined != each.joined || way != each.way {
				t.Errorf("joined %v, %s", joined, way)
			}
			time.Sleep(200 * time.Millisecond)
			h.lock.Lock()
			defer h.lock.Unlock()
			if len(h.devices) != 0 {
				t.Error("still there")
			}
		})
	}
	c := &health{house: &house{near: true}}
	if joined, way := c.probe("http://127.0.0.1:9"); joined || way != "bad" {
		t.Errorf("nobody there, but %v %s", joined, way)
	}
}

func TestHealthSays(t *testing.T) {
	var lock sync.Mutex
	var last map[string]any
	times := 0
	c := &health{now: map[string]string{"link": "wait"}, tell: func(said map[string]any) { lock.Lock(); last = said; times++; lock.Unlock() }}
	c.set("link", "ok")
	c.set("link", "ok")
	if times != 1 || last["link"] != "ok" || last["t"] != "health" {
		t.Errorf("%d times %v", times, last)
	}
	c.closed()
	c.set("link", "ok")
	if last["link"] != "bad" {
		t.Error("a link that has closed doesn't come back")
	}
	calmly(func() { panic("this goes in the log, and that's all") })
}

func TestWatch(t *testing.T) {
	h, page := pretendHouse(t, true, true)
	page = strings.Replace(page, "127.0.0.1", "localhost", 1)
	said := make(chan map[string]any, 20)
	c := &health{house: h, now: map[string]string{"link": "wait", "way": "wait"}, tell: func(one map[string]any) { said <- one }}
	go c.watch(page, true)
	for {
		select {
		case one := <-said:
			if one["link"] == "ok" && one["way"] == "inside" {
				if c.page(page) == nil {
					t.Error("there is no page, only a door for guests")
				}
				return
			}
		case <-time.After(15 * time.Second):
			t.Fatalf("%v", c.now)
		}
	}
}
