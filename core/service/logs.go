package service

import (
	"bytes"
	"io"
	"os"
	"path/filepath"

	"github.com/ProAnima/nearspan/core/crashreport"
)

// Logs returns the last lines of the core log and the sing-box log, for the
// app's Diagnostics screen (on a phone there is no other way to read them).
func (s *Service) Logs(lines int) string {
	if lines <= 0 || lines > 2000 {
		lines = 400
	}
	var b bytes.Buffer
	if data := head(filepath.Join(s.opts.StateDir, stallLog), stallShown); len(data) > 0 {
		b.WriteString("== " + stallLog + " ==\n")
		b.Write(data)
		b.WriteString("\n")
	}
	for _, name := range []string{"crash.log", "core.log", "sing-box.log"} {
		b.WriteString("== " + name + " ==\n")
		b.Write(tail(filepath.Join(s.opts.StateDir, name), lines))
		b.WriteString("\n")
	}
	return b.String()
}

// CrashReports are the crashes of the core the app has not asked about yet,
// the oldest first.
func (s *Service) CrashReports() []crashreport.Report {
	out := crashreport.List(s.opts.StateDir)
	if out == nil {
		out = []crashreport.Report{}
	}
	return out
}

// CrashReport gives one report with its text (raw: the app cleans it).
func (s *Service) CrashReport(id string) (crashreport.Report, error) {
	return crashreport.Read(s.opts.StateDir, id)
}

// RemoveCrashReport deletes a report once it was sent or declined.
func (s *Service) RemoveCrashReport(id string) error {
	err := crashreport.Remove(s.opts.StateDir, id)
	s.noteCrashReports()
	return err
}

// noteCrashReports reads the reports' folder for Status.
func (s *Service) noteCrashReports() {
	list := crashreport.List(s.opts.StateDir)
	newest := ""
	if len(list) > 0 {
		newest = list[len(list)-1].ID
	}
	s.crashReports.Store(int32(len(list)))
	s.crashNewest.Store(newest)
}

// stallShown is how much of stallLog Logs shows: the state it begins with and
// the first stacks.
const stallShown = 16 << 10

// head reads the whole lines among the first n bytes of path; nothing when
// there is no such file.
func head(path string, n int64) []byte {
	f, err := os.Open(path)
	if err != nil {
		return nil
	}
	defer f.Close()
	data, _ := io.ReadAll(io.LimitReader(f, n))
	return data[:bytes.LastIndexByte(data, '\n')+1]
}

// tail reads at most the last 256 KB of path and keeps the last n lines.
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
