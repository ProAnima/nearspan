package engine

import (
	"context"
	"crypto/rand"
	"net"
	"sync/atomic"
	"time"

	M "github.com/sagernet/sing/common/metadata"
	N "github.com/sagernet/sing/common/network"
	"github.com/sagernet/sing/protocol/socks"
)

// Whether a SOCKS5 proxy carries UDP cannot be read off its address: most
// sellers' servers refuse UDP ASSOCIATE, some accept it and carry nothing.
// So it is asked: an association, then one small DNS question through the
// relay to a public resolver. Any answer counts. A proxy found to carry none
// is treated as TCP-only (configgen), and an application's UDP is refused at
// once instead of going nowhere.

// udpProbeTargets are the resolvers asked, in turn; tests replace them.
var udpProbeTargets = []string{"1.1.1.1:53", "8.8.8.8:53"}

const (
	// udpProbeTimeout bounds a whole probe, the proxy's sign-in included.
	udpProbeTimeout = 4 * time.Second
	// udpAnswerWait is how long one question waits for its answer; it is
	// asked twice (UDP may lose a packet).
	udpAnswerWait = 700 * time.Millisecond
)

// Dialer is an outbound of the running engine as a dialer, or nil when the
// config has none with that tag. "direct" dials straight from this device,
// past the VPN adapter; "proxy" through the route in use.
func (e *Engine) Dialer(tag string) N.Dialer {
	ob, ok := e.box.Outbound().Outbound(tag)
	if !ok {
		return nil
	}
	return ob
}

// UDPAnswer is what one probe of a SOCKS5 proxy learnt about UDP.
type UDPAnswer int

const (
	// UDPUnreached: the proxy could not be reached (or the probe ran out of
	// time before it answered): nothing was learnt.
	UDPUnreached UDPAnswer = iota
	// UDPCarries: an answer came back through the proxy's relay.
	UDPCarries
	// UDPRefused: the proxy was reached and said no - to the association,
	// or to the sign-in.
	UDPRefused
	// UDPSilent: the proxy took the association and no answer came back.
	// The proxy may carry nothing, or the packets were lost on the way.
	UDPSilent
)

func (a UDPAnswer) String() string {
	switch a {
	case UDPCarries:
		return "carries"
	case UDPRefused:
		return "refused"
	case UDPSilent:
		return "silent"
	}
	return "unreached"
}

// ProbeSOCKSUDP reports whether a SOCKS5 proxy (a sing-box "socks" outbound,
// as stored) carries UDP, for a proxy that is being stored. dialer is how
// the proxy is reached (Engine.Dialer while the VPN runs, so the probe does
// not loop through the VPN adapter); nil dials from the system.
//
// known is false when the proxy could not even be reached: then nothing was
// learnt about its UDP. A proxy that took the association and gave no
// answer counts as known to carry none (see AskSOCKSUDP for the difference).
func ProbeSOCKSUDP(ctx context.Context, dialer N.Dialer, outbound map[string]any) (carries, known bool) {
	answer := AskSOCKSUDP(ctx, dialer, outbound)
	return answer == UDPCarries, answer != UDPUnreached
}

// AskSOCKSUDP asks a SOCKS5 proxy (a sing-box "socks" outbound, as stored)
// about UDP once and says what came of it, a refusal told apart from
// silence. dialer is as for ProbeSOCKSUDP.
func AskSOCKSUDP(ctx context.Context, dialer N.Dialer, outbound map[string]any) UDPAnswer {
	server, _ := outbound["server"].(string)
	port := 0
	switch p := outbound["server_port"].(type) {
	case int:
		port = p
	case float64:
		port = int(p)
	}
	if server == "" || port < 1 || port > 65535 {
		return UDPUnreached
	}
	username, _ := outbound["username"].(string)
	password, _ := outbound["password"].(string)
	if dialer == nil {
		dialer = N.SystemDialer
	}
	reached := &reachDialer{Dialer: dialer}
	client := socks.NewClient(reached, M.ParseSocksaddrHostPort(server, uint16(port)), socks.Version5, username, password)
	ctx, cancel := context.WithTimeout(ctx, udpProbeTimeout)
	defer cancel()
	answer := udpExchange(ctx, client.ListenPacket)
	if answer != UDPCarries && !reached.tcp.Load() {
		return UDPUnreached
	}
	return answer
}

// reachDialer notes whether the TCP connection to the proxy opened.
type reachDialer struct {
	N.Dialer
	tcp atomic.Bool
}

func (d *reachDialer) DialContext(ctx context.Context, network string, destination M.Socksaddr) (net.Conn, error) {
	conn, err := d.Dialer.DialContext(ctx, network, destination)
	if err == nil && N.NetworkName(network) == N.NetworkTCP {
		d.tcp.Store(true)
	}
	return conn, err
}

// udpExchange opens a packet connection with listen and asks each probe
// target one DNS question through it: UDPCarries when an answer came back,
// UDPRefused when the connection could not be opened (the caller tells a
// proxy that refused from one that was never reached), UDPSilent when it
// opened and nothing came back, UDPUnreached when time ran out before it
// opened.
func udpExchange(ctx context.Context, listen func(context.Context, M.Socksaddr) (net.PacketConn, error)) UDPAnswer {
	for _, target := range udpProbeTargets {
		dest := M.ParseSocksaddr(target)
		conn, err := listen(ctx, dest)
		if err != nil {
			if ctx.Err() != nil {
				// Out of time before the proxy said anything: no refusal.
				return UDPUnreached
			}
			// The association itself was refused: another target changes nothing.
			return UDPRefused
		}
		ok := askDNS(ctx, conn, dest)
		_ = conn.Close()
		if ok {
			return UDPCarries
		}
		if ctx.Err() != nil {
			break
		}
	}
	return UDPSilent
}

// askDNS sends "A example.com" to dest and waits for a DNS answer to it
// (whatever it says).
func askDNS(ctx context.Context, conn net.PacketConn, dest M.Socksaddr) bool {
	query := []byte{
		0, 0, // id, set below
		0x01, 0x00, // a standard query, recursion desired
		0, 1, 0, 0, 0, 0, 0, 0, // one question
		7, 'e', 'x', 'a', 'm', 'p', 'l', 'e', 3, 'c', 'o', 'm', 0,
		0, 1, 0, 1, // A, IN
	}
	if _, err := rand.Read(query[:2]); err != nil {
		return false
	}
	answer := make([]byte, 1500)
	for attempt := 0; attempt < 2; attempt++ {
		if _, err := conn.WriteTo(query, dest.UDPAddr()); err != nil {
			return false
		}
		until := time.Now().Add(udpAnswerWait)
		if deadline, ok := ctx.Deadline(); ok && deadline.Before(until) {
			until = deadline
		}
		_ = conn.SetReadDeadline(until)
		for {
			n, _, err := conn.ReadFrom(answer)
			if err != nil {
				break
			}
			if n >= 12 && answer[0] == query[0] && answer[1] == query[1] && answer[2]&0x80 != 0 {
				return true
			}
		}
		if ctx.Err() != nil {
			return false
		}
	}
	return false
}
