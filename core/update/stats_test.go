package update

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"sync"
	"testing"
	"time"
)

// statsHub is a hub's events route that answers with status, keeping the
// batches it took.
type statsHub struct {
	srv     *httptest.Server
	mu      sync.Mutex
	status  int
	batches [][]event
}

func newStatsHub(t *testing.T) *statsHub {
	h := &statsHub{status: http.StatusAccepted}
	h.srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		var body struct {
			Events []event `json:"events"`
		}
		_ = json.NewDecoder(r.Body).Decode(&body)
		h.mu.Lock()
		defer h.mu.Unlock()
		if len(body.Events) > maxBatch {
			w.WriteHeader(http.StatusBadRequest)
			return
		}
		if h.status < 300 {
			h.batches = append(h.batches, body.Events)
		}
		w.WriteHeader(h.status)
	}))
	t.Cleanup(h.srv.Close)
	return h
}

func (h *statsHub) answer(status int) {
	h.mu.Lock()
	h.status = status
	h.mu.Unlock()
}

func (h *statsHub) taken() (sizes []int, kinds []string) {
	h.mu.Lock()
	defer h.mu.Unlock()
	for _, b := range h.batches {
		sizes = append(sizes, len(b))
		for _, e := range b {
			kinds = append(kinds, e.Kind)
		}
	}
	return sizes, kinds
}

func newTestStats(h *statsHub, dir string, now *time.Time) *Stats {
	return &Stats{Hub: h.srv.URL, Project: Project, Version: "0.1.2", Target: "windows", Arch: "x86_64",
		InstallID: func() string { return "test-id" }, Dir: dir, Now: func() time.Time { return *now }}
}

// Without the hub the launch waits on disk, survives a restart and goes
// with its own time once the hub answers (ProAnima Brand rule stat-queue).
func TestEventsWaitForTheHubAndKeepTheirTime(t *testing.T) {
	h := newStatsHub(t)
	dir := t.TempDir()
	now := time.Unix(1_797_000_000, 0)
	h.answer(http.StatusBadGateway)
	s := newTestStats(h, dir, &now)
	s.add(event{Kind: "launch", At: now.Unix()})
	s.add(event{Kind: "updated", At: now.Unix()})
	s.flush(context.Background())
	if _, err := os.Stat(filepath.Join(dir, QueueFile)); err != nil {
		t.Fatalf("the events are not kept: %v", err)
	}

	// The core restarts an hour later; now the hub answers.
	now = now.Add(time.Hour)
	h.answer(http.StatusAccepted)
	again := newTestStats(h, dir, &now)
	again.load()
	again.flush(context.Background())
	h.mu.Lock()
	got := h.batches
	h.mu.Unlock()
	if len(got) != 1 || len(got[0]) != 3 || got[0][0].Kind != "launch" || got[0][1].Kind != "updated" ||
		got[0][2].Kind != "heartbeat" {
		t.Fatalf("batches: %+v", got)
	}
	if got[0][0].At != 1_797_000_000 || got[0][2].At != now.Unix() {
		t.Fatalf("each event goes with its own time: %+v", got[0])
	}
	if _, err := os.Stat(filepath.Join(dir, QueueFile)); !os.IsNotExist(err) {
		t.Fatalf("a queue the hub took leaves no file: %v", err)
	}
}

// Up to 50 events go in one request; a week-old event is not sent.
func TestTheQueueGoesInBatchesAndForgetsOldEvents(t *testing.T) {
	h := newStatsHub(t)
	now := time.Unix(1_797_000_000, 0)
	s := newTestStats(h, t.TempDir(), &now)
	s.add(event{Kind: "launch", At: now.Add(-8 * 24 * time.Hour).Unix()})
	for range 120 {
		s.add(event{Kind: "launch", At: now.Add(-time.Hour).Unix()})
	}
	s.flush(context.Background())
	sizes, kinds := h.taken()
	if len(sizes) != 3 || sizes[0] != 50 || sizes[1] != 50 || sizes[2] != 21 {
		t.Fatalf("batches of %v", sizes)
	}
	if len(kinds) != 121 || kinds[120] != "heartbeat" {
		t.Fatalf("the 120 launches of the week and a heartbeat: %d events", len(kinds))
	}
}

// A batch the hub refuses as wrong is dropped, not sent for ever; one it
// could not take now (rate limit, an outage) stays.
func TestARefusedBatchIsDroppedARateLimitedOneStays(t *testing.T) {
	h := newStatsHub(t)
	now := time.Unix(1_797_000_000, 0)
	s := newTestStats(h, t.TempDir(), &now)
	s.add(event{Kind: "launch", At: now.Unix()})
	h.answer(http.StatusTooManyRequests)
	s.flush(context.Background())
	if len(s.queue) != 1 {
		t.Fatalf("a rate-limited launch is kept: %v", s.queue)
	}
	h.answer(http.StatusBadRequest)
	s.flush(context.Background())
	if len(s.queue) != 0 {
		t.Fatalf("a refused launch is dropped: %v", s.queue)
	}
}

// While the statistics are off nothing is queued or sent, and what waited
// is erased (rule stat-switch); the launch of this run goes once they are on.
func TestStatisticsOffKeepNothing(t *testing.T) {
	h := newStatsHub(t)
	dir := t.TempDir()
	now := time.Unix(1_797_000_000, 0)
	if err := os.WriteFile(filepath.Join(dir, QueueFile), []byte(`[{"kind":"launch","at":1796990000}]`), 0o600); err != nil {
		t.Fatal(err)
	}
	var mu sync.Mutex
	on := false
	s := newTestStats(h, dir, &now)
	s.Every = 10 * time.Millisecond
	s.Enabled = func() bool { mu.Lock(); defer mu.Unlock(); return on }
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go s.Run(ctx)
	deadline := time.Now().Add(5 * time.Second)
	for {
		if _, err := os.Stat(filepath.Join(dir, QueueFile)); os.IsNotExist(err) {
			break
		}
		if time.Now().After(deadline) {
			t.Fatal("the queue of a run with the statistics off is not erased")
		}
		time.Sleep(5 * time.Millisecond)
	}
	if sizes, _ := h.taken(); len(sizes) != 0 {
		t.Fatalf("sent while off: %v", sizes)
	}
	mu.Lock()
	on = true
	mu.Unlock()
	for {
		if _, kinds := h.taken(); len(kinds) >= 2 {
			if kinds[0] != "launch" || kinds[1] != "heartbeat" {
				t.Fatalf("after the yes: %v", kinds)
			}
			return
		}
		if time.Now().After(deadline) {
			t.Fatal("nothing was sent after the yes")
		}
		time.Sleep(5 * time.Millisecond)
	}
}
