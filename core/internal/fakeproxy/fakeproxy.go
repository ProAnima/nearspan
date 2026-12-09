// Package fakeproxy is the loopback stand-in for a bought proxy that the
// tests of the core run against: a SOCKS5 server (with or without a working
// UDP relay) and an HTTP CONNECT proxy, both able to demand a login and a
// password. Nothing but tests imports it; no test ever talks to a real proxy.
package fakeproxy

import (
	"bufio"
	"encoding/base64"
	"encoding/binary"
	"errors"
	"io"
	"net"
	"net/http"
	"strconv"
	"sync"
	"sync/atomic"
	"time"
)

// UDPMode is what a SOCKS5 server does with UDP ASSOCIATE.
type UDPMode int

const (
	// UDPRelay carries datagrams both ways.
	UDPRelay UDPMode = iota
	// UDPRefuse answers "command not supported", as most sellers' servers do.
	UDPRefuse
	// UDPDrop accepts the association and then carries nothing.
	UDPDrop
)

// Options configure a proxy.
type Options struct {
	// Username and Password, when Username is set, are required of a client.
	Username, Password string
	// UDP is the SOCKS5 server's way with UDP ASSOCIATE.
	UDP UDPMode
	// Redirect says where a destination really is (tests have no internet:
	// "example.org:80" is a loopback server). nil: where it says.
	Redirect func(target string) string
}

// Proxy is a running fake.
type Proxy struct {
	ln   net.Listener
	opts Options
	up   atomic.Bool

	mu        sync.Mutex
	sessions  int
	asked     []string
	datagrams int
	closers   []io.Closer
}

func start(opts Options, serve func(*Proxy, net.Conn)) (*Proxy, error) {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return nil, err
	}
	p := &Proxy{ln: ln, opts: opts}
	p.up.Store(true)
	go func() {
		for {
			conn, err := ln.Accept()
			if err != nil {
				return
			}
			p.mu.Lock()
			p.sessions++
			p.mu.Unlock()
			go func() {
				defer conn.Close()
				if !p.up.Load() {
					return // a blocked proxy: the connection opens and dies
				}
				serve(p, conn)
			}()
		}
	}()
	return p, nil
}

// NewSOCKS5 starts a SOCKS5 server on a loopback port.
func NewSOCKS5(opts Options) (*Proxy, error) { return start(opts, (*Proxy).serveSOCKS) }

// NewHTTP starts an HTTP CONNECT proxy on a loopback port.
func NewHTTP(opts Options) (*Proxy, error) { return start(opts, (*Proxy).serveHTTP) }

// Close stops the proxy.
func (p *Proxy) Close() {
	_ = p.ln.Close()
	p.mu.Lock()
	defer p.mu.Unlock()
	for _, c := range p.closers {
		_ = c.Close()
	}
}

// Port is the loopback port the proxy listens on.
func (p *Proxy) Port() int { return p.ln.Addr().(*net.TCPAddr).Port }

// SetUp cuts the proxy (false) or brings it back, like a route that got
// blocked: while down it serves nobody.
func (p *Proxy) SetUp(up bool) { p.up.Store(up) }

// Sessions is how many TCP connections the proxy has accepted.
func (p *Proxy) Sessions() int {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.sessions
}

// Asked lists the destinations clients asked to be connected to.
func (p *Proxy) Asked() []string {
	p.mu.Lock()
	defer p.mu.Unlock()
	return append([]string(nil), p.asked...)
}

// Datagrams is how many UDP datagrams the relay has carried to a destination.
func (p *Proxy) Datagrams() int {
	p.mu.Lock()
	defer p.mu.Unlock()
	return p.datagrams
}

func (p *Proxy) note(target string) {
	p.mu.Lock()
	p.asked = append(p.asked, target)
	p.mu.Unlock()
}

func (p *Proxy) real(target string) string {
	if p.opts.Redirect != nil {
		return p.opts.Redirect(target)
	}
	return target
}

