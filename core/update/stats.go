package update

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"sync"
	"time"

	"github.com/ProAnima/nearspan/core/internal/fallbackdns"
)

// statsClient sends events when Stats.Client is nil (each send has its
// own deadline).
var statsClient = fallbackdns.Client(0)

const (
	// QueueFile keeps the events the hub has not taken yet, in Stats.Dir.
	QueueFile = "stats-queue.json"
	// maxBatch is how many events go in one request (the hub takes 50).
	maxBatch = 50
	// maxQueued is how many events wait at most; the oldest go first.
	maxQueued = 500
	// maxAge: an event older than a week is not sent (ProAnima Brand rule
	// stat-queue; the hub would take it as sent now).
	maxAge = 7 * 24 * time.Hour
)

// Stats sends ProAnima Hub the anonymous usage events Sketchover sends: a
// launch when the core starts, a heartbeat every five minutes while it runs
// (the hub counts "online" from it) and "updated" after an update. Only a
// random install id, the version, the system and the architecture leave the
// device; the user can turn it off (Enabled).
//
// Without the network the launch and "updated" wait in a queue kept in Dir
// and go in batches of up to 50 once the hub answers, each with the time it
// happened; a week-old event is dropped (rule stat-queue). A heartbeat is
// not queued: it says the core runs now. While the statistics are off
// nothing is queued, and turning them off erases the queue (stat-switch).
type Stats struct {
	Hub, Project     string
	Version          string
	Target, Arch     string
	Client           *http.Client
	InstallID        func() string
	Channel          func() string
	Enabled          func() bool
	Every            time.Duration
	JustUpdatedEvent bool
	// Dir keeps the queue (QueueFile); empty keeps it in memory only.
	Dir string
	// Now is the clock; nil is time.Now.
	Now func() time.Time

	mu    sync.Mutex
	queue []event
}

// event is one event as the hub takes it; At is in Unix seconds.
type event struct {
	Kind string `json:"kind"`
	At   int64  `json:"at"`
}

// Run sends launch (and updated, after an update), then heartbeats until
// ctx ends. What the hub did not take waits for the next beat.
func (s *Stats) Run(ctx context.Context) {
	every := s.Every
	if every == 0 {
		every = 5 * time.Minute
	}
	s.load()
	// The launch (and "updated") join the queue once the statistics are
	// on: before the person agreed, nothing is kept about this run either.
	started := s.now().Unix()
	pending := []string{"launch"}
	if s.JustUpdatedEvent {
		pending = append(pending, "updated")
	}
	for {
		if s.Enabled == nil || s.Enabled() {
			for _, k := range pending {
				s.add(event{Kind: k, At: started})
			}
			pending = nil
			s.flush(ctx)
		} else {
			s.Erase()
		}
		select {
		case <-ctx.Done():
			return
		case <-time.After(every):
		}
	}
}

func (s *Stats) now() time.Time {
	if s.Now != nil {
		return s.Now()
	}
	return time.Now()
}

// Erase forgets the events not sent yet, in memory and on disk: the
// statistics were turned off, or the person's data was deleted.
func (s *Stats) Erase() {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.queue = nil
	if s.Dir != "" {
		_ = os.Remove(filepath.Join(s.Dir, QueueFile))
	}
}

// load reads the queue a previous run left.
func (s *Stats) load() {
	if s.Dir == "" {
		return
	}
	data, err := os.ReadFile(filepath.Join(s.Dir, QueueFile))
	if err != nil {
		return
	}
	var q []event
	if json.Unmarshal(data, &q) != nil {
		return
	}
	s.mu.Lock()
	s.queue = q
	s.mu.Unlock()
}

func (s *Stats) add(e event) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.queue = append(s.queue, e)
	if over := len(s.queue) - maxQueued; over > 0 {
		s.queue = append([]event(nil), s.queue[over:]...)
	}
	s.saveLocked()
}

// saveLocked keeps the queue on disk; an empty queue leaves no file.
func (s *Stats) saveLocked() {
	if s.Dir == "" {
		return
	}
	path := filepath.Join(s.Dir, QueueFile)
	if len(s.queue) == 0 {
		_ = os.Remove(path)
		return
	}
	data, err := json.Marshal(s.queue)
	if err != nil {
		return
	}
	tmp := path + ".tmp"
	if os.WriteFile(tmp, data, 0o600) == nil {
		_ = os.Rename(tmp, path)
	}
}

// flush sends the queue, oldest first, in batches, the heartbeat in the
// last one. A batch the hub refuses as malformed is dropped: it would be
// refused again. Anything else keeps the rest for the next beat.
func (s *Stats) flush(ctx context.Context) {
	now := s.now()
	s.mu.Lock()
	var fresh []event
	for _, e := range s.queue {
		if now.Sub(time.Unix(e.At, 0)) < maxAge {
			fresh = append(fresh, e)
		}
	}
	if len(fresh) != len(s.queue) {
		s.queue = fresh
		s.saveLocked()
	}
	queued := len(s.queue)
	batch := append(append([]event(nil), s.queue...), event{Kind: "heartbeat", At: now.Unix()})
	s.mu.Unlock()

	for len(batch) > 0 {
		n := min(len(batch), maxBatch)
		err := s.send(ctx, batch[:n])
		var refused *refusedError
		if err != nil && !errors.As(err, &refused) {
			return
		}
		// Taken, or refused for good: these queued events are done. The
		// queue only grows at its end meanwhile (Run adds, then flushes).
		done := min(n, queued)
		queued -= done
		s.mu.Lock()
		s.queue = s.queue[min(done, len(s.queue)):]
		s.saveLocked()
		s.mu.Unlock()
		batch = batch[n:]
	}
}

// refusedError: the hub answered the batch is wrong (4xx other than 408
// and 429); sending it again changes nothing.
type refusedError struct{ status string }

func (e *refusedError) Error() string { return "stats: hub refused the events: " + e.status }

func (s *Stats) send(ctx context.Context, events []event) error {
	channel := "stable"
	if s.Channel != nil && s.Channel() == "beta" {
		channel = "beta"
	}
	body, err := json.Marshal(map[string]any{
		"install_id": s.InstallID(),
		"version":    s.Version,
		"os":         s.Target,
		"arch":       s.Arch,
		"channel":    channel,
		"events":     events,
	})
	if err != nil {
		return err
	}
	endpoint := fmt.Sprintf("%s/v1/%s/events", trimSlash(s.Hub), url.PathEscape(s.Project))
	ctx, cancel := context.WithTimeout(ctx, 20*time.Second)
	defer cancel()
	req, err := http.NewRequestWithContext(ctx, http.MethodPost, endpoint, bytes.NewReader(body))
	if err != nil {
		return err
	}
	req.Header.Set("Content-Type", "application/json")
	client := s.Client
	if client == nil {
		client = statsClient
	}
	resp, err := client.Do(req)
	if err != nil {
		return err
	}
	resp.Body.Close()
	switch {
	case resp.StatusCode < 300:
		return nil
	case resp.StatusCode >= 400 && resp.StatusCode < 500 &&
		resp.StatusCode != http.StatusRequestTimeout && resp.StatusCode != http.StatusTooManyRequests:
		return &refusedError{resp.Status}
	default:
		return fmt.Errorf("stats: hub answered %s", resp.Status)
	}
}
