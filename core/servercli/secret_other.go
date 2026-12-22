//go:build !linux || android

package servercli

import (
	"context"
	"errors"
	"os"
)

// SSHSession: Linux only.
func SSHSession() string { return "" }

// IsTerminal: the server install is for Linux; elsewhere the key comes from
// a file or standard input.
func IsTerminal(*os.File) bool { return false }

// ReadSecret: Linux only.
func ReadSecret(context.Context, *os.File) (string, error) {
	return "", errors.New("give the key with --key-file")
}
