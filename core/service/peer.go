package service

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
	"net"
	"net/http"
	"net/netip"
	"os"
	"runtime"
	"strings"
	"time"

	M "github.com/sagernet/sing/common/metadata"
	N "github.com/sagernet/sing/common/network"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/rdp"
)

// PeerPort is where a device answers its peers in the private network
// (GET /v1/peer): who to sign in as over Remote Desktop, and whether it
// accepts connections at all. It listens on the device's mesh address only.
const PeerPort = 47322

// rdpUserFile keeps the Windows account that set up Remote Desktop here:
// the service itself does not know who sits at the PC.
const rdpUserFile = "rdp-user"

// PeerInfo is what a device tells the others in its private network.
type PeerInfo struct {
	Name string  `json:"name"`
	OS   string  `json:"os"`
	RDP  PeerRDP `json:"rdp"`
}

// PeerRDP says how to reach the device over Remote Desktop.
type PeerRDP struct {
	// Supported is false on Windows Home and on phones.
	Supported bool `json:"supported"`
	// Ready: Remote Desktop is on, listening and open to the private network.
	Ready bool `json:"ready"`
	// User is the Windows account to sign in as ("PC\\name").
	User string `json:"user,omitempty"`
	// NoPassword: that account has no password, and Windows refuses remote
	// sign-in without one.
	NoPassword bool `json:"no_password,omitempty"`
}

// rememberRDPUser keeps the account that may sign in remotely, for peers.
func (s *Service) rememberRDPUser(user string) {
	if user == "" || !rdp.ValidUser(user) {
		return
	}
	if data, err := os.ReadFile(s.path(rdpUserFile)); err == nil && strings.TrimSpace(string(data)) == user {
		return
	}
	_ = writeFile(s.path(rdpUserFile), []byte(user))
}

// PeerInfo is this device's answer to its peers.
func (s *Service) PeerInfo(ctx context.Context) PeerInfo {
	info := PeerInfo{Name: s.deviceName(), OS: runtime.GOOS}
	if s.opts.Platform != configgen.Windows {
		info.OS = string(s.opts.Platform)
		return info
	}
	user := ""
	if data, err := os.ReadFile(s.path(rdpUserFile)); err == nil {
		user = strings.TrimSpace(string(data))
	}
	st, err := s.opts.RDP.Status(ctx, user)
	if err != nil {
		return info
	}
	info.RDP = PeerRDP{
		Supported: st.Supported,
		Ready:     st.Supported && st.RDPEnabled && st.ServiceRunning && st.Listening && (st.MeshRule || st.BuiltinOpen),
	}
	if user != "" && st.UserAllowed {
		info.RDP.User, info.RDP.NoPassword = user, st.UserNoPassword
	}
	return info
}

// meshAddr reports whether ip belongs to a private network (Headscale and
// Tailscale address ranges).
func meshAddr(ip string) bool {
	addr, err := netip.ParseAddr(ip)
	if err != nil {
		return false
	}
	for _, p := range configgen.MeshPrefixes {
		if netip.MustParsePrefix(p).Contains(addr.Unmap()) {
			return true
		}
	}
	return false
}

// peerHandler serves PeerInfo to devices of the private network only.
func (s *Service) peerHandler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("GET /v1/peer", func(w http.ResponseWriter, r *http.Request) {
		host, _, _ := net.SplitHostPort(r.RemoteAddr)
		if !meshAddr(host) {
			http.Error(w, "forbidden", http.StatusForbidden)
			return
		}
		ctx, cancel := context.WithTimeout(r.Context(), 20*time.Second)
		defer cancel()
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(s.PeerInfo(ctx))
	})
	return mux
}

