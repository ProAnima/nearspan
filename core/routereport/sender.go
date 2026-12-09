package routereport

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
)

// Outcome is what one send attempt came to.
type Outcome int

const (
	// Idle: nothing was waiting.
	Idle Outcome = iota
	// Sent: the panel took the batch (200); it left the queue.
	Sent
	// Dropped: the panel refused a window for good (400 for a request of that
	// window alone); it left the queue, because it would never be taken. The
	// other windows of the batch were sent, or stay queued.
	Dropped
	// Kept: no answer, or 413, 429, 5xx: the batch stays queued and goes
	// with the next window (after a 413 in a batch half as large).
	Kept
	// StopOffer: the panel takes no reports (404). Stop until a config
	// offers them again.
	StopOffer
	// StopAuth: the device is unknown, revoked or not allowed (401, 403).
	// Stop until the device is enrolled again.
	StopAuth
)

func (o Outcome) String() string {
	switch o {
	case Idle:
		return "idle"
	case Sent:
		return "sent"
	case Dropped:
		return "dropped"
	case Kept:
		return "kept"
	case StopOffer:
		return "stop-offer"
	case StopAuth:
		return "stop-auth"
	}
	return "unknown"
}

// HTTPStatus is implemented by an error that carries the panel's answer
// (panel.StatusError).
type HTTPStatus interface {
	HTTPStatus() int
}

// PostFunc sends one report body to the panel that issued the config, with
// the device token; nil error means the panel answered 2xx.
type PostFunc func(ctx context.Context, body []byte) error

// Sender sends the queued windows.
type Sender struct {
	Queue  *Queue
	Client Client
	Post   PostFunc
	// Limit is how many windows a batch may hold (0: BatchWindows). A 413
	// halves it, down to one, so the next attempt sends a smaller batch
	// instead of the same one; the caller keeps it from one send to the next.
	Limit int
}

// MaxSplitPosts bounds the requests one SendOnce makes while it splits a
// refused batch (the panel takes 30 an hour from a device): what is left
// stays queued for the next attempt.
const MaxSplitPosts = 12

// SendOnce posts the oldest queued windows - up to Limit, and no more than
// fit in MaxBody - and applies the answer to the queue. The panel refuses a
// whole request (400) for one window it does not take, so a refused batch
// of several windows is split in halves and the halves are sent on their
// own; only a window refused alone is dropped.
func (s *Sender) SendOnce(ctx context.Context) (Outcome, error) {
	limit := s.Limit
	if limit <= 0 || limit > BatchWindows {
		limit = BatchWindows
	}
	windows := s.Queue.Oldest(limit)
	if len(windows) == 0 {
		return Idle, nil
	}
	body, n, err := buildBody(s.Client, windows)
	if err != nil {
		return Kept, err
	}
	if n == 0 {
		// One window alone is larger than a batch may be: it never will fit.
		return Dropped, s.Queue.Remove(windows[:1])
	}
	posts := 0
	return s.send(ctx, windows[:n], body, &posts)
}

// send posts one batch (body is its report) and applies the answer; a 400
// for more than one window sends each half on its own. It returns the
// outcome of the whole: Dropped when a window was dropped and the rest went,
// otherwise the first answer that stopped it (Kept, StopOffer, StopAuth),
// or Sent.
func (s *Sender) send(ctx context.Context, batch []Window, body []byte, posts *int) (Outcome, error) {
	if *posts >= MaxSplitPosts {
		return Kept, nil
	}
	if body == nil {
		// A part of a batch that fit fits too.
		var err error
		if body, _, err = buildBody(s.Client, batch); err != nil {
			return Kept, err
		}
	}
	*posts++
	err := s.Post(ctx, body)
	outcome := outcomeOf(err)
	switch {
	case outcome == Dropped && len(batch) > 1:
		half := len(batch) / 2
		first, firstErr := s.send(ctx, batch[:half], nil, posts)
		if first != Sent && first != Dropped {
			return first, firstErr
		}
		second, secondErr := s.send(ctx, batch[half:], nil, posts)
		if second != Sent && second != Dropped {
			return second, secondErr
		}
		if first == Dropped || second == Dropped {
			return Dropped, errors.Join(firstErr, secondErr)
		}
		return Sent, nil
	case outcome == Sent || outcome == Dropped:
		if rmErr := s.Queue.Remove(batch); rmErr != nil {
			return outcome, rmErr
		}
	case tooLarge(err):
		s.Limit = max(1, len(batch)/2)
	}
	return outcome, err
}

// tooLarge: the panel answered 413.
func tooLarge(err error) bool {
	var status HTTPStatus
	return errors.As(err, &status) && status.HTTPStatus() == http.StatusRequestEntityTooLarge
}

// outcomeOf reads the panel's answer as the contract says.
func outcomeOf(err error) Outcome {
	if err == nil {
		return Sent
	}
	var status HTTPStatus
	if !errors.As(err, &status) {
		return Kept
	}
	switch status.HTTPStatus() {
	case http.StatusBadRequest:
		return Dropped
	case http.StatusUnauthorized, http.StatusForbidden:
		return StopAuth
	case http.StatusNotFound:
		return StopOffer
	}
	return Kept
}

// buildBody is the report of the longest prefix of windows whose body fits
// in MaxBody: windows are dropped from the end until it does; n is how many
// it holds (0: not even the first one fits).
func buildBody(client Client, windows []Window) (body []byte, n int, err error) {
	client.Version = printable(client.Version, 32)
	n = len(windows)
	for ; n > 0; n-- {
		out := make([]Window, n)
		for i, w := range windows[:n] {
			out[i] = w.normalized()
		}
		body, err = json.Marshal(Report{Schema: Schema, Client: client, Windows: out})
		if err != nil {
			return nil, 0, err
		}
		if len(body) <= MaxBody {
			return body, n, nil
		}
	}
	return nil, 0, nil
}

// printable keeps the printable ASCII of s, at most limit characters.
func printable(s string, limit int) string {
	out := make([]byte, 0, min(len(s), limit))
	for i := 0; i < len(s) && len(out) < limit; i++ {
		if c := s[i]; c >= 0x20 && c < 0x7f {
			out = append(out, c)
		}
	}
	return string(out)
}
