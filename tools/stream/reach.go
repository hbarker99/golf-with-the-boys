package main

import (
	"context"
	"errors"
	"log"
	"net"
	"net/http"
	"net/url"
	"time"
)

// A new address takes a few seconds before the whole world knows it. A phone that asks too
// early is told that it doesn't exist, and goes on believing that for a while. So nobody
// gets to see the link before it works. We ask Cloudflare's own name servers, because asking
// the usual way too early would make this house's network believe the same.
const patience = 40 * time.Second

func waitUntilThere(address string, servers []string) error {
	at, err := url.Parse(address)
	if err != nil {
		return err
	}
	limit, cancel := context.WithTimeout(context.Background(), patience)
	defer cancel()
	if servers == nil {
		names, err := net.DefaultResolver.LookupNS(limit, "trycloudflare.com")
		if err != nil {
			return err
		}
		for _, each := range names {
			servers = append(servers, net.JoinHostPort(each.Host, "53"))
		}
	}
	for _, server := range servers {
		if err = known(limit, at.Hostname(), server); err != nil {
			return err
		}
	}
	return answers(limit, address, servers[0])
}

func asking(server string) *net.Resolver {
	return &net.Resolver{PreferGo: true, Dial: func(ctx context.Context, network, _ string) (net.Conn, error) {
		return (&net.Dialer{Timeout: 3 * time.Second}).DialContext(ctx, network, server)
	}}
}

func known(limit context.Context, name, server string) error {
	failed := 0
	for {
		found, err := asking(server).LookupIP(limit, "ip4", name+".")
		if err == nil && len(found) > 0 {
			return nil
		}
		// "No such name" is worth waiting for. No answer at all means we can't ask from here.
		var said *net.DNSError
		if !errors.As(err, &said) || !said.IsNotFound {
			if failed++; failed > 2 {
				return err
			}
		}
		if err := pause(limit, time.Second); err != nil {
			return err
		}
	}
}

func answers(limit context.Context, address, server string) error {
	dial := &net.Dialer{Timeout: 5 * time.Second, Resolver: asking(server)}
	client := &http.Client{Timeout: 8 * time.Second, Transport: &http.Transport{DialContext: dial.DialContext, DisableKeepAlives: true}}
	for {
		ask, err := http.NewRequestWithContext(limit, "GET", address, nil)
		if err != nil {
			return err
		}
		if reply, err := client.Do(ask); err == nil {
			_ = reply.Body.Close()
			if reply.StatusCode == http.StatusOK {
				return nil
			}
		}
		if err := pause(limit, time.Second); err != nil {
			return err
		}
	}
}

func pause(limit context.Context, long time.Duration) error {
	select {
	case <-limit.Done():
		return limit.Err()
	case <-time.After(long):
		return nil
	}
}

func showWhenThere(address string, found func(address string, sure bool)) {
	began := time.Now()
	err := waitUntilThere(address, nil)
	if err != nil {
		log.Printf("couldn't check the link from outside: %v", err)
		// Then a wait is the best we can do.
		time.Sleep(max(0, 15*time.Second-time.Since(began)))
	} else {
		log.Printf("the link works from outside, after %.0f s", time.Since(began).Seconds())
	}
	found(address, err == nil)
}
