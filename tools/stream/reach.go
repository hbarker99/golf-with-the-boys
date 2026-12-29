package main

import (
	"context"
	"errors"
	"net"
	"net/http"
	"net/url"
	"time"
)

// A new address takes a few seconds before the whole world knows it. A phone that asks too
// early is told that it doesn't exist, and goes on believing that for a while. So nobody
// gets to see the link before it works. We ask Cloudflare's own name servers, because asking
// the usual way too early would make this house's network believe the same.
//
// Mostly it takes seconds, but on some days it takes Cloudflare ten or twenty minutes.
const (
	patience = 30 * time.Minute
	opening  = 40 * time.Second // for the page, once the name is known
)

func waitUntilThere(ctx context.Context, address string, servers []string) error {
	at, err := url.Parse(address)
	if err != nil {
		return err
	}
	limit, cancel := context.WithTimeout(ctx, patience)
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
	soon, over := context.WithTimeout(limit, opening)
	defer over()
	return answers(soon, address, servers[0])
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
		} else {
			failed = 0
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
