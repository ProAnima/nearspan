package routereport

import (
	"encoding/json"
	"errors"
	"os"
	"sync"
	"time"
)

// FileName is the queue's file in the service's state folder.
const FileName = "route-reports.json"

const queueSchema = "nearspan.route-report-queue/v1"

// queueFile is the queue on disk. Device is the panel's id of the device the
// windows were collected for: after another enrollment they are not sent.
type queueFile struct {
	Schema  string   `json:"schema"`
	Device  string   `json:"device"`
	Windows []Window `json:"windows"`
}

// Queue keeps closed windows until the panel has them: in memory and in a
// file only the service can read, replaced atomically on every change. At
// most MaxWindows windows, none that starts more than MaxAge ago; when there
// are more, the oldest go. It is safe for concurrent use.
type Queue struct {
	mu      sync.Mutex
	path    string
	device  string
	now     func() time.Time
	windows []Window
}

// OpenQueue loads the queue kept at path for device. A file that cannot be
// read, or that belongs to another device, counts as empty and is replaced
// at the next change. now is the clock (nil: time.Now).
func OpenQueue(path, device string, now func() time.Time) *Queue {
	if now == nil {
		now = time.Now
	}
	q := &Queue{path: path, device: device, now: now}
	data, err := os.ReadFile(path)
	if err != nil {
		return q
	}
	var f queueFile
	if json.Unmarshal(data, &f) != nil || f.Schema != queueSchema || f.Device != device {
		_ = os.Remove(path)
		return q
	}
	q.windows = f.Windows
	if q.prune() {
		_ = q.save()
	}
	return q
}

// Device is the device the queue belongs to.
func (q *Queue) Device() string { return q.device }

// Add queues closed windows and saves the queue.
func (q *Queue) Add(windows ...Window) error {
	if len(windows) == 0 {
		return nil
	}
	q.mu.Lock()
	defer q.mu.Unlock()
	q.windows = append(q.windows, windows...)
	q.prune()
	return q.save()
}

// Len is how many windows wait.
func (q *Queue) Len() int {
	q.mu.Lock()
	defer q.mu.Unlock()
	return len(q.windows)
}

// LastEnd is the end of the newest window queued (zero when none): a new
// window must not start before it.
func (q *Queue) LastEnd() time.Time {
	q.mu.Lock()
	defer q.mu.Unlock()
	var last time.Time
	for _, w := range q.windows {
		if to, err := parseTime(w.To); err == nil && to.After(last) {
			last = to
		}
	}
	return last
}

// LastEndBy is the end of the newest window queued that ends by t (zero
// when none): with LastEnd, what the aggregator must not start before even
// when a window from before the clock was set back is queued.
func (q *Queue) LastEndBy(t time.Time) time.Time {
	q.mu.Lock()
	defer q.mu.Unlock()
	var last time.Time
	for _, w := range q.windows {
		if to, err := parseTime(w.To); err == nil && to.After(last) && !to.After(t) {
			last = to
		}
	}
	return last
}

// Oldest returns up to n of the oldest windows still worth sending (the
// ones too old for the panel are dropped first). A window that ends more
// than MaxAhead after now is held back, not sent: the panel would refuse
// the whole request for it. Such a window was closed before the clock was
// set back; it goes once the clock has caught up with it (or ages out).
func (q *Queue) Oldest(n int) []Window {
	q.mu.Lock()
	defer q.mu.Unlock()
	if q.prune() {
		_ = q.save()
	}
	latest := q.now().Add(MaxAhead)
	out := make([]Window, 0, min(n, len(q.windows)))
	for _, w := range q.windows {
		if len(out) == n {
			break
		}
		if to, err := parseTime(w.To); err == nil && to.After(latest) {
			continue
		}
		out = append(out, w)
	}
	return out
}

// MaxAhead is how far past the local clock a window may end and still be
// sent: the panel takes a window that ends up to 5 minutes in the future;
// a minute of that is left for the request's way and the clocks' drift.
const MaxAhead = 4 * time.Minute

// ageMargin keeps a window from being sent when it is only just young
// enough for the panel (MaxAge): the request may take a while to get there,
// and the panel's clock may be ahead of this one.
const ageMargin = 10 * time.Minute

// Remove takes the windows that start at the given times out of the queue
// (sent, or refused for good) and saves it.
func (q *Queue) Remove(windows []Window) error {
	q.mu.Lock()
	defer q.mu.Unlock()
	gone := make(map[string]bool, len(windows))
	for _, w := range windows {
		gone[w.From] = true
	}
	kept := q.windows[:0:0]
	for _, w := range q.windows {
		if !gone[w.From] {
			kept = append(kept, w)
		}
	}
	if len(kept) == len(q.windows) {
		return nil
	}
	q.windows = kept
	return q.save()
}

// Clear empties the queue and deletes its file.
func (q *Queue) Clear() error {
	q.mu.Lock()
	defer q.mu.Unlock()
	q.windows = nil
	return removeFile(q.path)
}

// RemoveFile deletes a queue file, if there is one.
func RemoveFile(path string) error { return removeFile(path) }

func removeFile(path string) error {
	if err := os.Remove(path); err != nil && !errors.Is(err, os.ErrNotExist) {
		return err
	}
	_ = os.Remove(path + ".tmp")
	return nil
}

// prune drops what the panel would refuse - a window that does not parse,
// that is not 60 s to an hour long, that started more than MaxAge ago, or a
// second window with the same start - and the oldest windows past
// MaxWindows. Caller holds mu; true if anything went.
func (q *Queue) prune() bool {
	// A window must still be young enough when the request reaches the
	// panel. A window that ends in the future is kept (Oldest holds it).
	oldest := q.now().Add(-MaxAge + ageMargin)
	seen := make(map[string]bool, len(q.windows))
	kept := make([]Window, 0, len(q.windows))
	for _, w := range q.windows {
		from, errFrom := parseTime(w.From)
		to, errTo := parseTime(w.To)
		length := to.Sub(from)
		if errFrom != nil || errTo != nil || length < time.Minute || length > time.Hour ||
			!from.After(oldest) || w.ConnectedS <= 0 || seen[w.From] {
			continue
		}
		seen[w.From] = true
		kept = append(kept, w)
	}
	if over := len(kept) - MaxWindows; over > 0 {
		kept = kept[over:]
	}
	changed := len(kept) != len(q.windows)
	q.windows = kept
	return changed
}

// save writes the queue (or deletes the file when it is empty): a temporary
// file readable by its owner only, then renamed over the old one. Caller
// holds mu.
func (q *Queue) save() error {
	if len(q.windows) == 0 {
		return removeFile(q.path)
	}
	data, err := json.Marshal(queueFile{Schema: queueSchema, Device: q.device, Windows: q.windows})
	if err != nil {
		return err
	}
	tmp := q.path + ".tmp"
	if err := os.WriteFile(tmp, data, 0o600); err != nil {
		return err
	}
	return os.Rename(tmp, q.path)
}
