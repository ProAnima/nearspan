package crashreport

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

var t0 = time.Date(2026, 12, 16, 10, 0, 0, 0, time.UTC)

func write(t *testing.T, path, text string) {
	t.Helper()
	if err := os.WriteFile(path, []byte(text), 0o600); err != nil {
		t.Fatal(err)
	}
}

func TestACrashOfTheLastRunBecomesAReport(t *testing.T) {
	dir := t.TempDir()
	crashLog := filepath.Join(dir, "crash.log")
	coreLog := filepath.Join(dir, "core.log")
	write(t, crashLog, StartMark(t0.Add(-time.Hour), "0.7.1")+
		"panic: runtime error: index out of range [3] with length 3\n\ngoroutine 42 [running]:\nmain.main()\n")
	write(t, coreLog, "line one\nconnected through route nl\n")

	id, err := Collect(dir, crashLog, coreLog, t0)
	if err != nil || id != "20261216T100000Z" {
		t.Fatalf("Collect = %q, %v", id, err)
	}
	got, err := Read(dir, id)
	if err != nil {
		t.Fatal(err)
	}
	for _, want := range []string{"0.7.1", "panic: runtime error: index out of range", "goroutine 42", "connected through route nl"} {
		if !strings.Contains(got.Text, want) {
			t.Errorf("report misses %q:\n%s", want, got.Text)
		}
	}
	if !got.Time.Equal(t0) {
		t.Errorf("time %v, want %v", got.Time, t0)
	}
	if n := Count(dir); n != 1 {
		t.Errorf("Count = %d, want 1", n)
	}
}

func TestACleanRunLeavesNoReport(t *testing.T) {
	dir := t.TempDir()
	crashLog := filepath.Join(dir, "crash.log")
	// A crash two runs ago was reported then; the last run ended well.
	write(t, crashLog, StartMark(t0.Add(-2*time.Hour), "0.7.0")+"panic: old\n"+StartMark(t0.Add(-time.Hour), "0.7.1"))
	if id, err := Collect(dir, crashLog, filepath.Join(dir, "core.log"), t0); err != nil || id != "" {
		t.Fatalf("Collect = %q, %v; want nothing", id, err)
	}
	// No crash log at all: a first start.
	if id, err := Collect(dir, filepath.Join(dir, "none.log"), "", t0); err != nil || id != "" {
		t.Fatalf("Collect without a log = %q, %v", id, err)
	}
	if n := Count(dir); n != 0 {
		t.Errorf("Count = %d", n)
	}
}

func TestTheMarkOfAnOlderCoreIsRead(t *testing.T) {
	// Before 0.8 the mark had no version.
	dir := t.TempDir()
	crashLog := filepath.Join(dir, "crash.log")
	write(t, crashLog, "\n== core started 2026-12-15T09:00:00+04:00 ==\nfatal error: concurrent map writes\n")
	id, err := Collect(dir, crashLog, filepath.Join(dir, "core.log"), t0)
	if err != nil || id == "" {
		t.Fatalf("Collect = %q, %v", id, err)
	}
	r, _ := Read(dir, id)
	if !strings.Contains(r.Text, "2026-12-15T09:00:00+04:00") || !strings.Contains(r.Text, "concurrent map writes") {
		t.Errorf("report:\n%s", r.Text)
	}
}

func TestOnlyTheNewestReportsAreKept(t *testing.T) {
	dir := t.TempDir()
	crashLog := filepath.Join(dir, "crash.log")
	for i := 0; i < maxKept+3; i++ {
		write(t, crashLog, StartMark(t0, "0.7.1")+fmt.Sprintf("panic: number %d\n", i))
		if _, err := Collect(dir, crashLog, "", t0.Add(time.Duration(i)*time.Minute)); err != nil {
			t.Fatal(err)
		}
	}
	reports := List(dir)
	if len(reports) != maxKept {
		t.Fatalf("%d reports kept, want %d", len(reports), maxKept)
	}
	newest, _ := Read(dir, reports[len(reports)-1].ID)
	if !strings.Contains(newest.Text, fmt.Sprintf("panic: number %d", maxKept+2)) {
		t.Errorf("the newest report is not the last crash:\n%s", newest.Text)
	}
}

