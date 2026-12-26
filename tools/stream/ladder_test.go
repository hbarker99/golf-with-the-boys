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
	v, err := newViewer(first)
	if err != nil {
		t.Fatal(err)
	}
	v.begin()
	send := func(from int, number uint16, stamp uint32, kind byte) (uint16, uint32) {
		v.packet(from, &rtp.Packet{Header: rtp.Header{SequenceNumber: number, Timestamp: stamp}, Payload: []byte{kind, 0}})
		return v.seq, v.stamp
	}
	send(first, 50, 1000, 0x41)
	if on, _ := v.where(); on != -1 {
		t.Fatal("began in the middle")
	}
	seq, stamp := send(first, 65535, 1000, 0x67)
	v.move(3)
	// The new one isn't ready yet, so the old one goes on.
	send(3, 9, 7, 0x41)
	if now, _ := send(first, 0, 2500, 0x41); now != seq+1 {
		t.Errorf("a gap of %d", now-seq)
	}
	seq, stamp = v.seq, v.stamp
	now, later := send(3, 10, 99, 0x67)
	if on, _ := v.where(); on != 3 || now != seq+1 || later-stamp > 9000 || later == stamp {
		t.Errorf("on %d, %d after %d, %d after %d", on, now, seq, later, stamp)
	}
	if again, _ := send(first, 1, 4000, 0x67); again != now {
		t.Error("the old one still gets through")
	}
}

func TestJudge(t *testing.T) {
	now := time.Now()
	l := &ladder{house: &house{}, top: func() int { return 3 }}
	for _, each := range sizes {
		l.rungs = append(l.rungs, &rung{size: each})
	}
	v, _ := newViewer(2)
	v.on = 2
	d := &device{viewer: v, heard: now, moved: now.Add(-10 * time.Second), patience: climbs, climbed: true, loss: 0.1}
	step := func(want int) {
		t.Helper()
		l.judge(d, now)
		_, to := v.where()
		if to != want {
			t.Errorf("to %d, not %d", to, want)
		}
		v.on = to
		now = now.Add(settle + time.Second)
		d.heard = now
	}
	step(1) // loses too much
	if d.patience != 3*climbs {
		t.Errorf("patience %v", d.patience)
	}
	step(1) // not again already
	now = now.Add(3 * climbs)
	d.heard = now
	step(2)
	d.loss = 0.5
	step(0) // far too much
	d.loss = 0.5
	step(0)
	// A size that never shows up.
	v.on, v.to, d.moved, d.loss = 1, 2, now.Add(-tooLong*2), 0
	l.judge(d, now)
	if _, to := v.where(); to != 1 || !l.rungs[2].until.After(now) {
		t.Error("still waiting for it")
	}
}