func pipe(a, b net.Conn) {
	go func() {
		_, _ = io.Copy(b, a)
		_ = b.Close()
	}()
	_, _ = io.Copy(a, b)
}

func (p *Proxy) serveHTTP(conn net.Conn) {
	req, err := http.ReadRequest(bufio.NewReader(conn))
	if err != nil {
		return
	}
	if req.Method != http.MethodConnect {
		_, _ = io.WriteString(conn, "HTTP/1.1 405 Method Not Allowed\r\n\r\n")
		return
	}
	if p.opts.Username != "" {
		want := "Basic " + base64.StdEncoding.EncodeToString([]byte(p.opts.Username+":"+p.opts.Password))
		if req.Header.Get("Proxy-Authorization") != want {
			_, _ = io.WriteString(conn, "HTTP/1.1 407 Proxy Authentication Required\r\n\r\n")
			return
		}
	}
	p.note(req.Host)
	up, err := net.DialTimeout("tcp", p.real(req.Host), 3*time.Second)
	if err != nil {
		_, _ = io.WriteString(conn, "HTTP/1.1 502 Bad Gateway\r\n\r\n")
		return
	}
	defer up.Close()
	_, _ = io.WriteString(conn, "HTTP/1.1 200 Connection established\r\n\r\n")
	pipe(conn, up)
}

// readAddr reads a SOCKS5 address (ATYP, address, port) and returns it as
// host:port together with its bytes as they were sent.
func readAddr(r io.Reader) (string, []byte, error) {
	head := make([]byte, 1)
	if _, err := io.ReadFull(r, head); err != nil {
		return "", nil, err
	}
	var size int
	raw := []byte{head[0]}
	switch head[0] {
	case 1:
		size = 4
	case 4:
		size = 16
	case 3:
		n := make([]byte, 1)
		if _, err := io.ReadFull(r, n); err != nil {
			return "", nil, err
		}
		raw = append(raw, n[0])
		size = int(n[0])
	default:
		return "", nil, errors.New("fakeproxy: unknown address type")
	}
	body := make([]byte, size+2)
	if _, err := io.ReadFull(r, body); err != nil {
		return "", nil, err
	}
	raw = append(raw, body...)
	host := string(body[:size])
	if head[0] != 3 {
		host = net.IP(body[:size]).String()
	}
	return net.JoinHostPort(host, strconv.Itoa(int(binary.BigEndian.Uint16(body[size:])))), raw, nil
}

