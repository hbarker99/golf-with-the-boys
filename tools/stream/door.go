package main

import (
	"context"
	"fmt"
	"log"
	"net"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"time"

	"github.com/huin/goupnp/dcps/internetgateway2"
	"github.com/pion/ice/v4"
	"golang.org/x/sync/errgroup"
)

// Phone networks give a phone a different way out for everyone it talks to, so the laptop
// can't guess where it will come from. If the router lets one port through, that no longer
// matters: the phone calls and the laptop answers. Consoles ask routers for the same thing.

const (
	// Short, and asked for again all the time. If this program crashes or the laptop goes to
	// sleep, nobody asks and the router closes the door by itself.
	lease   = 3 * time.Minute
	renew   = time.Minute
	doorway = "Golf with the boys"
)

type router interface {
	AddPortMapping(host string, outside uint16, protocol string, inside uint16, client string, on bool, name string, seconds uint32) error
	DeletePortMapping(host string, outside uint16, protocol string) error
	GetSpecificPortMappingEntry(host string, outside uint16, protocol string) (inside uint16, client string, on bool, name string, seconds uint32, err error)
	GetExternalIPAddress() (string, error)
	LocalAddr() net.IP
}

func ask(r router, port uint16) error {
	// Never without an end: a router that only does "for good" says no here.
	return r.AddPortMapping("", port, "UDP", port, r.LocalAddr().String(), true, doorway, uint32(lease.Seconds()))
}

// The port is written down while it is open, so that the next start can close what a crash left.
func note() string {
	folder, err := os.UserCacheDir()
	if err != nil {
		return ""
	}
	return filepath.Join(folder, "golf-with-the-boys-port.txt")
}

func tidy(r router, note string) {
	body, err := os.ReadFile(note)
	if err != nil {
		return
	}
	port, err := strconv.ParseUint(strings.TrimSpace(string(body)), 10, 16)
	if err != nil {
		return
	}
	_, client, _, name, _, err := r.GetSpecificPortMappingEntry("", uint16(port), "UDP")
	if err != nil || name != doorway || client != r.LocalAddr().String() {
		return // long gone, or somebody else's
	}
	if err = r.DeletePortMapping("", uint16(port), "UDP"); err != nil {
		log.Printf("router: a port left open last time won't close: %v", err)
		return
	}
	log.Print("router: closed a port left open last time")
}

type door struct {
	router  router
	mux     *ice.MultiUDPMuxDefault
	port    uint16
	address string
	done    chan struct{}
	note    string
}

func findRouters(at *url.URL) []router {
	limit, cancel := context.WithTimeout(context.Background(), 6*time.Second)
	defer cancel()
	var found [3][]router
	var all errgroup.Group
	all.Go(func() error {
		ones, _, err := internetgateway2.NewWANIPConnection1ClientsCtx(limit)
		if at != nil {
			ones, err = internetgateway2.NewWANIPConnection1ClientsByURLCtx(limit, at)
		}
		for _, each := range ones {
			found[0] = append(found[0], each)
		}
		return err
	})
	if at == nil {
		all.Go(func() error {
			ones, _, err := internetgateway2.NewWANIPConnection2ClientsCtx(limit)
			for _, each := range ones {
				found[1] = append(found[1], each)
			}
			return err
		})
		all.Go(func() error {
			ones, _, err := internetgateway2.NewWANPPPConnection1ClientsCtx(limit)
			for _, each := range ones {
				found[2] = append(found[2], each)
			}
			return err
		})
	}
	if err := all.Wait(); err != nil {
		log.Printf("router: %v", err)
	}
	return append(append(found[1], found[0]...), found[2]...)
}

// Addresses that only work inside somebody's network. When the router itself has one, the
// provider has another router in front of it and an open port doesn't help.
func inside(ip net.IP) bool {
	_, shared, _ := net.ParseCIDR("100.64.0.0/10")
	return ip == nil || ip.IsPrivate() || ip.IsLoopback() || ip.IsUnspecified() || shared.Contains(ip)
}

func openDoor(at *url.URL, note string) (*door, error) {
	routers := findRouters(at)
	if len(routers) == 0 {
		return nil, fmt.Errorf("the router doesn't take requests (UPnP is off)")
	}
	probe, err := net.ListenUDP("udp4", nil)
	if err != nil {
		return nil, err
	}
	port := uint16(probe.LocalAddr().(*net.UDPAddr).Port)
	_ = probe.Close()
	for _, each := range routers {
		tidy(each, note)
	}
	for _, each := range routers {
		var address string
		if address, err = each.GetExternalIPAddress(); err != nil {
			continue
		}
		if inside(net.ParseIP(address)) {
			err = fmt.Errorf("the provider shares one address between homes, so an open port doesn't help")
			continue
		}
		_ = os.WriteFile(note, []byte(strconv.Itoa(int(port))), 0o600)
		if err = ask(each, port); err != nil {
			continue
		}
		made := &door{router: each, port: port, address: address, done: make(chan struct{}), note: note}
		if _, _, _, _, seconds, wrong := each.GetSpecificPortMappingEntry("", port, "UDP"); wrong == nil && (seconds == 0 || seconds > uint32(lease.Seconds())) {
			// It said yes, and then left the time out.
			made.shut()
			err = fmt.Errorf("the router only opens ports for good, so it stays closed")
			continue
		}
		if made.mux, err = ice.NewMultiUDPMuxFromPort(int(port), ice.UDPMuxFromPortWithNetworks(ice.NetworkTypeUDP4)); err != nil {
			made.shut()
			return nil, err
		}
		go made.hold(renew)
		return made, nil
	}
	return nil, err
}

func (d *door) hold(every time.Duration) {
	again := time.NewTicker(every)
	defer again.Stop()
	for {
		select {
		case <-again.C:
			if err := ask(d.router, d.port); err != nil {
				log.Printf("router: %v", err)
			}
		case <-d.done:
			return
		}
	}
}

func (d *door) shut() {
	close(d.done)
	if err := d.router.DeletePortMapping("", d.port, "UDP"); err != nil {
		log.Printf("router: %v", err)
	} else {
		log.Print("router: closed again")
		_ = os.Remove(d.note)
	}
}

// What a browser is told, in the way it expects to hear it.
func (d *door) way() string {
	return fmt.Sprintf("candidate:4242 1 udp 1694498815 %s %d typ srflx raddr 0.0.0.0 rport 0", d.address, d.port)
}
