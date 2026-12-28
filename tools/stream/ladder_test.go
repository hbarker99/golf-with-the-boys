package main

import (
	"testing"
	"time"

	"github.com/pion/rtp"
)

func TestStandsAlone(t *testing.T) {
	for _, each := range []struct {
		body []byte
		want bool
	}{{nil, false}, {[]byte{0x67, 1}, true}, {[]byte{0x41, 1}, false}, {[]byte{0x18, 0, 1, 0x09, 0, 2, 0x67, 1}, true}, {[]byte{0x18, 0, 2, 0x68, 1}, false}, {[]byte{0x7c, 0x85}, false}} {
		if standsAlone(each.body) != each.want {
			t.Errorf("%v: not %v", each.body, each.want)
		}
	}
}

func TestSwitchIsSeamless(t *testing.T) {
	v, err := newViewer(1)
	if err != nil {
		t.Fatal(err)
	}
	v.live = true // without anything going out
	send := func(from int, number uint16, kind byte) uint16 {
		v.packet(from, &rtp.Packet{Header: rtp.Header{SequenceNumber: number}, Payload: []byte{kind, 0}})
		return v.seq
	}
	send(1, 50, 0x41)
	if on, _ := v.where(); on != -1 {
		t.Fatal("began in the middle")
	}
	seq := send(1, 65535, 0x67)
	v.move(3, false)
	// The new one isn't ready yet, so the old one goes on.
	send(3, 9, 0x41)
	if now := send(1, 0, 0x41); now != seq+1 {
		t.Errorf("a gap of %d", now-seq)
	}
	if now := send(3, 10, 0x67); now != seq+2 {
		t.Errorf("%d after %d", now, seq+1)
	}
	if send(1, 1, 0x67) != seq+2 {
		t.Error("the old one still gets through")
	}
	// What never went out leaves no gap.
	v.queue = v.queue[2:]
	v.move(1, true)
	if send(3, 11, 0x67) != seq+1 {
		t.Error("the paused one still gets through")
	}
	if now := send(1, 2, 0x67); now != seq+2 {
		t.Errorf("a gap of %d after a pause", now-seq-1)
	}
}

func TestOneClock(t *testing.T) {
	began := time.Now().Add(-time.Second)
	one, other := &wall{began: began}, &wall{began: began}
	a, b, c := &rtp.Packet{Header: rtp.Header{Timestamp: 5}}, &rtp.Packet{Header: rtp.Header{Timestamp: 5}}, &rtp.Packet{Header: rtp.Header{Timestamp: 4000000}}
	one.stamp(a)
	one.stamp(b)
	other.stamp(c)
	if a.Timestamp != b.Timestamp || c.Timestamp-a.Timestamp > 900 || a.Timestamp < 89000 {
		t.Errorf("%d %d %d", a.Timestamp, b.Timestamp, c.Timestamp)
	}
}

func TestJudge(t *testing.T) {
	now := time.Now()
	h := &house{devices: map[string]*device{}}
	l := &ladder{house: h, top: func() int { return 5 }}
	for _, each := range sizes {
		l.rungs = append(l.rungs, &rung{size: each, feed: &feed{}})
	}
	v, _ := newViewer(3)
	v.on = 3
	d := &device{viewer: v, small: true, heard: now, moved: now.Add(-20 * time.Second), climbed: true, loss: 0.1}
	h.devices["a"] = d
	step := func(want int, paused bool) {
		t.Helper()
		l.judge(d, now)
		on, to := v.where()
		if to != want || paused != (on == -1) {
			t.Errorf("on %d to %d, not %d", on, to, want)
		}
		v.on = to
		now = now.Add(settle + time.Second)
		d.heard = now
	}
	step(2, true) // loses too much
	if d.patience[3] != 3*climbs || d.patience[2] != 0 {
		t.Errorf("patience %v", d.patience)
	}
	step(2, false) // not again already
	now = now.Add(3 * climbs)
	d.heard = now
	step(3, false)
	d.late = 200 * time.Millisecond
	step(2, true) // piling up, with nothing lost
	d.late = 80 * time.Millisecond
	now = now.Add(time.Minute)
	d.heard = now
	step(2, false) // not bad, but no reason to ask for more
	d.late = 3 * time.Second
	step(0, true)
	d.late = 3 * time.Second
	step(0, true) // nothing lighter, so only a pause
	// A phone never gets the biggest.
	v.on, v.to, d.moved = forPhone, forPhone, now.Add(-time.Hour)
	step(forPhone, false)
	// Nothing gets shown while they look at something else, and that's no reason for less.
	d.lateAt, d.calm, d.away = now.Add(-time.Minute), now.Add(-time.Minute), true
	l.rungs[forPhone].feed.last = time.Now()
	step(forPhone, false)
	d.away = false
	step(forPhone-2, true)
	// Nor is a browser that can't tell.
	v.on, v.to, d.lateAt = forPhone, forPhone, time.Time{}
	l.rungs[forPhone].feed.last = time.Now()
	step(forPhone, false)
	// A size that never shows up.
	v.on, v.to, d.before, d.moved, d.loss = -1, 3, 2, now.Add(-tooLong*2), 0
	l.judge(d, now)
	if _, to := v.where(); to != 2 || !l.rungs[3].until.After(now) {
		t.Error("still waiting for it")
	}
}

func TestMissing(t *testing.T) {
	v, _ := newViewer(0)
	v.on, v.repeat = 0, 1e5
	v.kept[7] = &sent{packet: &rtp.Packet{Header: rtp.Header{SequenceNumber: 7}, Payload: make([]byte, 1000)}, at: time.Now().Add(-time.Second)}
	for range 10 {
		v.missing([]uint16{7, 8, 519})
	}
	if v.again != 1 {
		t.Errorf("sent %d times at once", v.again)
	}
	for range 5 {
		v.kept[7].at = time.Now().Add(-time.Second)
		v.missing([]uint16{7})
	}
	if v.again != 2 {
		t.Errorf("sent %d times in all", v.again)
	}
}
