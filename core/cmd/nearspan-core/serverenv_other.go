//go:build !linux || android

package main

import (
	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/servercli"
)

// ownAccessFile is the file the installed service gives the user this runs
// as.
func ownAccessFile() string { return access.OwnServiceFile() }

// serverEnv: server installs are Linux only; here the commands reach the
// installed service or a development core (`nearspan-core run --server`).
func serverEnv() servercli.Env { return servercli.Env{AccessFiles: tokenFiles("", "")} }
