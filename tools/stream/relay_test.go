package main

import (
	"bytes"
	"io"
	"log"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestRelay(t *testing.T) {
	secret := "secretsecretsecretsecret"
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		if r.Header.Get("Authorization") != "Bearer "+secret || r.URL.Path != "/ididididididididid" || string(body) != `{"ttl":21600}` {
			w.WriteHeader(403)
			return
		}
		w.WriteHeader(201)
		_, _ = io.WriteString(w, `{"iceServers":[{"urls":["stun:a:3478"]},{"urls":["turn:a:3478?transport=udp","turn:a:53?transport=udp","turns:a:443?transport=tcp"],"username":"u","credential":"c"}]}`)
	}))
	defer server.Close()
	before := relayAt
	relayAt = server.URL + "/%s"
	defer func() { relayAt = before }()
	var notes bytes.Buffer
	log.SetOutput(&notes)
	defer log.SetOutput(os.Stderr)
	file := filepath.Join(t.TempDir(), "relay.txt")
	if none, err := findRelay(file); none != nil || err != nil {
		t.Error("no file is fine")
	}
	_ = os.WriteFile(file, []byte("\ufeffididididididididid\r\n"+secret+"\r\n"), 0o600)
	r, err := findRelay(file)
	if err != nil {
		t.Fatal(err)
	}
	got := r.now()
	if len(got) != 1 || len(got[0].URLs) != 2 || got[0].Username != "u" || got[0].Credential != "c" {
		t.Errorf("got %v", got)
	}
	_ = os.WriteFile(file, []byte("ididididididididid\nwrongwrongwrongwrong"), 0o600)
	if r, _ = findRelay(file); r.now() != nil {
		t.Error("a wrong secret gave something")
	}
	_ = os.WriteFile(file, []byte("only one line"), 0o600)
	if _, err = findRelay(file); err == nil {
		t.Error("that isn't a key")
	}
	if said := notes.String(); strings.Contains(said, "idid") || strings.Contains(said, "wrongw") || strings.Contains(said, secret) {
		t.Errorf("the key is in the notes: %s", said)
	}
}
