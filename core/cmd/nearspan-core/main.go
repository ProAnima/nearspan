// Command nearspan-core runs the client core.
//
//	nearspan-core run     --state DIR [--listen 127.0.0.1:47321] [--connect]
//	nearspan-core import  --state DIR --config FILE [--mesh-key-file FILE]
//	nearspan-core service install|uninstall|start|stop   (Windows, administrator; Linux, root)
//	nearspan-core join|status|leave|update|prepare-template   (a server install, root: package servercli)
//	nearspan-core mcp     [--allow-changes] [--state DIR]  (MCP server for AI agents on stdio)
//	nearspan-core version
//
// run serves the local API on loopback until Ctrl+C: on 127.0.0.1:47321, or
// on a free port when that one is taken. It writes the port and a random
// bearer token to DIR/api.json, readable by its owner only. The Windows
// service runs the same core with its state in %ProgramData%\Nearspan\state,
// starts with the system, auto-connects and is restarted by Windows after a
// crash; it gives every signed-in user a token of their own, in
// %ProgramData%\Nearspan\access\<SID>.json (package access). The Linux
// service (systemd, nearspan.service) does the same with its state in
// /var/lib/nearspan/state and the users' files in
// /run/nearspan/access/<uid>.json (docs/linux.md). A server install
// (nearspan-server.service, docs/server.md) runs the private network only
// and is managed with the commands above.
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
	"github.com/ProAnima/nearspan/core/servercli"
	"github.com/ProAnima/nearspan/core/service"
	"github.com/ProAnima/nearspan/core/version"
)

func main() {
	if len(os.Args) < 2 {
		usage()
	}
	if servercli.Is(os.Args[1]) {
		os.Exit(serverCommand(os.Args[1], os.Args[2:]))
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
	fmt.Fprintln(os.Stderr, "\nOn a server (the nearspan-server package), as root:")
	servercli.Usage(os.Stderr)
	fmt.Fprintln(os.Stderr, "\nnearspan-core COMMAND --help lists a command's options.")
	os.Exit(2)
}

// serverCommand runs one of the server's commands and returns its exit code.
func serverCommand(name string, args []string) int {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	env := serverEnv()
	env.In, env.Out, env.Err = os.Stdin, os.Stdout, os.Stderr
	env.Terminal, env.Session = servercli.IsTerminal(os.Stdin), servercli.SSHSession
	env.Secret = func(ctx context.Context) (string, error) { return servercli.ReadSecret(ctx, os.Stdin) }
	return servercli.Run(ctx, name, args, env)
}

func platform() configgen.Platform {
	switch runtime.GOOS {
	case "android":
		return configgen.Android
	case "linux":
		return configgen.Linux
	}
	return configgen.Windows
}

func run(args []string) error {
	fs := flag.NewFlagSet("run", flag.ExitOnError)
	state := fs.String("state", "", "state directory")
	listen := fs.String("listen", defaultListen, "loopback address the local API tries first (a free port when it is taken)")
	connect := fs.Bool("connect", false, "connect immediately")
	server := fs.Bool("server", false, "make the state directory a server's for good: the private network only, no VPN (docs/server.md)")
	_ = fs.Parse(args)
	if *state == "" {
		return errors.New("--state is required")
	}
	if err := os.MkdirAll(*state, 0o700); err != nil {
		return err
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	return serve(ctx, serveOptions{state: *state, listen: *listen, connect: *connect, server: *server})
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
