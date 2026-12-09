package routereport

import (
	"encoding/json"
	"os"
	"path/filepath"
	"runtime"
	"testing"
	"time"
)

// clock is a settable time source.
type clock struct{ now time.Time }

func (c *clock) Now() time.Time { return c.now }

// win is a closed 15-minute window starting i windows after start.
func win(start time.Time, i int) Window {
	from := start.Add(time.Duration(i) * 15 * time.Minute)
	return Window{
		From: formatTime(from), To: formatTime(from.Add(15 * time.Minute)), ConfigRevision: "r1", ConnectedS: 900,
		Routes: []RouteWindow{{ID: "vless", Probes: 1, OK: 1, Latency: &Latency{P50: 80, Max: 80}, ActiveS: 900}},
	}
}

func TestQueueSurvivesARestart(t *testing.T) {
	path := filepath.Join(t.TempDir(), FileName)
	c := &clock{now: t0.Add(time.Hour)}
	q := OpenQueue(path, "dev_1", c.Now)
	if err := q.Add(win(t0, 0), win(t0, 1)); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(path + ".tmp"); !os.IsNotExist(err) {
		t.Fatalf("the temporary file was left behind: %v", err)
	}
	if runtime.GOOS != "windows" {
		info, err := os.Stat(path)
		if err != nil || info.Mode().Perm() != 0o600 {
			t.Fatalf("the queue must be readable by its owner only: %v %v", info.Mode(), err)
		}
	}
	again := OpenQueue(path, "dev_1", c.Now)
	if again.Len() != 2 || !again.LastEnd().Equal(t0.Add(30*time.Minute)) {
		t.Fatalf("reloaded: %d windows, last end %v", again.Len(), again.LastEnd())
	}
	got := again.Oldest(10)
	if got[0].From != "2026-12-09T11:00:00Z" || got[0].Routes[0].Latency.P50 != 80 {
		t.Fatalf("reloaded windows: %+v", got)
	}
}

func TestQueueOfAnotherDeviceIsDropped(t *testing.T) {
	path := filepath.Join(t.TempDir(), FileName)
	c := &clock{now: t0.Add(time.Hour)}
	if err := OpenQueue(path, "dev_old", c.Now).Add(win(t0, 0)); err != nil {
		t.Fatal(err)
	}
	if q := OpenQueue(path, "dev_new", c.Now); q.Len() != 0 {
		t.Fatalf("windows of another device were kept: %d", q.Len())
	}
	if _, err := os.Stat(path); !os.IsNotExist(err) {
		t.Fatalf("the other device's file stays: %v", err)
	}
	// A broken file counts as empty too.
	if err := os.WriteFile(path, []byte("{broken"), 0o600); err != nil {
		t.Fatal(err)
	}
	if q := OpenQueue(path, "dev_new", c.Now); q.Len() != 0 {
		t.Fatal("a broken file was read")
	}
}

func TestQueueLimits(t *testing.T) {
	path := filepath.Join(t.TempDir(), FileName)
	c := &clock{now: t0.Add(800 * 15 * time.Minute)}
	q := OpenQueue(path, "dev_1", c.Now)
	var all []Window
	for i := 0; i < 800; i++ { // 8 days and 8 hours of windows, from t0 on, up to now
		all = append(all, win(t0, i))
	}
	if err := q.Add(all...); err != nil {
		t.Fatal(err)
	}
	// Seven days back from now: only the windows that started after then.
	if q.Len() > MaxWindows {
		t.Fatalf("more than %d windows kept: %d", MaxWindows, q.Len())
	}
	oldest := q.Oldest(1)[0]
	from, _ := parseTime(oldest.From)
	if !from.After(c.now.Add(-MaxAge)) {
		t.Fatalf("a window older than seven days was kept: %s", oldest.From)
	}
	if last := q.Oldest(MaxWindows)[q.Len()-1]; last.From != all[len(all)-1].From {
		t.Fatalf("the newest window was dropped: %s", last.From)
	}

	// Time passes: what ages out is dropped before it is sent.
	c.now = c.now.Add(24 * time.Hour)
	if got := q.Oldest(BatchWindows); len(got) != BatchWindows {
		t.Fatalf("batch: %d", len(got))
	}
	from, _ = parseTime(q.Oldest(1)[0].From)
	if !from.After(c.now.Add(-MaxAge)) {
		t.Fatalf("an aged window is still offered: %v", from)
	}

	// More than MaxWindows young windows: the oldest go.
	c.now = t0.Add(10 * 24 * time.Hour)
	fresh := OpenQueue(filepath.Join(t.TempDir(), FileName), "dev_1", c.Now)
	var young []Window
	for i := 0; i < MaxWindows+10; i++ {
		young = append(young, win(c.now.Add(-6*24*time.Hour), i))
	}
	if err := fresh.Add(young...); err != nil {
		t.Fatal(err)
	}
	if fresh.Len() != MaxWindows || fresh.Oldest(1)[0].From != young[10].From {
		t.Fatalf("kept %d, oldest %s", fresh.Len(), fresh.Oldest(1)[0].From)
	}
}

