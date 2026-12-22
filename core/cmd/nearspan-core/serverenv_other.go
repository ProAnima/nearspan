//go:build !linux || android

package main

import "github.com/ProAnima/nearspan/core/servercli"

// serverEnv: server installs are Linux only; here the commands reach the
// installed service or a development core (`nearspan-core run --server`).
func serverEnv() servercli.Env { return servercli.Env{AccessFiles: tokenFiles("", "")} }