// RunPeerInfo answers peers on this PC's mesh address until ctx ends. The
// address appears when the private network comes up and may change, so the
// listener follows it. Windows only: phones host nothing.
func (s *Service) RunPeerInfo(ctx context.Context) {
	if s.opts.Platform != configgen.Windows {
		return
	}
	if err := rdp.EnsurePeerRule(ctx, PeerPort); err != nil {
		log.Printf("peer info: firewall rule: %v", err)
	}
	srv := &http.Server{Handler: s.peerHandler(), ReadHeaderTimeout: 5 * time.Second}
	var ln net.Listener
	bound := ""
	var boundTo any
	tick := time.NewTicker(5 * time.Second)
	defer tick.Stop()
	for {
		ip := ""
		for _, d := range s.Mesh().Devices {
			if d.Self {
				for _, a := range d.IPs {
					if addr, err := netip.ParseAddr(a); err == nil && addr.Is4() {
						ip = a
					}
				}
			}
		}
		// A restarted private network gets the same address on a new
		// adapter: the old socket is dead although the address did not change.
		s.mu.Lock()
		engine := any(s.meshEng)
		s.mu.Unlock()
		if ip != bound || engine != boundTo {
			if ln != nil {
				_ = ln.Close()
				ln, bound = nil, ""
			}
			if ip != "" {
				if l, err := net.Listen("tcp", net.JoinHostPort(ip, fmt.Sprint(PeerPort))); err == nil {
					ln, bound, boundTo = l, ip, engine
					go func() { _ = srv.Serve(l) }()
				}
			}
		}
		select {
		case <-ctx.Done():
			if ln != nil {
				_ = ln.Close()
			}
			return
		case <-tick.C:
		}
	}
}

// FetchPeer asks the device at ip (an address of the private network) how
// to reach it. An error means it did not answer: an older version, a phone,
// or no path to it.
func (s *Service) FetchPeer(ctx context.Context, ip string) (PeerInfo, error) {
	if !meshAddr(ip) {
		return PeerInfo{}, errors.New("service: not an address of the private network")
	}
	return s.fetchPeer(ctx, net.JoinHostPort(ip, fmt.Sprint(PeerPort)))
}

func (s *Service) fetchPeer(ctx context.Context, hostPort string) (PeerInfo, error) {
	transport := &http.Transport{DisableKeepAlives: true}
	if configgen.MeshInVPN(s.opts.Platform) {
		// On a phone the private network lives inside the engine: dial
		// through it (the app's own sockets stay outside the VPN).
		s.mu.Lock()
		client := s.meshClient
		s.mu.Unlock()
		dialer, ok := any(client).(N.Dialer)
		if client == nil || !ok {
			return PeerInfo{}, errors.New("service: the private network is not running")
		}
		transport.DialContext = func(ctx context.Context, _, addr string) (net.Conn, error) {
			return dialer.DialContext(ctx, N.NetworkTCP, M.ParseSocksaddr(addr))
		}
	}
	ctx, cancel := context.WithTimeout(ctx, 3*time.Second)
	defer cancel()
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, "http://"+hostPort+"/v1/peer", nil)
	if err != nil {
		return PeerInfo{}, err
	}
	resp, err := (&http.Client{Transport: transport}).Do(req)
	if err != nil {
		return PeerInfo{}, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return PeerInfo{}, fmt.Errorf("service: peer answered %s", resp.Status)
	}
	var info PeerInfo
	if err := json.NewDecoder(io.LimitReader(resp.Body, 64<<10)).Decode(&info); err != nil {
		return PeerInfo{}, err
	}
	return info, nil
}

// AppsChanged rebuilds a running VPN interface (Android) after an app that
// is left out of the VPN was installed: the interface lists those apps when
// it is built. With nothing running there is nothing to do: the next start
// reads the installed apps anyway.
func (s *Service) AppsChanged() error {
	if !configgen.MeshInVPN(s.opts.Platform) {
		return nil
	}
	s.mu.Lock()
	vpn := s.engine != nil
	meshOnly := !vpn && s.meshEng != nil
	s.mu.Unlock()
	switch {
	case vpn:
		return s.Reconnect(context.Background())
	case meshOnly:
		// The supervisor brings the private network's tunnel back at once.
		s.opMu.Lock()
		s.stopMeshOp()
		s.opMu.Unlock()
		s.pokeSupervisor()
	}
	return nil
}
