package service

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/rdp"
)

// peerRDP is a PC with Remote Desktop set up for whoever asks.
type peerRDP struct{ st rdp.Status }

func (p *peerRDP) Status(_ context.Context, user string) (rdp.Status, error) {
	st := p.st
	st.User = user
	if user == "" {
		st.UserAllowed, st.UserNoPassword = false, false
	}
	return st, nil
}
func (p *peerRDP) Allow(context.Context, string) error { return nil }
func (p *peerRDP) Disallow(context.Context) error      { return nil }
func (p *peerRDP) CloseBuiltin(context.Context) error  { return nil }

// A PC tells the devices of its private network who to sign in as over
// Remote Desktop (the account that set it up in the app) and whether it
// accepts connections; nobody else is answered.
func TestPeerInfoTellsHowToSignIn(t *testing.T) {
	t.Parallel()
	host := &peerRDP{st: rdp.Status{
		Supported: true, RDPEnabled: true, ServiceRunning: true, Listening: true, MeshRule: true, UserAllowed: true,
	}}
	svc, err := New(Options{StateDir: t.TempDir(), Platform: configgen.Windows, RDP: host, BuildMesh: stubMeshBuild, DeviceName: "office-pc"})
	if err != nil {
		t.Fatal(err)
	}
	ctx := context.Background()

	if info := svc.PeerInfo(ctx); !info.RDP.Ready || info.RDP.User != "" || info.Name != "office-pc" {
		t.Fatalf("ready, but nobody set it up in the app yet: %+v", info)
	}
	// The app shows the RDP state for the signed-in account: remembered.
	if _, err := svc.RDPStatus(ctx, `OFFICE-PC\ivan`); err != nil {
		t.Fatal(err)
	}
	if info := svc.PeerInfo(ctx); info.RDP.User != `OFFICE-PC\ivan` || info.RDP.NoPassword {
		t.Fatalf("the account to sign in as: %+v", info)
	}
	host.st.UserNoPassword = true
	if info := svc.PeerInfo(ctx); !info.RDP.NoPassword {
		t.Fatalf("an account without a password is flagged: %+v", info)
	}
	host.st.Listening = false
	if info := svc.PeerInfo(ctx); info.RDP.Ready {
		t.Fatalf("nothing listens: not ready: %+v", info)
	}

	// Only addresses of the private network are answered.
	h := svc.peerHandler()
	for addr, want := range map[string]int{"100.64.0.9:50000": 200, "[fd7a:115c:a1e0::9]:50000": 200, "192.168.1.5:50000": 403, "127.0.0.1:50000": 403} {
		req := httptest.NewRequest("GET", "/v1/peer", nil)
		req.RemoteAddr = addr
		rec := httptest.NewRecorder()
		h.ServeHTTP(rec, req)
		if rec.Code != want {
			t.Fatalf("%s: got %d, want %d", addr, rec.Code, want)
		}
		if want == 200 && !strings.Contains(rec.Body.String(), `OFFICE-PC\\ivan`) {
			t.Fatalf("%s: %s", addr, rec.Body.String())
		}
	}
}

// The asking side: a peer's answer is read; an address outside the private
// network is never asked; a peer that does not answer is an error.
func TestFetchPeer(t *testing.T) {
	t.Parallel()
	svc, err := New(Options{StateDir: t.TempDir(), Platform: configgen.Windows, RDP: &peerRDP{}, BuildMesh: stubMeshBuild})
	if err != nil {
		t.Fatal(err)
	}
	peer := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_ = json.NewEncoder(w).Encode(PeerInfo{Name: "home-pc", OS: "windows", RDP: PeerRDP{Supported: true, Ready: true, User: `HOME-PC\olga`}})
	}))
	defer peer.Close()
	ctx := context.Background()
	info, err := svc.fetchPeer(ctx, strings.TrimPrefix(peer.URL, "http://"))
	if err != nil || info.RDP.User != `HOME-PC\olga` || !info.RDP.Ready {
		t.Fatalf("the peer's answer: %+v %v", info, err)
	}
	if _, err := svc.FetchPeer(ctx, "8.8.8.8"); err == nil {
		t.Fatal("only addresses of the private network are asked")
	}
	peer.Close()
	if _, err := svc.fetchPeer(ctx, strings.TrimPrefix(peer.URL, "http://")); err == nil {
		t.Fatal("a peer that does not answer is an error")
	}
}