func (p *Proxy) serveSOCKS(conn net.Conn) {
	r := bufio.NewReader(conn)
	head := make([]byte, 2)
	if _, err := io.ReadFull(r, head); err != nil || head[0] != 5 {
		return
	}
	methods := make([]byte, head[1])
	if _, err := io.ReadFull(r, methods); err != nil {
		return
	}
	if p.opts.Username == "" {
		_, _ = conn.Write([]byte{5, 0})
	} else {
		// RFC 1929: the login and the password, each behind its length.
		_, _ = conn.Write([]byte{5, 2})
		field := func() (string, error) {
			n, err := r.ReadByte()
			if err != nil {
				return "", err
			}
			b := make([]byte, n)
			_, err = io.ReadFull(r, b)
			return string(b), err
		}
		if v, err := r.ReadByte(); err != nil || v != 1 {
			return
		}
		user, err := field()
		if err != nil {
			return
		}
		pass, err := field()
		if err != nil {
			return
		}
		if user != p.opts.Username || pass != p.opts.Password {
			_, _ = conn.Write([]byte{1, 1})
			return
		}
		_, _ = conn.Write([]byte{1, 0})
	}
	req := make([]byte, 3)
	if _, err := io.ReadFull(r, req); err != nil || req[0] != 5 {
		return
	}
	target, _, err := readAddr(r)
	if err != nil {
		return
	}
	reply := func(code byte, ip net.IP, port int) {
		out := []byte{5, code, 0, 1, 0, 0, 0, 0, 0, 0}
		copy(out[4:8], ip.To4())
		binary.BigEndian.PutUint16(out[8:], uint16(port))
		_, _ = conn.Write(out)
	}
	switch req[1] {
	case 1: // CONNECT
		p.note(target)
		up, err := net.DialTimeout("tcp", p.real(target), 3*time.Second)
		if err != nil {
			reply(5, net.IPv4zero, 0)
			return
		}
		defer up.Close()
		reply(0, net.IPv4zero, 0)
		go func() {
			_, _ = io.Copy(up, r)
			_ = up.Close()
		}()
		_, _ = io.Copy(conn, up)
	case 3: // UDP ASSOCIATE
		if p.opts.UDP == UDPRefuse {
			reply(7, net.IPv4zero, 0)
			return
		}
		relay, err := net.ListenUDP("udp", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1)})
		if err != nil {
			reply(1, net.IPv4zero, 0)
			return
		}
		p.mu.Lock()
		p.closers = append(p.closers, relay)
		p.mu.Unlock()
		defer relay.Close()
		reply(0, net.IPv4(127, 0, 0, 1), relay.LocalAddr().(*net.UDPAddr).Port)
		go p.relayUDP(relay)
		// The association lives as long as its TCP connection.
		_, _ = io.Copy(io.Discard, r)
	default:
		reply(7, net.IPv4zero, 0)
	}
}

// relayUDP carries the datagrams of one association: each to where its
// header says, each answer back to the client behind the same header.
func (p *Proxy) relayUDP(relay *net.UDPConn) {
	buf := make([]byte, 64<<10)
	for {
		n, client, err := relay.ReadFromUDP(buf)
		if err != nil {
			return
		}
		if p.opts.UDP == UDPDrop || n < 4 || buf[2] != 0 {
			continue
		}
		packet := append([]byte(nil), buf[:n]...)
		rest := &sliceReader{b: packet[3:]}
		target, raw, err := readAddr(rest)
		if err != nil {
			continue
		}
		payload := rest.b
		p.mu.Lock()
		p.datagrams++
		p.mu.Unlock()
		go func() {
			up, err := net.Dial("udp", p.real(target))
			if err != nil {
				return
			}
			defer up.Close()
			if _, err := up.Write(payload); err != nil {
				return
			}
			_ = up.SetReadDeadline(time.Now().Add(3 * time.Second))
			answer := make([]byte, 64<<10)
			m, err := up.Read(answer)
			if err != nil {
				return
			}
			out := append([]byte{0, 0, 0}, raw...)
			_, _ = relay.WriteToUDP(append(out, answer[:m]...), client)
		}()
	}
}

type sliceReader struct{ b []byte }

func (s *sliceReader) Read(p []byte) (int, error) {
	if len(s.b) == 0 {
		return 0, io.EOF
	}
	n := copy(p, s.b)
	s.b = s.b[n:]
	return n, nil
}

// NewUDPResponder starts a loopback UDP server that answers every datagram
// the way a DNS server would: the same bytes with the "response" bit set.
// It returns its address and a function that stops it.
func NewUDPResponder() (string, func(), error) {
	conn, err := net.ListenUDP("udp", &net.UDPAddr{IP: net.IPv4(127, 0, 0, 1)})
	if err != nil {
		return "", nil, err
	}
	go func() {
		buf := make([]byte, 64<<10)
		for {
			n, from, err := conn.ReadFromUDP(buf)
			if err != nil {
				return
			}
			answer := append([]byte(nil), buf[:n]...)
			if len(answer) > 2 {
				answer[2] |= 0x80
			}
			_, _ = conn.WriteToUDP(answer, from)
		}
	}()
	return conn.LocalAddr().String(), func() { _ = conn.Close() }, nil
}
