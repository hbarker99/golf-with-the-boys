package main

import (
	"fmt"
	"log"
	"math/rand/v2"
	"net"
	"sync/atomic"
	"time"

	"github.com/pion/ice/v4"
	"github.com/pion/webrtc/v4"
)

// A bad line to try things on, only on this computer: "kbit,delay,queue,loss" says how much
// gets through a second, the time there and back in ms, how many ms it lets pile up before it
// throws things away, and how many out of a hundred it loses anyway.
type badLine struct {
	*net.UDPConn
	kbit, delay, queue int
	loss               float64
	line               chan waiting
	free               atomic.Int64 // when what is on its way is through, in ns
	sent, dropped      atomic.Int64
}

type waiting struct {
	body []byte
	to   net.Addr
	at   time.Time
}

func newBadLine(how string) (*badLine, error) {
	made := &badLine{line: make(chan waiting, 1<<16)}
	if _, err := fmt.Sscanf(how, "%d,%d,%d,%f", &made.kbit, &made.delay, &made.queue, &made.loss); err != nil {
		return nil, err
	}
	var err error
	made.UDPConn, err = net.ListenUDP("udp4", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1)})
	go func() {
		// One after the other, or they would overtake.
		for each := range made.line {
			time.Sleep(time.Until(each.at))
			_, _ = made.UDPConn.WriteTo(each.body, each.to)
		}
	}()
	go func() {
		for range time.Tick(5 * time.Second) {
			log.Printf("bad line: %d kbit a second offered, %d packets thrown away, %d ms piled up", made.sent.Swap(0)*8/5000, made.dropped.Swap(0),
				max(0, (made.free.Load()-time.Now().UnixNano())/1e6))
		}
	}()
	return made, err
}

func (b *badLine) WriteTo(body []byte, to net.Addr) (int, error) {
	b.sent.Add(int64(len(body)))
	now := time.Now().UnixNano()
	begin := max(b.free.Load(), now)
	if begin-now > int64(b.queue)*1e6 || rand.Float64()*100 < b.loss {
		b.dropped.Add(1)
		return len(body), nil
	}
	b.free.Store(begin + int64(len(body))*8*1e6/int64(b.kbit))
	b.line <- waiting{append([]byte(nil), body...), to, time.Unix(0, b.free.Load()).Add(time.Duration(b.delay) * time.Millisecond)}
	return len(body), nil
}

func (b *badLine) mux() ice.UDPMux {
	return webrtc.NewICEUDPMux(nil, b)
}
