package service

import (
	"bytes"
	"io"
	"os"
	"path/filepath"
)

// Logs returns the last lines of the core log and the sing-box log, for the
// app's Diagnostics screen (on a phone there is no other way to read them).
func (s *Service) Logs(lines int) string {
	if lines <= 0 || lines > 2000 {
		lines = 400
	}
	var b bytes.Buffer
	for _, name := range []string{"crash.log", "core.log", "sing-box.log"} {
		b.WriteString("== " + name + " ==\n")
		b.Write(tail(filepath.Join(s.opts.StateDir, name), lines))
		b.WriteString("\n")
	}
	return b.String()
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