func TestTwoCrashesInOneSecondKeepBoth(t *testing.T) {
	dir := t.TempDir()
	crashLog := filepath.Join(dir, "crash.log")
	write(t, crashLog, StartMark(t0, "0.7.1")+"panic: one\n")
	a, _ := Collect(dir, crashLog, "", t0)
	b, _ := Collect(dir, crashLog, "", t0)
	if a == "" || b == "" || a == b {
		t.Fatalf("ids %q and %q", a, b)
	}
}

func TestRemoveAndReadRefuseWhatIsNotAReport(t *testing.T) {
	dir := t.TempDir()
	crashLog := filepath.Join(dir, "crash.log")
	write(t, crashLog, StartMark(t0, "0.7.1")+"panic: x\n")
	id, _ := Collect(dir, crashLog, "", t0)
	// An id is a name in one folder, never a path.
	write(t, filepath.Join(dir, "api.json"), "secret")
	for _, bad := range []string{"../api", `..\api`, "api", "", "20261216T100000Z/../../api"} {
		if _, err := Read(dir, bad); !errors.Is(err, ErrNotFound) {
			t.Errorf("Read(%q) = %v", bad, err)
		}
		if err := Remove(dir, bad); !errors.Is(err, ErrNotFound) {
			t.Errorf("Remove(%q) = %v", bad, err)
		}
	}
	if err := Remove(dir, id); err != nil {
		t.Fatal(err)
	}
	if err := Remove(dir, id); !errors.Is(err, ErrNotFound) {
		t.Errorf("second Remove = %v", err)
	}
	if _, err := os.Stat(filepath.Join(dir, "api.json")); err != nil {
		t.Errorf("api.json: %v", err)
	}
}

// Other users' names in the API's log lines stay out of a report; the log
// it started over from fills in what the current one lacks.
func TestAReportNamesNoUserAndReadsTheOlderLog(t *testing.T) {
	dir := t.TempDir()
	crashLog := filepath.Join(dir, "crash.log")
	coreLog := filepath.Join(dir, "core.log")
	write(t, crashLog, StartMark(t0.Add(-time.Hour), "0.7.2")+"panic: boom\n")
	write(t, coreLog+".1", "older line\n")
	write(t, coreLog, "2026/12/16 10:00:00 api: POST /v1/import by PC\\Boris Petrov\n"+
		"2026/12/16 10:00:01 api: PUT /v1/rdp refused to PC\\anna (not an administrator)\n")
	id, err := Collect(dir, crashLog, coreLog, t0)
	if err != nil {
		t.Fatal(err)
	}
	got, _ := Read(dir, id)
	for _, gone := range []string{"Boris", "anna"} {
		if strings.Contains(got.Text, gone) {
			t.Errorf("the report names %s:\n%s", gone, got.Text)
		}
	}
	for _, want := range []string{"older line", "by <user>", "refused to <user> (not an administrator)"} {
		if !strings.Contains(got.Text, want) {
			t.Errorf("report misses %q:\n%s", want, got.Text)
		}
	}
}

func TestStartOverKeepsOnlyThisRunsMark(t *testing.T) {
	dir := t.TempDir()
	crashLog := filepath.Join(dir, "crash.log")
	write(t, crashLog, StartMark(t0, "0.7.1")+"panic: old secret\n")
	if err := StartOver(crashLog, "1.0.0"); err != nil {
		t.Fatal(err)
	}
	data, _ := os.ReadFile(crashLog)
	if strings.Contains(string(data), "old secret") || !strings.Contains(string(data), startMark) ||
		!strings.Contains(string(data), "1.0.0") {
		t.Fatalf("crash.log after StartOver: %q", data)
	}
	if err := StartOver(filepath.Join(dir, "none.log"), "1.0.0"); err != nil {
		t.Fatalf("no log: %v", err)
	}
}
