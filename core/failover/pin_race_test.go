package failover

import (
	"context"
	"errors"
	"sync"
	"testing"
	"time"
)

// heldProber holds every probe until release is closed, and says on started
// that one has begun; routes in ok answer.
type heldProber struct {
	mu      sync.Mutex
	ok      map[string]bool
	release chan struct{}
	started chan struct{}
}

func (p *heldProber) Probe(ctx context.Context, id string) (time.Duration, error) {
	p.mu.Lock()
	release, started := p.release, p.started
	p.mu.Unlock()
	if started != nil {
		select {
		case started <- struct{}{}:
		default:
		}
	}
	if release != nil {
		<-release
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	if p.ok[id] {
		return time.Millisecond, nil
	}
	return 0, errors.New("down")
}

func (p *heldProber) hold() chan struct{} {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.release, p.started = make(chan struct{}), make(chan struct{}, 8)
	return p.release
}

func (p *heldProber) answer(id string) {
	p.mu.Lock()
	defer p.mu.Unlock()
	p.ok[id] = true
}

type lastSwitch struct {
	mu   sync.Mutex
	last string
}

func (s *lastSwitch) Switch(id string) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.last = id
	return nil
}

func (s *lastSwitch) get() string {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.last
}

// pinWhileProbing pins b while an Act is waiting for its probes, lets the
// probes end (a answering when aAnswers) and returns the state after.
func pinWhileProbing(t *testing.T, fromReconnecting, aAnswers bool) (Snapshot, string) {
	t.Helper()
	now := time.Unix(1000, 0)
	p := &heldProber{ok: map[string]bool{}}
	sw := &lastSwitch{}
	c, err := New([]string{"a", "b"}, DefaultPolicy(), p, sw, Options{})
	if err != nil {
		t.Fatal(err)
	}
	if fromReconnecting {
		c.Act(context.Background(), now) // nothing answers: reconnecting
		if c.Snapshot().Mode != ModeReconnecting {
			t.Fatalf("want reconnecting first: %+v", c.Snapshot())
		}
		now = now.Add(time.Minute)
	}
	release := p.hold()
	done := make(chan struct{})
	go func() { c.Act(context.Background(), now); close(done) }()
	<-p.started
	if err := c.Pin(now, "b"); err != nil {
		t.Fatal(err)
	}
	if aAnswers {
		p.answer("a")
	}
	close(release)
	<-done
	return c.Snapshot(), sw.get()
}

// A press on a route while the controller was still choosing one (a start,
// a reconnect attempt) is what stays: the probes that come back later must
// not switch away from it, nor give up on every route.
func TestPinWhileChoosingStands(t *testing.T) {
	for _, tc := range []struct {
		name                       string
		fromReconnecting, aAnswers bool
	}{
		{"start, nothing answers", false, false},
		{"start, another route answers", false, true},
		{"reconnecting, another route answers", true, true},
		{"reconnecting, nothing answers", true, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			s, selector := pinWhileProbing(t, tc.fromReconnecting, tc.aAnswers)
			if s.Mode != ModePinned || s.Active != "b" || selector != "b" {
				t.Fatalf("the pin must stand: mode=%s active=%q selector=%q", s.Mode, s.Active, selector)
			}
		})
	}
}
