package main

import (
	"log"
	"math/rand/v2"
	"sync"
	"time"

	"github.com/pion/rtp"
	"github.com/pion/webrtc/v4"
)

// The same picture is made at a few sizes, and every device gets the best one its line can
// take. So a phone on a bad network doesn't spoil it for the others. Only sizes that somebody
// is watching are made, plus the one that everybody starts with.
type size struct {
	width, height, fps, kbit int
}

var sizes = []size{{960, 540, 30, 1200}, {1280, 720, 60, 3000}, {1600, 900, 60, 5500}, {1920, 1080, 60, 9000}}

const (
	first = 1 // where everybody starts, always being made

	settle    = 2500 * time.Millisecond // after a change, what was still on its way has to clear
	climbs    = 6 * time.Second         // how long all has to be well before trying a better one
	mostClimb = 5 * time.Minute
	tooLong   = 6 * time.Second // for a new size to show up
	resting   = time.Minute     // for a size that didn't
)

type rung struct {
	size
	feed *feed
	// Didn't work, so not before this time.
	until time.Time
}

type ladder struct {
	house *house
	rungs []*rung
	top   func() int
}

func newLadder(h *house, p *picture, tall int) (*ladder, error) {
	l := &ladder{house: h}
	for i, each := range sizes {
		made, err := newFeed("picture "+string(rune('1'+i)), p.ffmpeg, 90000, func(port int) []string { return p.args(each, port) }, func(packet *rtp.Packet) {
			for _, one := range h.watching() {
				one.packet(i, packet)
			}
			if i == first && h.round {
				h.film.packet(packet)
			}
		})
		if err != nil {
			return nil, err
		}
		l.rungs = append(l.rungs, &rung{size: each, feed: made})
	}
	// Only the first one, which is always there, may decide to film in another way.
	l.rungs[first].feed.other = func(said string) {
		if p.next(said) {
			for _, each := range l.rungs {
				each.feed.restart()
			}
		}
	}
	l.top = func() int { return min(tall, p.most()) }
	l.rungs[first].feed.want(true)
	return l, nil
}

func (l *ladder) run(problem func(string)) {
	for i, each := range l.rungs {
		if i == first {
			go each.feed.run(problem)
		} else {
			go each.feed.run(func(string) {})
		}
	}
	for now := range time.Tick(time.Second) {
		l.steer(now)
	}
}

func (l *ladder) stop() {
	for _, each := range l.rungs {
		each.feed.stop()
	}
}

// Pictures from the game itself.
func (l *ladder) show() func([]byte) {
	var all []func([]byte)
	for _, each := range l.rungs {
		all = append(all, each.feed.latest())
	}
	return func(body []byte) {
		for _, each := range all {
			each(body)
		}
	}
}

func (l *ladder) steer(now time.Time) {
	l.house.lock.Lock()
	wanted := map[int]bool{first: true}
	for _, d := range l.house.devices {
		if d.viewer == nil {
			continue
		}
		l.judge(d, now)
		on, to := d.viewer.where()
		wanted[on], wanted[to] = true, true
	}
	l.house.lock.Unlock()
	for i, each := range l.rungs {
		each.feed.want(wanted[i])
	}
}

func (l *ladder) judge(d *device, now time.Time) {
	on, to := d.viewer.where()
	if on < 0 {
		return
	}
	if on != to {
		if now.Sub(d.moved) > tooLong {
			// Nothing came. Stay with what works.
			l.rungs[to].until = now.Add(resting)
			d.viewer.move(on)
			log.Printf("%s: no picture at %dx%d, so back", d.id, l.rungs[to].width, l.rungs[to].height)
		}
		return
	}
	slow := d.slow
	d.slow = false
	if now.Before(d.calm) || now.Sub(d.heard) > 5*time.Second {
		return
	}
	best := l.top()
	next := on
	switch {
	case on > best:
		next = best
	case d.loss > 0.25:
		next = max(0, on-2)
	case d.loss > 0.08 || slow:
		next = max(0, on-1)
	case d.loss < 0.01 && on < best && now.Sub(d.moved) > d.patience && now.After(l.rungs[on+1].until):
		next = on + 1
	}
	if next == on {
		return
	}
	if next < on && d.climbed && now.Sub(d.moved) < 40*time.Second {
		// It was only just all right before that, so wait longer before trying again.
		d.patience = min(d.patience*3, mostClimb)
	}
	log.Printf("%s: loses %.0f%%, to %dx%d at %d kbit", d.id, d.loss*100, l.rungs[next].width, l.rungs[next].height, l.rungs[next].kbit)
	d.climbed = next > on
	d.moved, d.loss, d.calm = now, 0, now.Add(settle)
	d.viewer.move(next)
}

// What one device gets to see. It changes size only where the new one has a picture that
// stands on its own, and numbers the packets on, so the browser sees one film.
type viewer struct {
	track *webrtc.TrackLocalStaticRTP

	lock    sync.Mutex
	live    bool
	on, to  int
	seq     uint16
	stamp   uint32
	last    time.Time
	seqGap  uint16
	timeGap uint32
}

func newViewer(at int) (*viewer, error) {
	track, err := webrtc.NewTrackLocalStaticRTP(videoKind(nil), "picture", "picture")
	return &viewer{track: track, on: -1, to: at, seq: uint16(rand.Uint32()), stamp: rand.Uint32()}, err
}

func (v *viewer) where() (on, to int) {
	v.lock.Lock()
	defer v.lock.Unlock()
	return v.on, v.to
}

func (v *viewer) move(to int) {
	v.lock.Lock()
	defer v.lock.Unlock()
	v.to = to
}

func (v *viewer) begin() {
	v.lock.Lock()
	defer v.lock.Unlock()
	v.live = true
}

func (v *viewer) packet(from int, packet *rtp.Packet) {
	v.lock.Lock()
	defer v.lock.Unlock()
	if !v.live {
		return
	}
	if from != v.on {
		if from != v.to || !standsAlone(packet.Payload) {
			return
		}
		away := uint32(0)
		if v.on >= 0 {
			away = uint32(time.Since(v.last).Seconds() * 90000)
		}
		v.on = from
		v.seqGap = v.seq + 1 - packet.SequenceNumber
		v.timeGap = v.stamp + away + 1 - packet.Timestamp
	}
	mine := *packet
	mine.SequenceNumber += v.seqGap
	mine.Timestamp += v.timeGap
	v.seq, v.stamp, v.last = mine.SequenceNumber, mine.Timestamp, time.Now()
	// Devices that have gone are not a problem of this packet.
	_ = v.track.WriteRTP(&mine)
}

// Whether a picture that needs no others starts here: the encoder puts its settings (kind 7)
// in front of those, alone or in a bundle (kind 24).
func standsAlone(body []byte) bool {
	if len(body) == 0 {
		return false
	}
	switch body[0] & 31 {
	case 7:
		return true
	case 24:
		for at := 1; at+2 < len(body); {
			if body[at+2]&31 == 7 {
				return true
			}
			at += 2 + int(body[at])<<8 + int(body[at+1])
		}
	}
	return false
}
