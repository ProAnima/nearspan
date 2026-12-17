// Package crashreport keeps the crashes of the core until the app has asked
// about them (ProAnima Brand, rules stat-crash and fb-crash).
//
// The runtime writes the output of a crash (an unrecovered panic in any
// goroutine, a fatal error) to the crash log (daemon.keepCrashes), after a
// line that marks each start of the core. A start that finds text after the
// last mark knows the run before it crashed: Collect moves that text, with
// the end of the core log before it, into a report of its own in Dir. The
// app lists the reports, shows one to the person cleaned of names and
// addresses, sends it through ProAnima Hub or not, and removes it.
//
// A report holds the raw log: it stays in the state folder, which only the
// core's own account and administrators may read (Windows), or in the app's
// private files (phones). The app cleans it before anyone sees or sends it.
package crashreport

import (
	"bytes"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"time"
)

// Dir is the folder of the reports in the state directory.
const Dir = "crash-reports"

// maxKept reports are kept; a crash that comes back on every start must
// not fill the disk. The oldest go first.
const maxKept = 5

// logLines of the core log go with a report: what the core did before it
// crashed.
const logLines = 300

// startMark opens each run's part of the crash log.
const startMark = "== core started "

// idFormat names a report by the time it was found, in UTC.
const idFormat = "20060102T150405Z"

var idPattern = regexp.MustCompile(`^[0-9]{8}T[0-9]{6}Z(-[0-9]{1,2})?$`)

// ErrNotFound: no report has this id (or the id is not one).
var ErrNotFound = errors.New("no such crash report")

// Report is one crash as the app lists it.
type Report struct {
	ID string `json:"id"`
	// Time is when the crash was found: the start after it.
	Time time.Time `json:"time"`
	// Text is the report itself; only Read fills it in.
	Text string `json:"text,omitempty"`
}

// StartMark is the line keepCrashes writes before a run's crash output.
func StartMark(now time.Time, version string) string {
	return fmt.Sprintf("\n%s%s %s ==\n", startMark, now.Format(time.RFC3339), version)
}

// StartOver empties the crash log, which the runtime keeps open to write a
// crash to (it is cut, not removed), and marks this run's part again. No
// log: nothing to do.
func StartOver(crashLog, version string) error {
	if err := os.Truncate(crashLog, 0); errors.Is(err, os.ErrNotExist) {
		return nil
	} else if err != nil {
		return err
	}
	f, err := os.OpenFile(crashLog, os.O_WRONLY|os.O_APPEND, 0)
	if err != nil {
		return err
	}
	defer f.Close()
	_, err = io.WriteString(f, StartMark(time.Now(), version))
	return err
}

// accountName is a user's name in the core's own log lines (the API's
// "by PC\name", "refused to PC\name"): another user's name, on a computer
// several people use, is not the reporter's to send.
var accountName = regexp.MustCompile(`(?m)( api: [^\n]*? (?:by|refused to) )[^\n]+?( \(not an administrator\))?$`)

// Collect looks for a crash of the last run in crashLog: text after the last
// start mark. If there is one, it becomes a report in stateDir/Dir with the
// last lines of coreLog, and its id is returned; otherwise "". The crash log
// itself is left as it is: the next start mark closes that run.
func Collect(stateDir, crashLog, coreLog string, now time.Time) (string, error) {
	data, err := os.ReadFile(crashLog)
	if errors.Is(err, os.ErrNotExist) {
		return "", nil
	}
	if err != nil {
		return "", err
	}
	at := bytes.LastIndex(data, []byte(startMark))
	if at < 0 {
		return "", nil
	}
	mark := data[at:]
	end := bytes.IndexByte(mark, '\n')
	if end < 0 {
		return "", nil // the mark of a run that wrote nothing more
	}
	started := strings.TrimSuffix(strings.TrimSpace(string(mark[len(startMark):end])), "==")
	crash := bytes.TrimSpace(mark[end+1:])
	if len(crash) == 0 {
		return "", nil
	}
	dir := filepath.Join(stateDir, Dir)
	if err := os.MkdirAll(dir, 0o700); err != nil {
		return "", err
	}
	id := now.UTC().Format(idFormat)
	for n := 1; exists(filepath.Join(dir, id+".txt")); n++ {
		if n > 99 {
			return "", errors.New("crash reports: no free name")
		}
		id = fmt.Sprintf("%s-%d", now.UTC().Format(idFormat), n)
	}
	var b bytes.Buffer
	fmt.Fprintf(&b, "Nearspan core crashed. The run started %s; the crash was found at the next start, %s.\n\n",
		strings.TrimSpace(started), now.UTC().Format(time.RFC3339))
	b.WriteString("== crash ==\n")
	b.Write(crash)
	b.WriteString("\n\n== core.log, the last lines ==\n")
	b.Write(accountName.ReplaceAll(lastLines(coreLog, logLines), []byte("${1}<user>${2}")))
	if err := os.WriteFile(filepath.Join(dir, id+".txt"), b.Bytes(), 0o600); err != nil {
		return "", err
	}
	prune(dir)
	return id, nil
}

