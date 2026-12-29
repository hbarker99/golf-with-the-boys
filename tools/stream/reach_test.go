package main

import (
	"context"
	"net"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"

	"golang.org/x/net/dns/dnsmessage"
)

// Knows no names for the first few questions, and then says they are all here.
func pretendNames(t *testing.T, unknown int32) (string, *atomic.Int32) {
	line, err := net.ListenPacket("udp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = line.Close() })
	asked := &atomic.Int32{}
	go func() {
		room := make([]byte, 1500)
		for {
			n, from, err := line.ReadFrom(room)
			if err != nil {
				return
			}
			var q dnsmessage.Message
			if q.Unpack(room[:n]) != nil || len(q.Questions) == 0 {
				continue
			}
			q.Response, q.Authoritative, q.Additionals = true, true, nil
			if asked.Add(1) <= unknown {
				q.RCode = dnsmessage.RCodeNameError
			} else if q.Questions[0].Type == dnsmessage.TypeA {
				q.Answers = []dnsmessage.Resource{{Header: dnsmessage.ResourceHeader{Name: q.Questions[0].Name, Type: dnsmessage.TypeA, Class: dnsmessage.ClassINET, TTL: 1},
					Body: &dnsmessage.AResource{A: [4]byte{127, 0, 0, 1}}}}
			}
			body, _ := q.Pack()
			_, _ = line.WriteTo(body, from)
		}
	}()
	return line.LocalAddr().String(), asked
}

func TestLinkWaits(t *testing.T) {
	var visits atomic.Int32
	page := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		if visits.Add(1) < 2 {
			w.WriteHeader(http.StatusBadGateway)
		}
	}))
	defer page.Close()
	_, port, _ := net.SplitHostPort(page.Listener.Addr().String())
	server, asked := pretendNames(t, 2)
	began := time.Now()
	if err := waitUntilThere(context.Background(), "http://some-new-words.example:"+port, []string{server}); err != nil {
		t.Fatal(err)
	}
	if asked.Load() < 3 || visits.Load() != 2 || time.Since(began) < 2*time.Second {
		t.Errorf("too quick: %d questions, %d visits, %v", asked.Load(), visits.Load(), time.Since(began))
	}
}

func TestLinkCantAsk(t *testing.T) {
	line, _ := net.ListenPacket("udp4", "127.0.0.1:0")
	at := line.LocalAddr().String()
	_ = line.Close()
	if err := waitUntilThere(context.Background(), "http://some-new-words.example", []string{at}); err == nil {
		t.Error("nobody there, and still fine")
	}
}
