package engine

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"strings"
	"sync/atomic"

	box "github.com/sagernet/sing-box"
	"github.com/sagernet/sing-box/option"
	sjson "github.com/sagernet/sing/common/json"
)

// CheckOutbound has sing-box build an outbound (given without a tag) the
// way it does when the VPN starts, and reports what it says. Reading the
// JSON is not enough: most of what sing-box checks - a UUID, a REALITY key,
// a certificate, a Shadowsocks key - it checks while it builds the outbound,
// and one it cannot build stops the whole instance. So a route is built once
// here, alone, when it is added and before a start, and never reaches a
// config if that fails. Nothing is started: no socket is opened and no
// packet is sent.
func CheckOutbound(outbound map[string]any) (err error) {
	// A constructor that panics on a value is a refusal too.
	defer func() {
		if r := recover(); r != nil {
			err = fmt.Errorf("sing-box does not accept the route: %v", r)
		}
	}()
	const resolver = "check-dns"
	ob := make(map[string]any, len(outbound)+2)
	for k, v := range outbound {
		ob[k] = v
	}
	ob["tag"], ob["domain_resolver"] = "check", resolver
	if ob["type"] == "anytls" {
		// AnyTLS starts a goroutine when it is built that sleeps for this
		// interval before it looks whether it was closed: built with the
		// route's own (it may be hours), every check would leave one behind.
		// The route's value is bounded where routes are read (links).
		ob["idle_session_check_interval"] = "6s"
	}
	data, err := json.Marshal(map[string]any{
		"log":       map[string]any{"disabled": true},
		"dns":       map[string]any{"servers": []any{map[string]any{"type": "local", "tag": resolver}}},
		"outbounds": []any{ob},
	})
	if err != nil {
		return err
	}
	// Our own registries, and none of the platform's services: the running
	// VPN keeps those to itself.
	ctx, cancel := context.WithCancel(Context(context.Background()))
	defer cancel()
	opts, err := sjson.UnmarshalExtendedContext[option.Options](ctx, data)
	if err != nil {
		return fmt.Errorf("sing-box does not accept the route: %w", err)
	}
	instance, err := box.New(box.Options{Context: ctx, Options: opts})
	if err != nil {
		// Only the outbound's own failure is the route's fault. Anything
		// else is this bare instance not coming up on this system (it has
		// no platform services), and says nothing about the route: then
		// routes are checked by their JSON alone, and the status says so
		// (CheckLimited) - a route sing-box cannot build is no longer kept
		// out of a start.
		if !strings.Contains(err.Error(), "initialize outbound[") {
			text := err.Error()
			if limited.Swap(&text) == nil {
				log.Printf("engine: routes are checked by their JSON only: %v", err)
			}
			return nil
		}
		return fmt.Errorf("sing-box does not accept the route: %w", err)
	}
	_ = instance.Close()
	return nil
}

var limited atomic.Pointer[string]

// CheckLimited is why CheckOutbound cannot build routes on this system and
// only reads their JSON ("" when it builds them, which is the normal case).
func CheckLimited() string {
	if text := limited.Load(); text != nil {
		return *text
	}
	return ""
}
