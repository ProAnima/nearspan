package update

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
	"time"

	"github.com/ProAnima/nearspan/core/internal/fallbackdns"
)

// statsClient sends events when Stats.Client is nil (each send has its
// own deadline).
var statsClient = fallbackdns.Client(0)

// Stats sends ProAnima Hub the anonymous usage events Sketchover sends: a
// launch when the core starts, a heartbeat every five minutes while it runs
// (the hub counts "online" from it) and "updated" after an update. Only a
// random install id, the version, the system and the architecture leave the
// device; the user can turn it off (Enabled).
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
}

// Run sends launch (and updated, after an update), then heartbeats until
// ctx ends. Failures are dropped: the next beat comes anyway.
func (s *Stats) Run(ctx context.Context) {
	every := s.Every
	if every == 0 {
		every = 5 * time.Minute
	}
	// The launch (and "updated") go first; until the hub took them, they
	// are retried with each beat.
	start := []string{"launch"}
	if s.JustUpdatedEvent {
		start = append(start, "updated")
	}
	started := false
	for {
		if s.Enabled == nil || s.Enabled() {
			kinds := []string{"heartbeat"}
			if !started {
				kinds = start
			}
			if err := s.send(ctx, kinds); err == nil {
				started = true
			}
		}
		select {
		case <-ctx.Done():
			return
		case <-time.After(every):
		}
	}
}

func (s *Stats) send(ctx context.Context, kinds []string) error {
	events := make([]map[string]string, 0, len(kinds))
	for _, k := range kinds {
		events = append(events, map[string]string{"kind": k})
	}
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
	if resp.StatusCode >= 300 {
		return fmt.Errorf("stats: hub answered %s", resp.Status)
	}
	return nil
}
