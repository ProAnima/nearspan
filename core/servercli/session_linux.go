//go:build linux && !android

package servercli

import (
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

// SSHSession is SSH_CONNECTION of the session this command runs in. sudo and
// `su -` take it out of the environment, so it is looked for in the
// processes above this one as well: the shell the session began with has it.
func SSHSession() string {
	if own := os.Getenv(sshConnection); own != "" {
		return own
	}
	return sessionAbove("/proc", os.Getppid())
}

const sshConnection = "SSH_CONNECTION"

// sessionAbove looks in process pid and its parents.
func sessionAbove(proc string, pid int) string {
	for range 64 {
		if pid <= 1 {
			return ""
		}
		dir := filepath.Join(proc, strconv.Itoa(pid))
		// What cannot be read (another user's process) says nothing.
		env, _ := os.ReadFile(filepath.Join(dir, "environ"))
		for _, v := range strings.Split(string(env), "\x00") {
			if value, ok := strings.CutPrefix(v, sshConnection+"="); ok && value != "" {
				return value
			}
		}
		// "pid (name) state ppid ...": the name may hold spaces and brackets.
		stat, err := os.ReadFile(filepath.Join(dir, "stat"))
		if err != nil {
			return ""
		}
		fields := strings.Fields(string(stat[strings.LastIndexByte(string(stat), ')')+1:]))
		if len(fields) < 2 {
			return ""
		}
		if pid, err = strconv.Atoi(fields[1]); err != nil {
			return ""
		}
	}
	return ""
}