// List gives the reports in stateDir, the oldest first.
func List(stateDir string) []Report {
	entries, err := os.ReadDir(filepath.Join(stateDir, Dir))
	if err != nil {
		return nil
	}
	var out []Report
	for _, e := range entries {
		id, ok := strings.CutSuffix(e.Name(), ".txt")
		if !ok || e.IsDir() || !idPattern.MatchString(id) {
			continue
		}
		t, err := time.Parse(idFormat, id[:len(idFormat)])
		if err != nil {
			continue
		}
		out = append(out, Report{ID: id, Time: t})
	}
	sort.Slice(out, func(i, j int) bool { return out[i].ID < out[j].ID })
	return out
}

// Count is how many reports wait.
func Count(stateDir string) int { return len(List(stateDir)) }

// Read gives one report with its text.
func Read(stateDir, id string) (Report, error) {
	if !idPattern.MatchString(id) {
		return Report{}, ErrNotFound
	}
	for _, r := range List(stateDir) {
		if r.ID != id {
			continue
		}
		data, err := os.ReadFile(filepath.Join(stateDir, Dir, id+".txt"))
		if errors.Is(err, os.ErrNotExist) {
			return Report{}, ErrNotFound
		}
		if err != nil {
			return Report{}, err
		}
		r.Text = string(data)
		return r, nil
	}
	return Report{}, ErrNotFound
}

// Remove deletes one report: sent, or the person did not want it sent.
func Remove(stateDir, id string) error {
	if !idPattern.MatchString(id) {
		return ErrNotFound
	}
	err := os.Remove(filepath.Join(stateDir, Dir, id+".txt"))
	if errors.Is(err, os.ErrNotExist) {
		return ErrNotFound
	}
	return err
}

// RemoveAll deletes every report (the person deleted their data).
func RemoveAll(stateDir string) error {
	return os.RemoveAll(filepath.Join(stateDir, Dir))
}

// prune keeps the newest maxKept reports.
func prune(dir string) {
	reports := List(filepath.Dir(dir))
	for len(reports) > maxKept {
		_ = os.Remove(filepath.Join(dir, reports[0].ID+".txt"))
		reports = reports[1:]
	}
}

func exists(path string) bool {
	_, err := os.Stat(path)
	return err == nil
}

// tail reads at most the last 256 KB of path and keeps the last n lines.
// lastLines is the last n lines of a log, from the one it started over from
// (path.1) as well when the log itself is shorter: a run whose log passed
// its size limit has it in path.1.
func lastLines(path string, n int) []byte {
	cur := tail(path, n)
	got := bytes.Count(cur, []byte("\n"))
	if _, err := os.Stat(path); err != nil || got >= n {
		return cur
	}
	prev, err := os.ReadFile(path + ".1")
	if err != nil || len(prev) == 0 {
		return cur
	}
	if len(bytes.TrimSpace(cur)) == 0 {
		return tail(path+".1", n)
	}
	return append(tail(path+".1", n-got), cur...)
}

func tail(path string, n int) []byte {
	f, err := os.Open(path)
	if err != nil {
		return []byte("(" + err.Error() + ")\n")
	}
	defer f.Close()
	const window = 256 << 10
	if info, err := f.Stat(); err == nil && info.Size() > window {
		_, _ = f.Seek(info.Size()-window, io.SeekStart)
	}
	data, _ := io.ReadAll(f)
	lines := bytes.Split(bytes.TrimRight(data, "\n"), []byte("\n"))
	if len(lines) > n {
		lines = lines[len(lines)-n:]
	}
	return append(bytes.Join(lines, []byte("\n")), '\n')
}
