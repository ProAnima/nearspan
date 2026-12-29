package main

import (
	"context"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/daemon"
)

// serveOptions configure one core instance (console or Windows service).
type serveOptions struct {
	state   string
	listen  string
	connect bool
	// access: see daemon.Options.Access (the service: a file per user).
	access func(port int) (access.Authorizer, func(), error)
	// systemShutdown: see daemon.Options.SystemShutdown.
	systemShutdown func() bool
	// readyFile: see daemon.Options.ReadyFile.
	readyFile string
	// startedAgain: see daemon.Options.StartedAgain.
	startedAgain bool
	// server: see daemon.Options.Server.
	server bool
	// joinFile: see daemon.Options.JoinFile.
	joinFile string
	// setupDir: see daemon.Options.SetupDir.
	setupDir string
}

// defaultListen is where the local API listens unless that port is taken
// (then on a free one; clients find it in the access file).
const defaultListen = "127.0.0.1:47321"

// serve runs the core until ctx ends (see package daemon).
func serve(ctx context.Context, o serveOptions) error {
	return daemon.Run(ctx, daemon.Options{
		StateDir:       o.state,
		Listen:         o.listen,
		Platform:       platform(),
		Connect:        o.connect,
		Access:         o.access,
		SystemShutdown: o.systemShutdown,
		ReadyFile:      o.readyFile,
		StartedAgain:   o.startedAgain,
		Server:         o.server,
		JoinFile:       o.joinFile,
		SetupDir:       o.setupDir,
	})
}