func TestQueueDropsWhatThePanelWouldRefuse(t *testing.T) {
	c := &clock{now: t0.Add(time.Hour)}
	q := OpenQueue(filepath.Join(t.TempDir(), FileName), "dev_1", c.Now)
	short := win(t0, 0)
	short.To = formatTime(t0.Add(30 * time.Second))
	idle := win(t0, 1)
	idle.ConnectedS = 0
	broken := win(t0, 2)
	broken.From = "yesterday"
	good := win(t0, 3)
	if err := q.Add(short, idle, broken, good, good); err != nil {
		t.Fatal(err)
	}
	if got := q.Oldest(10); len(got) != 1 || got[0].From != good.From {
		t.Fatalf("kept: %+v", got)
	}
}

// A window is not offered when it is only just young enough for the panel:
// ten minutes' margin, for the request's way and the panel's clock.
func TestQueueKeepsAMarginToTheAgeLimit(t *testing.T) {
	c := &clock{now: t0.Add(MaxAge)}
	q := OpenQueue(filepath.Join(t.TempDir(), FileName), "dev_1", c.Now)
	// Starts 5 minutes after the limit: inside the margin.
	edge := win(t0.Add(5*time.Minute), 0)
	young := win(t0.Add(15*time.Minute), 0)
	if err := q.Add(edge, young); err != nil {
		t.Fatal(err)
	}
	if got := q.Oldest(10); len(got) != 1 || got[0].From != young.From {
		t.Fatalf("offered: %+v", got)
	}
}

// A window that ends more than a few minutes after now (closed before the
// clock was set back) is held, not sent - the panel would refuse the whole
// request for it - and not dropped: it goes once the clock has caught up.
func TestQueueHoldsWindowsFromTheFuture(t *testing.T) {
	c := &clock{now: t0.Add(time.Hour)}
	q := OpenQueue(filepath.Join(t.TempDir(), FileName), "dev_1", c.Now)
	ahead := win(t0, 8) // 13:00-13:15, two hours ahead
	edge := win(t0, 4)  // 12:00-12:15: ends 15 minutes ahead
	past := win(t0, 2)  // 11:30-11:45
	soon := win(t0, 3)  // 11:45-12:00: ends now
	if err := q.Add(ahead, edge, past, soon); err != nil {
		t.Fatal(err)
	}
	got := q.Oldest(10)
	if len(got) != 2 || got[0].From != past.From || got[1].From != soon.From || q.Len() != 4 {
		t.Fatalf("offered %+v of %d", got, q.Len())
	}
	if got := q.Oldest(1); len(got) != 1 || got[0].From != past.From {
		t.Fatalf("one: %+v", got)
	}
	c.now = t0.Add(2*time.Hour + 15*time.Minute) // 13:15
	if got := q.Oldest(10); len(got) != 4 || got[0].From != ahead.From {
		t.Fatalf("after the clock caught up: %+v", got)
	}
	// 4 minutes ahead still goes.
	c.now = t0.Add(time.Hour + 11*time.Minute)
	if got := q.Oldest(10); len(got) != 3 {
		t.Fatalf("a window ending within the panel's leeway: %d", len(got))
	}
}

func TestQueueRemoveAndClear(t *testing.T) {
	path := filepath.Join(t.TempDir(), FileName)
	c := &clock{now: t0.Add(2 * time.Hour)}
	q := OpenQueue(path, "dev_1", c.Now)
	if err := q.Add(win(t0, 0), win(t0, 1), win(t0, 2)); err != nil {
		t.Fatal(err)
	}
	if err := q.Remove([]Window{win(t0, 0), win(t0, 2)}); err != nil {
		t.Fatal(err)
	}
	var f queueFile
	data, _ := os.ReadFile(path)
	if err := json.Unmarshal(data, &f); err != nil || len(f.Windows) != 1 || f.Windows[0].From != win(t0, 1).From ||
		f.Device != "dev_1" || f.Schema != queueSchema {
		t.Fatalf("saved after remove: %s %v", data, err)
	}
	if err := q.Clear(); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(path); !os.IsNotExist(err) || q.Len() != 0 {
		t.Fatalf("clear left the file: %v", err)
	}
	// Removing the last window deletes the file as well.
	if err := q.Add(win(t0, 3)); err != nil {
		t.Fatal(err)
	}
	if err := q.Remove([]Window{win(t0, 3)}); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(path); !os.IsNotExist(err) {
		t.Fatalf("an empty queue keeps its file: %v", err)
	}
}
