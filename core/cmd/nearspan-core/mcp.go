package main

import (
	"context"
	"errors"
	"flag"
	"log"
	"os"
	"os/signal"
	"path/filepath"
	"strconv"
	"syscall"

	"github.com/ProAnima/nearspan/core/access"
	"github.com/ProAnima/nearspan/core/mcp"
	"github.com/ProAnima/nearspan/core/version"
)

// runMCP serves the MCP server on stdin/stdout for an AI agent: it looks at
// and tunes the running core through its local API (see package mcp and
// docs/mcp.md). Logs go to stderr; stdout carries the protocol only.
//
//	nearspan-core mcp [--allow-changes] [--state DIR | --token-file FILE] [--api 127.0.0.1:PORT]
func runMCP(args []string) error {
	fs := flag.NewFlagSet("mcp", flag.ExitOnError)
	allow := fs.Bool("allow-changes", false,
		"also offer the tools that change settings (pin a route, exception rules, rule sets); off: read only")
	state := fs.String("state", "", "a core's state directory (holds api.json); default: your own access file of the "+
		"installed service, then a development core's")
	tokenFile := fs.String("token-file", "", "the core's access file, api.json or an older api.token (instead of --state)")
	api := fs.String("api", "", "the core's local API address (loopback); default: 127.0.0.1 on the port the access file names")
	_ = fs.Parse(args)

	addr := *api
	if addr == "" {
		if p, err := strconv.Atoi(os.Getenv("NEARSPAN_CORE_PORT")); err == nil && p > 0 && p < 65536 {
			addr = "127.0.0.1:" + strconv.Itoa(p)
		}
	}
	client, err := mcp.NewClient(addr, tokenFiles(*tokenFile, *state)...)
	if err != nil {
		return err
	}
	logger := log.New(os.Stderr, "nearspan-mcp: ", log.LstdFlags)
	server := mcp.New(mcp.Options{API: client, AllowChanges: *allow, Version: version.Version, Log: logger})
	mode := "read only"
	if *allow {
		mode = "changes allowed"
	}
	where := addr
	if where == "" {
		where = "the port of its access file"
	}
	logger.Printf("serving MCP on stdio (%s), core at %s", mode, where)
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	// Serve returns on a signal even while it waits for stdin.
	if err := server.Serve(ctx, os.Stdin, os.Stdout); err != nil && !errors.Is(err, context.Canceled) {
		return err
	}
	logger.Print("stopped")
	return nil
}

// tokenFiles is where the core's access file (its port and token) is
// looked for, in order: the flags, NEARSPAN_STATE (as the app reads it),
// then the file the installed Windows service gives the user this runs as,
// and a development core's (`nearspan-core run`), like the app. A state
// folder of a core up to 0.5 holds api.token.
func tokenFiles(file, state string) []string {
	if file != "" {
		return []string{file}
	}
	if state == "" {
		state = os.Getenv("NEARSPAN_STATE")
	}
	if state != "" {
		return []string{filepath.Join(state, access.FileName), filepath.Join(state, access.LegacyTokenFile)}
	}
	var files []string
	if own := access.OwnServiceFile(); own != "" {
		files = append(files, own)
	}
	dev := os.Getenv("LOCALAPPDATA")
	if dev == "" {
		dev = os.Getenv("HOME")
	}
	if dev == "" {
		dev = "."
	}
	return append(files, filepath.Join(dev, "Nearspan", "state", access.FileName))
}
