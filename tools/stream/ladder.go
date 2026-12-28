package main

import (
	"encoding/json"
	"fmt"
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

var sizes = []size{{640, 360, 30, 500}, {960, 540, 30, 1200}, {1280, 720, 30, 2000}, {1280, 720, 60, 3200}, {1600, 900, 60, 5500}, {1920, 1080, 60, 9000}}

const (
	first    = 1 // where everybody starts, always being made
	hdSixty  = 3 // the most that the game's own pictures are good for
	forPhone = 4 // more than this can't be seen on a small screen

	settle    = 1500 * time.Millisecond // after a change, what was still on its way has to clear
	climbs    = 3 * time.Second         // how long all has to be well before trying a better one
	bigClimbs = 12 * time.Second        // and the same above 720p, where it is most often too much
	mostClimb = 5 * time.Minute
	tooLong   = 6 * time.Second // for a new size to show up
	resting   = time.Minute     // for a size that didn't

	// How long pictures wait somewhere on the way, on top of how long the way is. A phone's
	// network doesn't lose what is too much for it. It keeps it, and everything gets later.
	piling = 150 * time.Millisecond
	clear  = 50 * time.Millisecond
)

type rung struct {
	size
	feed *feed
	// Didn't work, so not before this time.
	until time.Time
	// Last time it was started afresh for somebody.
	started time.Time
}

// Every size comes from an ffmpeg with a clock of its own. The browser would take the
// difference for a delay, and hold the picture back to match. So pictures carry the time at
// which they got here instead, which is the same clock for all sizes.
type wall struct {
	began time.Time
	from  uint32
	now   uint32
	any   bool
}

func (w *wall) stamp(packet *rtp.Packet) {
	if !w.any || packet.Timestamp != w.from {
		next := uint32(uint64(time.Since(w.began).Milliseconds()) * 90)
		if w.any && int32(next-w.now) <= 0 {
			next = w.now + 90
		}
		w.any, w.from, w.now = true, packet.Timestamp, next
	}
	packet.Timestamp = w.now
}

type ladder struct {
	house *house
	rungs []*rung
	top   func() int
	paced time.Time
	quiet int
}

func newLadder(h *house, p *picture, tall int) (*ladder, error) {
	l := &ladder{house: h}
	began := time.Now()
	for i, each := range sizes {
		own := &wall{began: began}
		made, err := newFeed("picture "+string(rune('1'+i)), p.ffmpeg, 90000, func(port int) []string { return p.args(each, port) }, func(packet *rtp.Packet) {
			own.stamp(packet)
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

// The game says how fast it went. With how fast the filming went, the log can tell a slow
// computer from a slow line. Only what stands out, and now and then the rest.
func (l *ladder) pace(body []byte) {
	var said struct {
		Fps, Worst float64
		Doing      string
	}
	if json.Unmarshal(body, &said) != nil {
		return
	}
	now := time.Now()
	past := now.Sub(l.paced)
	l.paced = now
	words, odd := "", said.Fps < 50 || said.Worst > 100
	for _, each := range l.rungs {
		wanted, frames, hole := each.feed.pace()
		if !wanted || past > time.Minute {
			continue
		}
		fps := float64(frames) / past.Seconds()
		words += fmt.Sprintf(", %dx%d %.0f (%d ms)", each.width, each.height, fps, hole.Milliseconds())
		odd = odd || fps < float64(each.fps)*0.8 || hole > 150*time.Millisecond
	}
	if l.quiet++; odd || l.quiet >= 12 {
		l.quiet = 0
		log.Printf("the game: %.0f pictures a second (%.0f ms at worst), %.60q. Filmed%s", said.Fps, said.Worst, said.Doing, words)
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
	if on != to {
		if now.Sub(d.moved) > tooLong && d.before != to {
			// Nothing came. Stay with what works.
			l.rungs[to].until = now.Add(resting)
			log.Printf("%s: no picture at %dx%d, so back", d.id, l.rungs[to].width, l.rungs[to].height)
			d.moved = now
			d.viewer.move(d.before, false)
		}
		return
	}
	slow := d.slow
	d.slow = false
	if d.away || now.Before(d.calm) || now.Sub(d.heard) > 5*time.Second {
		return
	}
	best := l.top()
	if d.small {
		best = min(best, forPhone)
	}
	if now.Sub(d.moved) > 2*time.Minute {
		// It holds here after all.
		d.patience[on] = 0
	}
	wait := max(climbs, d.patience[min(on+1, len(sizes)-1)])
	if on >= hdSixty {
		wait = max(wait, bigClimbs)
	}
	// Pictures that stop coming are the worst way of being late. Not every browser can tell.
	seen := d.lateAt
	if seen.Before(d.calm) {
		seen = d.calm
	}
	stuck := !d.lateAt.IsZero() && l.rungs[on].feed.steady() && now.Sub(seen) > 2500*time.Millisecond
	next := on
	switch {
	case on > best:
		next = best
	case d.loss > 0.25 || d.late > 4*piling || stuck:
		next = max(0, on-2)
	case d.loss > 0.08 || d.late > piling || slow:
		next = max(0, on-1)
	case d.loss < 0.02 && d.late < clear && on < best && now.Sub(d.moved) > wait && now.After(l.rungs[on+1].until):
		next = on + 1
	}
	if next == on {
		if d.late > 2*piling || stuck {
			// Nothing lighter to go to, but a pause still lets the pile clear.
			log.Printf("%s: %d ms behind, so a pause", d.id, d.late.Milliseconds())
			d.viewer.move(on, true)
			l.fresh(on)
			d.late, d.calm = 0, now.Add(settle)
		}
		return
	}
	if next < on && d.climbed && now.Sub(d.moved) < 40*time.Second {
		// It was only just all right before that, so wait longer before trying again.
		// Only this size: the ones below it may be fine.
		d.patience[on] = min(max(d.patience[on], climbs)*3, mostClimb)
	}
	log.Printf("%s: loses %.0f%%, %d ms behind, to %dx%d at %d kbit", d.id, d.loss*100, d.late.Milliseconds(), l.rungs[next].width, l.rungs[next].height, l.rungs[next].kbit)
	d.climbed = next > on
	d.before = on
	d.moved, d.loss, d.late, d.calm = now, 0, 0, now.Add(settle)
	// On the way down nothing more of the big one goes out, so that the line clears.
	d.viewer.move(next, next < on)
	if next < on {
		l.fresh(next)
	}
}

// A new start gives a picture that stands on its own, at once. Only if nobody else is watching.
func (l *ladder) fresh(which int) {
	watched := 0
	for _, each := range l.house.devices {
		if each.viewer != nil {
			if on, to := each.viewer.where(); on == which || to == which {
				watched++
			}
		}
	}
	if watched <= 1 && time.Since(l.rungs[which].started) > 10*time.Second {
		l.rungs[which].started = time.Now()
		l.rungs[which].feed.restart()
	}
}

// What one device gets to see. It changes size only where the new one has a picture that
// stands on its own, and numbers the packets on, so the browser sees one film.
type viewer struct {
	track *webrtc.TrackLocalStaticRTP

	lock   sync.Mutex
	live   bool
	on, to int
	seq    uint16
	seqGap uint16

	// What still has to go out, at a pace that doesn't flood the line.
	queue []*rtp.Packet
	more  chan struct{}
	done  chan struct{}
	// What went out lately, in case something gets lost.
	kept   [512]*sent
	repeat float64 // how many bytes may be sent again just now
	since  time.Time
	again  int
	trip   time.Duration
}

type sent struct {
	packet *rtp.Packet
	at     time.Time
	times  int
}

func newViewer(at int) (*viewer, error) {
	track, err := webrtc.NewTrackLocalStaticRTP(videoKind(nil), "picture", "picture")
	return &viewer{track: track, on: -1, to: at, seq: uint16(rand.Uint32()), since: time.Now(),
		trip: 100 * time.Millisecond, more: make(chan struct{}, 1), done: make(chan struct{})}, err
}

func (v *viewer) where() (on, to int) {
	v.lock.Lock()
	defer v.lock.Unlock()
	return v.on, v.to
}

// With a pause, nothing goes out until the new size has a picture that stands on its own.
func (v *viewer) move(to int, pause bool) {
	v.lock.Lock()
	defer v.lock.Unlock()
	v.to = to
	if pause {
		v.on = -1
		// They were numbered, and what never went out mustn't look lost.
		if len(v.queue) > 0 {
			v.seq = v.queue[0].SequenceNumber - 1
			v.queue = nil
		}
		v.kept = [512]*sent{}
	}
}

func (v *viewer) begin() {
	v.lock.Lock()
	defer v.lock.Unlock()
	if !v.live {
		v.live = true
		go v.run()
	}
}

func (v *viewer) end() {
	v.lock.Lock()
	defer v.lock.Unlock()
	if v.live {
		v.live = false
		close(v.done)
	}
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
		v.on = from
		v.seqGap = v.seq + 1 - packet.SequenceNumber
	}
	mine := *packet
	mine.Payload = append([]byte(nil), packet.Payload...) // the next one goes in the same place
	mine.SequenceNumber += v.seqGap
	v.seq = mine.SequenceNumber
	v.queue = append(v.queue, &mine)
	v.nudge()
}

func (v *viewer) nudge() {
	select {
	case v.more <- struct{}{}:
	default:
	}
}

// A whole picture arrives at once. Sent like that it would overflow whatever is narrow on the
// way, so it goes out a little faster than it plays.
func (v *viewer) run() {
	free := time.Now()
	for {
		v.lock.Lock()
		if len(v.queue) == 0 {
			v.lock.Unlock()
			select {
			case <-v.more:
				continue
			case <-v.done:
				return
			}
		}
		next := v.queue[0]
		v.queue = v.queue[1:]
		v.kept[next.SequenceNumber%512] = &sent{packet: next, at: time.Now()}
		rate := float64(sizes[max(v.on, 0)].kbit) * 1000 / 8 * 3
		// If it can't keep up like this, then faster.
		rate *= 1 + float64(len(v.queue))/100
		v.lock.Unlock()
		// Devices that have gone are not a problem of this packet.
		_ = v.track.WriteRTP(next)
		now := time.Now()
		if free.Before(now.Add(-5 * time.Millisecond)) {
			free = now.Add(-5 * time.Millisecond)
		}
		free = free.Add(time.Duration(float64(len(next.Payload)+40) / rate * float64(time.Second)))
		if ahead := free.Sub(now); ahead > time.Millisecond {
			select {
			case <-time.After(ahead):
			case <-v.done:
				return
			}
		}
	}
}

// The browser misses something. It asks again and again, faster than an answer can get there on
// a slow line, and answering all of that would choke the line for good. So everything goes out
// once more at most twice, not before the last one can have arrived, and not too much in all.
func (v *viewer) missing(numbers []uint16) {
	v.lock.Lock()
	defer v.lock.Unlock()
	now := time.Now()
	most := float64(sizes[max(v.on, 0)].kbit) * 1000 / 8
	v.repeat = min(most*0.25, v.repeat+now.Sub(v.since).Seconds()*most*0.2)
	v.since = now
	for _, number := range numbers {
		it := v.kept[number%512]
		if it == nil || it.packet.SequenceNumber != number || it.times >= 2 || now.Sub(it.at) < v.trip && it.times > 0 || v.repeat < 0 {
			continue
		}
		it.times++
		it.at = now
		v.again++
		v.repeat -= float64(len(it.packet.Payload) + 40)
		_ = v.track.WriteRTP(it.packet)
	}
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
