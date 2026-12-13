// Command nearspan-core runs the client core.
//
//	nearspan-core run     --state DIR [--listen 127.0.0.1:47321] [--connect]
//	nearspan-core import  --state DIR --config FILE [--mesh-key-file FILE]
//	nearspan-core service install|uninstall|start|stop   (Windows, administrator)
//	nearspan-core mcp     [--allow-changes] [--state DIR]  (MCP server for AI agents on stdio)
//	nearspan-core version
//
// run serves the local API on loopback until Ctrl+C and writes a random
// bearer token to DIR/api.token. The Windows service runs the same core with
// its state in %ProgramData%\Nearspan\state, starts with the system,
// auto-connects and is restarted by Windows after a crash.
package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"log"
	"os"
	"os/signal"
	"runtime"
	"strings"
	"syscall"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/service"
	"github.com/ProAnima/nearspan/core/version"
)

func main() {
	if len(os.Args) < 2 {
		usage()
	}
	var err error
	switch os.Args[1] {
	case "run":
		err = run(os.Args[2:])
	case "import":
		err = importConfig(os.Args[2:])
	case "service":
		err = serviceCommand(os.Args[2:])
	case "mcp":
		err = runMCP(os.Args[2:])
	case "version", "--version":
		fmt.Println(version.Version)
		return
	default:
		usage()
	}
	if err != nil {
		log.Fatalf("nearspan-core: %v", err)
	}
}

func usage() {
	fmt.Fprintln(os.Stderr, "usage: nearspan-core run|import|service|mcp|version ...")
	os.Exit(2)
}

func platform() configgen.Platform {
	if runtime.GOOS == "android" {
		return configgen.Android
	}
	return configgen.Windows
}

func run(args []string) error {
	fs := flag.NewFlagSet("run", flag.ExitOnError)
	state := fs.String("state", "", "state directory")
	listen := fs.String("listen", "127.0.0.1:47321", "loopback address for the local API")
	connect := fs.Bool("connect", false, "connect immediately")
	_ = fs.Parse(args)
	if *state == "" {
		return errors.New("--state is required")
	}
	if err := os.MkdirAll(*state, 0o700); err != nil {
		return err
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	return serve(ctx, serveOptions{state: *state, listen: *listen, connect: *connect})
}

func importConfig(args []string) error {
	fs := flag.NewFlagSet("import", flag.ExitOnError)
	state := fs.String("state", "", "state directory")
	config := fs.String("config", "", "server config JSON (proanima.client-config/v1)")
	keyFile := fs.String("mesh-key-file", "", "file with a one-time Headscale pre-auth key")
	_ = fs.Parse(args)
	if *state == "" || *config == "" {
		return errors.New("--state and --config are required")
	}
	data, err := os.ReadFile(*config)
	if err != nil {
		return err
	}
	key := ""
	if *keyFile != "" {
		raw, err := os.ReadFile(*keyFile)
		if err != nil {
			return err
		}
		key = strings.TrimSpace(string(raw))
	}
	svc, err := service.New(service.Options{StateDir: *state, Platform: platform()})
	if err != nil {
		return err
	}
	if err := svc.ImportServerConfig(data, key); err != nil {
		return err
	}
	st := svc.Status()
	log.Printf("imported config for device %q with %d routes", st.Device.Name, len(st.Routes))
	return nil
}
