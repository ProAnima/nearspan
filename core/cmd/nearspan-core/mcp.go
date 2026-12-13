package main

import (
	"context"
	"errors"
	"flag"
	"log"
	"os"
	"os/signal"
	"path/filepath"
	"runtime"
	"strconv"
	"syscall"

	"github.com/ProAnima/nearspan/core/mcp"
	"github.com/ProAnima/nearspan/core/version"
)

// runMCP serves the MCP server on stdin/stdout for an AI agent: it looks at
// and tunes the running core through its local API (see package mcp and
// docs/mcp.md). Logs go to stderr; stdout carries the protocol only.
//
//	nearspan-core mcp [--allow-changes] [--state DIR | --token-file FILE] [--api 127.0.0.1:47321]
func runMCP(args []string) error {
	fs := flag.NewFlagSet("mcp", flag.ExitOnError)
	allow := fs.Bool("allow-changes", false,
		"also offer the tools that change settings (pin a route, exception rules, rule sets); off: read only")
	state := fs.String("state", "", "the core's state directory (holds api.token); default: the installed service's")
	tokenFile := fs.String("token-file", "", "the core's API token file (instead of --state)")
	api := fs.String("api", "", "the core's local API address (loopback); default 127.0.0.1:47321")
	_ = fs.Parse(args)

	addr := *api
	if addr == "" {
		port := 47321
		if p, err := strconv.Atoi(os.Getenv("NEARSPAN_CORE_PORT")); err == nil && p > 0 && p < 65536 {
			port = p
		}
		addr = "127.0.0.1:" + strconv.Itoa(port)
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
	logger.Printf("serving MCP on stdio (%s), core at %s", mode, addr)
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	// Serve returns on a signal even while it waits for stdin.
	if err := server.Serve(ctx, os.Stdin, os.Stdout); err != nil && !errors.Is(err, context.Canceled) {
		return err
	}
	logger.Print("stopped")
	return nil
}

// tokenFiles is where the core's API token is looked for, in order: the
// flags, NEARSPAN_STATE (as the app reads it), then the installed service's
// state and a development core's (`nearspan-core run`), like the app.
func tokenFiles(file, state string) []string {
	if file != "" {
		return []string{file}
	}
	if state == "" {
		state = os.Getenv("NEARSPAN_STATE")
	}
	if state != "" {
		return []string{filepath.Join(state, "api.token")}
	}
	var files []string
	if runtime.GOOS == "windows" {
		files = append(files, filepath.Join(programData(), "Nearspan", "state", "api.token"))
	}
	dev := os.Getenv("LOCALAPPDATA")
	if dev == "" {
		dev = os.Getenv("HOME")
	}
	if dev == "" {
		dev = "."
	}
	return append(files, filepath.Join(dev, "Nearspan", "state", "api.token"))
}

func programData() string {
	if base := os.Getenv("ProgramData"); base != "" {
		return base
	}
	return `C:\ProgramData`
}
