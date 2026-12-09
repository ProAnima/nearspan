package routereport

import (
	"context"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"path/filepath"
	"sync"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/panel"
)

// fakePanel answers POST /client/v1/route-reports with a set status and
// keeps what it was sent.
type fakePanel struct {
	mu       sync.Mutex
	status   int
	requests []*http.Request
	bodies   [][]byte
}

func (p *fakePanel) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	p.mu.Lock()
	defer p.mu.Unlock()
	body, _ := io.ReadAll(r.Body)
	p.requests = append(p.requests, r)
	p.bodies = append(p.bodies, body)
	if r.URL.Path != "/client/v1/route-reports" {
		w.WriteHeader(http.StatusTeapot)
		return
	}
	if p.status != http.StatusOK {
		w.WriteHeader(p.status)
		_, _ = w.Write([]byte(`{"detail":"no"}`))
		return
	}
	var rep Report
	_ = json.Unmarshal(body, &rep)
	_ = json.NewEncoder(w).Encode(map[string]int{"accepted": len(rep.Windows), "duplicates": 0, "ignored_routes": 0})
}

func (p *fakePanel) last(t *testing.T) (*http.Request, Report, int) {
	t.Helper()
	p.mu.Lock()
	defer p.mu.Unlock()
	if len(p.bodies) == 0 {
		t.Fatal("nothing was sent")
	}
	var rep Report
	body := p.bodies[len(p.bodies)-1]
	if err := json.Unmarshal(body, &rep); err != nil {
		t.Fatal(err)
	}
	return p.requests[len(p.requests)-1], rep, len(body)
}

func newSender(t *testing.T, windows int) (*Sender, *fakePanel) {
	t.Helper()
	fp := &fakePanel{status: http.StatusOK}
	srv := httptest.NewServer(fp)
	t.Cleanup(srv.Close)
	client, err := panel.New(srv.URL, panel.Endpoints{})
	if err != nil {
		t.Fatal(err)
	}
	// Late enough for every window a test adds to have ended (a window that
	// ends in the future is held back, not sent).
	c := &clock{now: t0.Add(time.Duration(max(windows+1, 60)) * 15 * time.Minute)}
	q := OpenQueue(filepath.Join(t.TempDir(), FileName), "dev_1", c.Now)
	for i := 0; i < windows; i++ {
		if err := q.Add(win(t0, i)); err != nil {
			t.Fatal(err)
		}
	}
	return &Sender{
		Queue:  q,
		Client: Client{Version: "0.1.15", Platform: "windows"},
		Post: func(ctx context.Context, body []byte) error {
			return client.SendRouteReports(ctx, "device-token", body)
		},
	}, fp
}

func TestSendPostsBatchesOfFifty(t *testing.T) {
	s, fp := newSender(t, 120)
	for i, want := range []int{50, 50, 20} {
		outcome, err := s.SendOnce(context.Background())
		if outcome != Sent || err != nil {
			t.Fatalf("send %d: %s %v", i, outcome, err)
		}
		req, rep, _ := fp.last(t)
		if req.Method != http.MethodPost || req.Header.Get("Authorization") != "Bearer device-token" ||
			req.Header.Get("Content-Type") != "application/json" {
			t.Fatalf("request: %s %v", req.Method, req.Header)
		}
		if rep.Schema != Schema || rep.Client.Version != "0.1.15" || rep.Client.Platform != "windows" || len(rep.Windows) != want {
			t.Fatalf("send %d: %s %+v, %d windows", i, rep.Schema, rep.Client, len(rep.Windows))
		}
	}
	if outcome, _ := s.SendOnce(context.Background()); outcome != Idle || s.Queue.Len() != 0 {
		t.Fatalf("after everything was sent: %s, %d left", outcome, s.Queue.Len())
	}
}

