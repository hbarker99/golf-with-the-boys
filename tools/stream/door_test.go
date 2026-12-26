package main

import (
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
)

// A router that says yes to everything, and remembers what it was asked.
func pretendRouter(address string, asked *[]string) *httptest.Server {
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
		fmt.Fprintf(w, `<?xml version="1.0"?><s:Envelope xmlns:s="http://schemas.xmlsoap.org/soap/envelope/"><s:Body><u:%sResponse xmlns:u="%s"><NewExternalIPAddress>%s</NewExternalIPAddress></u:%sResponse></s:Body></s:Envelope>`, action, kind, address, action)
	})
	return httptest.NewServer(mux)
}

func TestDoor(t *testing.T) {
	var asked []string
	server := pretendRouter("81.2.3.4", &asked)
	defer server.Close()
	at, _ := url.Parse(server.URL + "/root.xml")
	made, err := openDoor(at)
	if err != nil {
		t.Fatal(err)
	}
	if !strings.Contains(made.way(), fmt.Sprintf("81.2.3.4 %d typ srflx", made.port)) {
		t.Errorf("wrong way in: %s", made.way())
	}
	made.shut()
	if len(asked) != 3 || !strings.HasPrefix(asked[1], "AddPortMapping") || !strings.HasPrefix(asked[2], "DeletePortMapping") {
		t.Fatalf("asked for %v", asked)
	}
	port := fmt.Sprintf(">%d<", made.port)
	if !strings.Contains(asked[1], port) || !strings.Contains(asked[2], port) || !strings.Contains(asked[1], "<NewLeaseDuration>7200<") {
		t.Errorf("wrong port or time: %v", asked)
	}
	_ = made.mux.Close()
}

func TestDoorBehindAnother(t *testing.T) {
	var asked []string
	server := pretendRouter("100.70.1.2", &asked)
	defer server.Close()
	at, _ := url.Parse(server.URL + "/root.xml")
	if _, err := openDoor(at); err == nil || !strings.Contains(err.Error(), "shares one address") {
		t.Errorf("got %v", err)
	}
	if len(asked) != 1 {
		t.Errorf("a port was opened for nothing: %v", asked)
	}
}
