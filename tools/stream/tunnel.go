package main

import (
	"bufio"
	"context"
	"log"
	"os/exec"
	"regexp"
	"strings"
	"sync"
	"time"
)

var tunnelAddress = regexp.MustCompile(`https://[a-z0-9-]+\.trycloudflare\.com`)

// The way in from the internet: Cloudflare's free tunnels, each with an address of its own. On
// some days an address takes many minutes before it exists. Then a few more are opened, and
// the first one that works is the link. Starting all over again would only make it later.
type tunnels struct {
	bin, local string
	there      func(ctx context.Context, address string, servers []string) error
	found      func(address string, sure bool)
	slow       func()
	problem    func(string)

	lock   sync.Mutex
	lines  []*tunnel
	won    *tunnel
	ended  bool
	named  bool // Cloudflare has given out an address
	active int
}

type tunnel struct {
	command *exec.Cmd
	stop    context.CancelFunc
}

// When to open another one, if there's still no link.
var spares = []time.Duration{25 * time.Second, 50 * time.Second}

func (t *tunnels) run() {
	t.open()
	go func() {
		for _, after := range spares {
			time.Sleep(after)
			t.lock.Lock()
			over, named := t.won != nil || t.ended || t.active == 0, t.named
			t.lock.Unlock()
			if over {
				return
			}
			if named { // if not, there may be no internet at all
				t.slow()
			}
			log.Print("the link takes long, so one more")
			t.open()
		}
	}()
}

func (t *tunnels) open() {
	command := exec.Command(t.bin, "tunnel", "--no-autoupdate", "--url", t.local)
	hideWindow(command)
	out, _ := command.StderrPipe()
	ctx, stop := context.WithCancel(context.Background())
	made := &tunnel{command: command, stop: stop}
	t.lock.Lock()
	if t.ended || t.won != nil {
		t.lock.Unlock()
		stop()
		return
	}
	err := command.Start()
	if err == nil {
		t.lines = append(t.lines, made)
		t.active++
	}
	none := t.active == 0
	t.lock.Unlock()
	if err != nil {
		stop()
		log.Printf("tunnel: %v", err)
		if none {
			t.problem("The link to the outside world didn't start: " + err.Error())
		}
		return
	}
	go func() {
		address, ready, told := "", false, false
		lines := bufio.NewScanner(out)
		for lines.Scan() {
			line := lines.Text()
			if at := tunnelAddress.FindString(line); at != "" && address == "" && !strings.Contains(at, "//api.") {
				address = at
			}
			ready = ready || strings.Contains(line, "Registered tunnel connection")
			if address != "" && ready && !told {
				told = true
				t.lock.Lock()
				t.named = true
				t.lock.Unlock()
				log.Printf("open at %s", address)
				go t.wait(ctx, made, address)
			}
			if strings.Contains(line, " ERR ") {
				log.Printf("tunnel: %s", line)
			}
		}
		_ = command.Wait()
		stop()
		t.lock.Lock()
		t.active--
		lost := !t.ended && (t.won == made || t.won == nil && t.active == 0)
		t.lock.Unlock()
		if lost {
			t.problem("The link to the outside world closed.")
		}
	}()
}

func (t *tunnels) wait(ctx context.Context, mine *tunnel, address string) {
	began := time.Now()
	err := t.there(ctx, address, nil)
	if err != nil && ctx.Err() == nil {
		log.Printf("couldn't check the link from outside: %v", err)
		// Then a wait is the best we can do.
		select {
		case <-ctx.Done():
		case <-time.After(max(0, 15*time.Second-time.Since(began))):
		}
	}
	t.lock.Lock()
	if ctx.Err() != nil || t.won != nil || t.ended {
		t.lock.Unlock()
		return
	}
	t.won = mine
	for _, each := range t.lines {
		if each != mine {
			each.stop()
			_ = each.command.Process.Kill()
		}
	}
	t.lock.Unlock()
	if err == nil {
		log.Printf("the link works from outside, after %.0f s", time.Since(began).Seconds())
	}
	t.found(address, err == nil)
}

func (t *tunnels) stop() {
	t.lock.Lock()
	defer t.lock.Unlock()
	t.ended = true
	for _, each := range t.lines {
		each.stop()
		_ = each.command.Process.Kill()
	}
}