func TestSendKeepsTheBodyUnder64KiB(t *testing.T) {
	s, fp := newSender(t, 0)
	var big []Window
	for i := 0; i < BatchWindows; i++ {
		w := win(t0, i)
		w.Routes = nil
		for j := 0; j < MaxRoutes; j++ {
			w.Routes = append(w.Routes, RouteWindow{ID: "route-" + itoa(j), Probes: 10000, OK: 5000, Fail: 5000,
				Latency: &Latency{P50: 119999, Max: 120000}, ActiveS: 900,
				Errors: map[string]int{ErrTimeout: 1000, ErrRefused: 1000, ErrReset: 1000, ErrTLS: 1000, ErrDNS: 1000}})
		}
		big = append(big, w)
	}
	if err := s.Queue.Add(big...); err != nil {
		t.Fatal(err)
	}
	if outcome, err := s.SendOnce(context.Background()); outcome != Sent || err != nil {
		t.Fatalf("%s %v", outcome, err)
	}
	_, rep, size := fp.last(t)
	if size > MaxBody || len(rep.Windows) == 0 || len(rep.Windows) >= BatchWindows {
		t.Fatalf("body of %d bytes with %d windows", size, len(rep.Windows))
	}
	if s.Queue.Len() != BatchWindows-len(rep.Windows) {
		t.Fatalf("%d left, %d sent", s.Queue.Len(), len(rep.Windows))
	}
}

// A window that alone is larger than a batch may be can never be sent: it
// leaves the queue, and the next one goes.
func TestSendDropsAWindowThatNeverFits(t *testing.T) {
	s, fp := newSender(t, 0)
	huge := win(t0, 0)
	huge.ConfigRevision = string(make([]byte, MaxBody)) // escaped as \u0000: far past the limit
	if err := s.Queue.Add(huge, win(t0, 1)); err != nil {
		t.Fatal(err)
	}
	if outcome, _ := s.SendOnce(context.Background()); outcome != Dropped || s.Queue.Len() != 1 {
		t.Fatalf("%s, %d left", outcome, s.Queue.Len())
	}
	if outcome, err := s.SendOnce(context.Background()); outcome != Sent || err != nil {
		t.Fatalf("%s %v", outcome, err)
	}
	if _, rep, _ := fp.last(t); len(rep.Windows) != 1 || rep.Windows[0].From != win(t0, 1).From {
		t.Fatalf("sent %+v", rep.Windows)
	}
}

// 413: the batch stays queued and the next attempt carries half as many
// windows, down to one.
func TestSendHalvesTheBatchAfter413(t *testing.T) {
	s, fp := newSender(t, 120)
	fp.status = http.StatusRequestEntityTooLarge
	for _, want := range []int{50, 25, 12, 6, 3, 1, 1} {
		if outcome, _ := s.SendOnce(context.Background()); outcome != Kept || s.Queue.Len() != 120 {
			t.Fatalf("413: %s with %d left", outcome, s.Queue.Len())
		}
		if _, rep, _ := fp.last(t); len(rep.Windows) != want {
			t.Fatalf("batch of %d windows, want %d", len(rep.Windows), want)
		}
	}
	fp.status = http.StatusOK
	if outcome, _ := s.SendOnce(context.Background()); outcome != Sent || s.Queue.Len() != 119 || s.Limit != 1 {
		t.Fatalf("after the 413s: %s, %d left, limit %d", outcome, s.Queue.Len(), s.Limit)
	}
}

func TestSendFollowsThePanelsAnswer(t *testing.T) {
	for _, c := range []struct {
		status int
		want   Outcome
		left   int
	}{
		{http.StatusOK, Sent, 0},
		{http.StatusBadRequest, Dropped, 0},
		{http.StatusUnauthorized, StopAuth, 3},
		{http.StatusForbidden, StopAuth, 3},
		{http.StatusNotFound, StopOffer, 3},
		{http.StatusRequestEntityTooLarge, Kept, 3},
		{http.StatusTooManyRequests, Kept, 3},
		{http.StatusInternalServerError, Kept, 3},
		{http.StatusBadGateway, Kept, 3},
	} {
		s, fp := newSender(t, 3)
		fp.status = c.status
		outcome, _ := s.SendOnce(context.Background())
		if outcome != c.want || s.Queue.Len() != c.left {
			t.Errorf("HTTP %d: %s with %d left, want %s with %d", c.status, outcome, s.Queue.Len(), c.want, c.left)
		}
	}
}

type statusErr int

func (e statusErr) Error() string   { return "HTTP " + itoa(int(e)) }
func (e statusErr) HTTPStatus() int { return int(e) }

