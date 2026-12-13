package main

import (
	"context"

	"github.com/ProAnima/nearspan/core/daemon"
)

// serveOptions configure one core instance (console or Windows service).
type serveOptions struct {
	state   string
	listen  string
	connect bool
	// afterToken runs once the API token file is written (the service makes
	// it readable for the signed-in user's UI).
	afterToken func(path string) error
	// systemShutdown: see daemon.Options.SystemShutdown.
	systemShutdown func() bool
}

// serve runs the core until ctx ends (see package daemon).
func serve(ctx context.Context, o serveOptions) error {
	return daemon.Run(ctx, daemon.Options{
		StateDir:       o.state,
		Listen:         o.listen,
		Platform:       platform(),
		Connect:        o.connect,
		AfterToken:     o.afterToken,
		SystemShutdown: o.systemShutdown,
	})
}
