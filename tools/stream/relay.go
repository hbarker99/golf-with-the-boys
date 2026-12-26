package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"sync"
	"time"

	"github.com/pion/webrtc/v4"
)

// Some networks don't let two devices talk straight to each other at all. Then a relay on the
// internet passes everything on: Cloudflare's, with a key of the host's own. The key is in
// relay.txt next to this program, its ID on the first line and its secret on the second. It
// never leaves this computer except to Cloudflare, who give logins for it that end by
// themselves, and only those go to the players' browsers.
const (
	relayTime  = 6 * time.Hour
	relayRenew = 2 * time.Hour
)

var relayAt = "https://rtc.live.cloudflare.com/v1/turn/keys/%s/credentials/generate-ice-servers"

type relay struct {
	id, secret string

	lock    sync.Mutex
	servers []webrtc.ICEServer
	since   time.Time
}

var goodKey = regexp.MustCompile(`^[A-Za-z0-9_-]{16,200}$`)

// Nothing at all if there is no file.
func findRelay(path string) (*relay, error) {
	if path == "" {
		if me, err := os.Executable(); err == nil {
			path = filepath.Join(filepath.Dir(me), "relay.txt")
		}
	}
	body, err := os.ReadFile(path)
	if os.IsNotExist(err) {
		return nil, nil
	}
	if err != nil {
		return nil, fmt.Errorf("can't read relay.txt")
	}
	words := strings.Fields(strings.TrimPrefix(string(body), "\ufeff"))
	if len(words) != 2 || !goodKey.MatchString(words[0]) || !goodKey.MatchString(words[1]) {
		return nil, fmt.Errorf("relay.txt should have the ID on the first line and the secret on the second, and nothing else")
	}
	return &relay{id: words[0], secret: words[1]}, nil
}

// Servers with a fresh login. When Cloudflare doesn't answer, the last one is good for a while.
func (r *relay) now() []webrtc.ICEServer {
	r.lock.Lock()
	defer r.lock.Unlock()
	if time.Since(r.since) < relayRenew {
		return r.servers
	}
	found, err := r.ask()
	if err != nil {
		log.Printf("relay: %v", err)
		if time.Since(r.since) > relayTime {
			return nil
		}
		return r.servers
	}
	if r.servers == nil {
		log.Print("relay: ready")
	}
	r.servers, r.since = found, time.Now()
	return found
}

func (r *relay) ask() ([]webrtc.ICEServer, error) {
	body, _ := json.Marshal(map[string]int{"ttl": int(relayTime.Seconds())})
	ask, err := http.NewRequest("POST", fmt.Sprintf(relayAt, r.id), bytes.NewReader(body))
	if err != nil {
		return nil, fmt.Errorf("that ID can't be right")
	}
	ask.Header.Set("Authorization", "Bearer "+r.secret)
	ask.Header.Set("Content-Type", "application/json")
	reply, err := (&http.Client{Timeout: 6 * time.Second}).Do(ask)
	if err != nil {
		// The error has the whole address in it, and so the ID.
		return nil, fmt.Errorf("Cloudflare can't be reached")
	}
	defer reply.Body.Close()
	if reply.StatusCode/100 != 2 {
		return nil, fmt.Errorf("Cloudflare says no (%d). Is relay.txt right?", reply.StatusCode)
	}
	var said struct {
		IceServers []struct {
			URLs                 []string
			Username, Credential string
		}
	}
	if err := json.NewDecoder(reply.Body).Decode(&said); err != nil {
		return nil, fmt.Errorf("Cloudflare's answer makes no sense")
	}
	var found []webrtc.ICEServer
	for _, each := range said.IceServers {
		var urls []string
		for _, url := range each.URLs {
			// Browsers don't allow port 53, and waste time on it.
			if strings.HasPrefix(url, "turn") && !strings.Contains(url, ":53?") && !strings.HasSuffix(url, ":53") {
				urls = append(urls, url)
			}
		}
		if len(urls) > 0 {
			found = append(found, webrtc.ICEServer{URLs: urls, Username: each.Username, Credential: each.Credential})
		}
	}
	if len(found) == 0 {
		return nil, fmt.Errorf("Cloudflare gave no relays")
	}
	return found, nil
}