// The panel refuses a whole request (400) for one window it does not take:
// the batch is split in halves and sent again, and only the window refused
// alone is dropped; the others reach the panel.
func TestSend400SplitsTheBatchAndDropsOnlyTheBadWindow(t *testing.T) {
	s, _ := newSender(t, 20)
	bad := win(t0, 13).From
	var posts, accepted int
	s.Post = func(_ context.Context, body []byte) error {
		posts++
		var rep Report
		if err := json.Unmarshal(body, &rep); err != nil {
			t.Fatal(err)
		}
		for _, w := range rep.Windows {
			if w.From == bad {
				return statusErr(http.StatusBadRequest)
			}
		}
		accepted += len(rep.Windows)
		return nil
	}
	outcome, _ := s.SendOnce(context.Background())
	if outcome != Dropped || s.Queue.Len() != 0 || accepted != 19 {
		t.Fatalf("%s: %d left, %d accepted", outcome, s.Queue.Len(), accepted)
	}
	if posts > 2*5+1 {
		t.Fatalf("%d requests for one bad window of 20", posts)
	}

	// An answer that stops the sending part-way keeps what was not sent.
	s, _ = newSender(t, 8)
	bad = win(t0, 1).From
	posts = 0
	s.Post = func(_ context.Context, body []byte) error {
		posts++
		var rep Report
		_ = json.Unmarshal(body, &rep)
		for _, w := range rep.Windows {
			if w.From == bad {
				return statusErr(http.StatusBadRequest)
			}
		}
		return statusErr(http.StatusServiceUnavailable)
	}
	if outcome, _ := s.SendOnce(context.Background()); outcome != Kept || s.Queue.Len() != 8 {
		t.Fatalf("a 503 for a half: %s, %d left", outcome, s.Queue.Len())
	}

	// However many windows are refused, one attempt makes a bounded number
	// of requests; the rest waits.
	s, _ = newSender(t, 50)
	posts = 0
	s.Post = func(context.Context, []byte) error {
		posts++
		return statusErr(http.StatusBadRequest)
	}
	s.SendOnce(context.Background())
	if posts != MaxSplitPosts || s.Queue.Len() == 0 || s.Queue.Len() == 50 {
		t.Fatalf("%d requests, %d left", posts, s.Queue.Len())
	}
}

func TestSendKeepsTheQueueWhenThePanelIsUnreachable(t *testing.T) {
	s, _ := newSender(t, 2)
	client, err := panel.New("http://127.0.0.1:1", panel.Endpoints{})
	if err != nil {
		t.Fatal(err)
	}
	s.Post = func(ctx context.Context, body []byte) error { return client.SendRouteReports(ctx, "t", body) }
	if outcome, _ := s.SendOnce(context.Background()); outcome != Kept || s.Queue.Len() != 2 {
		t.Fatalf("%s, %d left", outcome, s.Queue.Len())
	}
}

func TestSendWritesTheContractsShape(t *testing.T) {
	s, fp := newSender(t, 0)
	a := newAgg(900)
	run(a, 0, 10, on("vless"))
	a.Probe("hysteria2-ingress", at(10), 0, context.DeadlineExceeded)
	run(a, 11, 900, on("vless"))
	if err := s.Queue.Add(a.TakeClosed()...); err != nil {
		t.Fatal(err)
	}
	if _, err := s.SendOnce(context.Background()); err != nil {
		t.Fatal(err)
	}
	fp.mu.Lock()
	body := fp.bodies[0]
	fp.mu.Unlock()
	var raw map[string]any
	if err := json.Unmarshal(body, &raw); err != nil {
		t.Fatal(err)
	}
	w := raw["windows"].([]any)[0].(map[string]any)
	for _, key := range []string{"from", "to", "config_revision", "connected_s", "reconnecting_s", "switches", "network_changes", "routes"} {
		if _, ok := w[key]; !ok {
			t.Fatalf("window lacks %q: %s", key, body)
		}
	}
	for _, r := range w["routes"].([]any) {
		route := r.(map[string]any)
		if _, ok := route["errors"].(map[string]any); !ok {
			t.Fatalf("errors must be an object: %s", body)
		}
		if route["id"] == "hysteria2-ingress" {
			if _, ok := route["latency_ms"]; ok {
				t.Fatalf("latency_ms must be absent without an answer: %s", body)
			}
		}
	}
}

func TestPrintableVersion(t *testing.T) {
	if got := printable("0.1.15\n\x00-beta"+string(make([]byte, 40)), 32); got != "0.1.15-beta" {
		t.Fatalf("%q", got)
	}
	long := "0123456789012345678901234567890123456789"
	if got := printable(long, 32); len(got) != 32 {
		t.Fatalf("%q", got)
	}
}
