//go:build !windows

package main

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// Says what cloudflared says, with another address every time.
func pretendTunnel(t *testing.T, then string) string {
	t.Helper()
	folder := t.TempDir()
	bin := filepath.Join(folder, "tunnel.sh")
	words := `#!/bin/sh
echo x >> "` + folder + `/count"
n=$(wc -l < "` + folder + `/count" | tr -d ' ')
echo "INF |  https://some-words-$n.trycloudflare.com  |" >&2
echo "INF Registered tunnel connection" >&2
` + then + "\n"
	if err := os.WriteFile(bin, []byte(words), 0o700); err != nil {
		t.Fatal(err)
	}
	return bin
}

func TestTunnels(t *testing.T) {
	before := spares
	spares = []time.Duration{300 * time.Millisecond, 300 * time.Millisecond}
	defer func() { spares = before }()
	for _, each := range []struct {
		name, then string
		there      func(ctx context.Context, address string, _ []string) error
		want       string
		sure, slow bool
	}{
		{"at once", "exec sleep 60", func(context.Context, string, []string) error { return nil }, "1", true, false},
		{"the second one is first", "exec sleep 60", func(ctx context.Context, address string, _ []string) error {
			if strings.Contains(address, "-2.") {
				return nil
			}
			<-ctx.Done()
			return ctx.Err()
		}, "2", true, true},
		{"can't look", "exec sleep 60", func(ctx context.Context, address string, _ []string) error { return errors.New("no") }, "", false, true},
		{"gone", "sleep 0.1", func(ctx context.Context, _ string, _ []string) error { <-ctx.Done(); return ctx.Err() }, "lost", false, false},
	} {
		t.Run(each.name, func(t *testing.T) {
			said, slow := make(chan string, 9), make(chan bool, 9)
			sure := false
			all := &tunnels{bin: pretendTunnel(t, each.then), there: each.there, slow: func() { slow <- true },
				found: func(address string, ok bool) { sure = ok; said <- address }, problem: func(string) { said <- "lost" }}
			all.run()
			select {
			case got := <-said:
				if !strings.Contains(got, each.want) || sure != each.sure || (len(slow) > 0) != each.slow {
					t.Errorf("%s, sure %v, slow %v", got, sure, len(slow) > 0)
				}
			case <-time.After(20 * time.Second):
				t.Fatal("nothing")
			}
			time.Sleep(time.Second)
			all.lock.Lock()
			if each.want != "lost" && all.active != 1 {
				t.Errorf("%d left", all.active)
			}
			all.lock.Unlock()
			all.stop()
			time.Sleep(200 * time.Millisecond)
			if len(said) > 0 {
				t.Errorf("and then %s", <-said)
			}
		})
	}
}
