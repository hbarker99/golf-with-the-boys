package main

import (
	"encoding/binary"
	"log"
	"net/http"
	"sync"
	"time"

	"github.com/gorilla/websocket"
	"github.com/pion/rtp"
	"github.com/pion/rtp/codecs"
)

// The long way round, for networks that don't let two houses talk straight to each other,
// as phone networks often don't. The same picture goes through the tunnel instead. That way
// nothing gets lost, but it can pile up, so whoever falls behind skips to a newer picture.
//
// Every message is a letter, a number to send back as proof, and the picture or the sound:
//
//	K  a picture that stands on its own
//	P  a picture that needs the ones before it
//	A  sound, 16 bit, one channel, at half the game's rate
const (
	mostBehind = 700 * time.Millisecond
	mostQueued = 90
)

type watcher struct {
	out     chan []byte
	number  uint32
	sent    map[uint32]time.Time
	skip    bool
	skipped int
}

type film struct {
	rate     int
	lock     sync.Mutex
	watchers map[*watcher]bool
	open     codecs.H264Packet
	picture  []byte
	broken   bool
	next     uint16
	sound    []byte
}

func newFilm(rate int) *film {
	return &film{rate: rate, watchers: map[*watcher]bool{}, broken: true}
}

func isKey(picture []byte) bool {
	for i := 0; i+3 < len(picture); i++ {
		if picture[i] == 0 && picture[i+1] == 0 && picture[i+2] == 1 && picture[i+3]&31 == 5 {
			return true
		}
	}
	return false
}

// Puts the pieces of a picture back together.
func (f *film) packet(packet *rtp.Packet) {
	f.lock.Lock()
	defer f.lock.Unlock()
	if packet.SequenceNumber != f.next {
		f.broken = true
	}
	f.next = packet.SequenceNumber + 1
	part, err := f.open.Unmarshal(packet.Payload)
	if err != nil {
		f.broken = true
	}
	f.picture = append(f.picture, part...)
	if !packet.Marker {
		return
	}
	whole, broken := f.picture, f.broken
	f.picture, f.broken = nil, false
	if broken || len(whole) == 0 {
		for each := range f.watchers {
			each.skip = true
		}
		return
	}
	kind := byte('P')
	if isKey(whole) {
		kind = 'K'
	}
	now := time.Now()
	for each := range f.watchers {
		behind := time.Duration(0)
		for _, at := range each.sent {
			behind = max(behind, now.Sub(at))
		}
		if behind > mostBehind && !each.skip {
			each.skip = true
			each.skipped++
		}
		if each.skip && (kind != 'K' || behind > mostBehind/2) {
			continue
		}
		each.skip = false
		each.number++
		each.sent[each.number] = now
		each.send(kind, each.number, whole)
	}
}

func (w *watcher) send(kind byte, number uint32, body []byte) {
	message := make([]byte, 5, 5+len(body))
	message[0] = kind
	binary.LittleEndian.PutUint32(message[1:], number)
	select {
	case w.out <- append(message, body...):
	default:
		w.skip = true
	}
}

// Sound is small enough to send as it is, which every browser can play.
func (f *film) samples(stereo []byte) {
	f.lock.Lock()
	defer f.lock.Unlock()
	if len(f.watchers) == 0 {
		return
	}
	for at := 0; at+8 <= len(stereo); at += 8 {
		sum := 0
		for i := range 4 {
			sum += int(int16(binary.LittleEndian.Uint16(stereo[at+i*2:])))
		}
		f.sound = binary.LittleEndian.AppendUint16(f.sound, uint16(int16(sum/4)))
	}
	if len(f.sound) < f.rate/2/25*2 {
		return
	}
	for each := range f.watchers {
		if !each.skip {
			each.send('A', 0, f.sound)
		}
	}
	f.sound = nil
}

func (h *house) serveFilm(w http.ResponseWriter, r *http.Request) {
	socket, err := upgrade.Upgrade(w, r, nil)
	if err != nil {
		return
	}
	defer socket.Close()
	socket.SetReadLimit(1024)
	_ = socket.SetReadDeadline(time.Now().Add(10 * time.Second))
	var first hello
	if socket.ReadJSON(&first) != nil {
		return
	}
	h.lock.Lock()
	d := h.devices[first.ID]
	h.lock.Unlock()
	// Only for somebody who is in already, and who got this secret when they came in.
	if !h.round || d == nil || first.Code != d.pass {
		return
	}
	f := h.film
	made := &watcher{out: make(chan []byte, mostQueued), sent: map[uint32]time.Time{}, skip: true}
	if socket.WriteJSON(map[string]any{"t": "film", "rate": f.rate / 2}) != nil {
		return
	}
	f.lock.Lock()
	f.watchers[made] = true
	f.lock.Unlock()
	log.Printf("%s: picture through the tunnel", d.id)
	h.tell(map[string]any{"t": "picture", "device": d.id, "state": "tunnel"})
	gone := make(chan struct{})
	go func() {
		defer close(gone)
		for {
			_ = socket.SetReadDeadline(time.Now().Add(20 * time.Second))
			kind, body, err := socket.ReadMessage()
			if err != nil {
				return
			}
			if kind == websocket.BinaryMessage && len(body) == 4 {
				number := binary.LittleEndian.Uint32(body)
				f.lock.Lock()
				// They arrive in order, so everything before it has arrived too.
				for each := range made.sent {
					if each <= number {
						delete(made.sent, each)
					}
				}
				f.lock.Unlock()
			}
		}
	}()
	check := time.NewTicker(time.Second)
	defer check.Stop()
	seconds, total := 0, 0
	for open := true; open; {
		select {
		case message := <-made.out:
			_ = socket.SetWriteDeadline(time.Now().Add(10 * time.Second))
			open = socket.WriteMessage(websocket.BinaryMessage, message) == nil
			total += len(message)
		case <-check.C:
			seconds++
			f.lock.Lock()
			late := made.skip || made.skipped > 0
			made.skipped = 0
			f.lock.Unlock()
			h.lock.Lock()
			// Falling behind is this way's kind of losing packets.
			if late && seconds > 2 {
				d.loss = 0.3
			} else {
				d.loss *= 0.6
			}
			d.heard = time.Now()
			h.lock.Unlock()
			if seconds%10 == 0 {
				log.Printf("%s: %.1f Mbps through the tunnel", d.id, float64(total)*8/10/1e6)
				total = 0
			}
		case <-gone:
			open = false
		case <-d.gone:
			open = false
		}
	}
	f.lock.Lock()
	delete(f.watchers, made)
	f.lock.Unlock()
}
