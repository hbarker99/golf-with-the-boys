package main

import (
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"sync/atomic"
	"testing"
	"time"
)

// A router that says yes to everything, and remembers what it was asked.
func pretendRouter(address string, seconds int, asked *[]string) *httptest.Server {
	kind := "urn:schemas-upnp-org:service:WANIPConnection:1"
	mux := http.NewServeMux()
	mux.HandleFunc("/root.xml", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "text/xml")
		fmt.Fprintf(w, `<?xml version="1.0"?><root xmlns="urn:schemas-upnp-org:device-1-0"><specVersion><major>1</major><minor>0</minor></specVersion><device><deviceType>urn:schemas-upnp-org:device:InternetGatewayDevice:1</deviceType><friendlyName>x</friendlyName><UDN>uuid:1</UDN><serviceList><service><serviceType>%s</serviceType><serviceId>a</serviceId><SCPDURL>/s</SCPDURL><controlURL>/control</controlURL><eventSubURL>/e</eventSubURL></service></serviceList></device></root>`, kind)
	})
	mux.HandleFunc("/control", func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		action := strings.Trim(r.Header.Get("SOAPACTION"), `"`)
		action = action[strings.Index(action, "#")+1:]
		*asked = append(*asked, action+" "+string(body))
		w.Header().Set("Content-Type", "text/xml")
		fmt.Fprintf(w, `<?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><u:%sResponse xmlns:u="%s"><NewExternalIPAddress>%s</NewExternalIPAddress><NewInternalPort>1</NewInternalPort><NewInternalClient>127.0.0.1</NewInternalClient><NewEnabled>1</NewEnabled><NewPortMappingDescription>Golf with the boys</NewPortMappingDescription><NewLeaseDuration>%d</NewLeaseDuration></u:%sResponse></s:Body></s:Envelope>`, action, kind, address, seconds, action)
	})
	return httptest.NewServer(mux)
}

func TestDoor(t *testing.T) {
	var asked []string
	server := pretendRouter("81.2.3.4", 180, &asked)
	defer server.Close()
	at, _ := url.Parse(server.URL + "/root.xml")
	made, err := openDoor(at, filepath.Join(t.TempDir(), "port"))
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(made.way(), fmt.Sprintf("81.2.3.4 %d typ srflx", made.port)) {
		t.Errorf("wrong way in: %s", made.way())
	}
	made.shut()
	if len(asked) != 4 || !strings.HasPrefix(asked[1], "AddPortMapping") || !strings.HasPrefix(asked[3], "DeletePortMapping") {
		t.Fatalf("asked for %v", asked)
	}
	port := fmt.Sprintf(">%d<", made.port)
	if !strings.Contains(asked[1], port) || !strings.Contains(asked[3], port) || !strings.Contains(asked[1], "<NewLeaseDuration>180<") {
		t.Errorf("wrong port or time: %v", asked)
	}
	_ = made.mux.Close()
}

func TestDoorBehindAnother(t *testing.T) {
	var asked []string
	server := pretendRouter("100.70.1.2", 180, &asked)
	defer server.Close()
	at, _ := url.Parse(server.URL + "/root.xml")
	if _, err := openDoor(at, filepath.Join(t.TempDir(), "port")); err == nil || !strings.Contains(err.Error(), "shares one address") {
		t.Errorf("got %v", err)
	}
	if len(asked) != 1 {
		t.Errorf("a port was opened for nothing: %v", asked)
	}
}

// A router that only counts.
type counting struct {
	name           string
	opened, closed atomic.Int32
}

func (c *counting) AddPortMapping(string, uint16, string, uint16, string, bool, string, uint32) error {
	c.opened.Add(1)
	return nil
}
func (c *counting) DeletePortMapping(string, uint16, string) error { c.closed.Add(1); return nil }
func (c *counting) GetSpecificPortMappingEntry(string, uint16, string) (uint16, string, bool, string, uint32, error) {
	return 4000, "127.0.0.1", true, c.name, 60, nil
}
func (c *counting) GetExternalIPAddress() (string, error) { return "81.2.3.4", nil }
func (c *counting) LocalAddr() net.IP                     { return net.IPv4(127, 0, 0, 1) }

func TestDoorHeldThenClosed(t *testing.T) {
	r := &counting{}
	d := &door{router: r, port: 4000, done: make(chan struct{})}
	go d.hold(5 * time.Millisecond)
	time.Sleep(100 * time.Millisecond)
	if r.opened.Load() < 3 {
		t.Errorf("only asked %d times", r.opened.Load())
	}
	d.shut()
	time.Sleep(20 * time.Millisecond)
	then := r.opened.Load()
	time.Sleep(50 * time.Millisecond)
	if r.opened.Load() != then || r.closed.Load() != 1 {
		t.Error("still asking after it was closed")
	}
}

func TestDoorForGood(t *testing.T) {
	var asked []string
	server := pretendRouter("81.2.3.4", 0, &asked)
	defer server.Close()
	at, _ := url.Parse(server.URL + "/root.xml")
	if _, err := openDoor(at, filepath.Join(t.TempDir(), "port")); err == nil || !strings.Contains(err.Error(), "for good") {
		t.Errorf("got %v", err)
	}
	if !strings.HasPrefix(asked[len(asked)-1], "DeletePortMapping") {
		t.Errorf("left open: %v", asked)
	}
}

func TestDoorLeftOpen(t *testing.T) {
	left := filepath.Join(t.TempDir(), "port")
	_ = os.WriteFile(left, []byte("4000"), 0o600)
	ours, other := &counting{name: doorway}, &counting{name: "somebody else"}
	tidy(ours, left)
	tidy(other, left)
	if ours.closed.Load() != 1 || other.closed.Load() != 0 {
		t.Errorf("closed %d of ours and %d of others", ours.closed.Load(), other.closed.Load())
	}
}
