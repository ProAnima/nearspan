// Package servercli is the command line of a server install (docs/server.md):
// join the private network, look at it, leave it, install an update and
// prepare a template. The commands ask the running service through its local
// API, as root: they change nothing themselves, but for a template, whose
// state is deleted with the service stopped.
//
// A script reads the exit code (see the Exit constants) and, with --json, one
// JSON object on standard output. What is said on the way goes to standard
// error. A key is never taken from the command line and never printed.
package servercli

import (
	"context"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"os"
	"strings"
	"time"
	"unicode"

	"github.com/ProAnima/nearspan/core/service"
	"github.com/ProAnima/nearspan/core/update"
)

// The exit codes, the same for every command.
const (
	ExitOK = 0
	// ExitError: the command failed; standard error says why.
	ExitError = 1
	// ExitUsage: the command line is wrong; nothing was done.
	ExitUsage = 2
	// ExitNotUp: this machine is in no private network, or its network is
	// not up (yet).
	ExitNotUp = 3
	// ExitNotRunning: the service does not run.
	ExitNotRunning = 4
)

// Env is what the commands use of the machine; tests give their own.
type Env struct {
	In       io.Reader
	Out, Err io.Writer
	// Terminal: a person types on In.
	Terminal bool
	// Secret reads a line from the terminal without showing it.
	Secret func(ctx context.Context) (string, error)
	// AccessFiles is where the service's access file is looked for.
	AccessFiles []string
	// StateDir is the server package's state folder and Systemctl runs
	// systemctl on its unit ("start", "stop"): only for prepare-template.
	StateDir  string
	Systemctl func(action string) error
	Getenv    func(string) string
	// Poll spaces the questions to the service while it works; ServiceWait
	// is how long it may take to start.
	Poll, ServiceWait time.Duration
}

type command struct {
	Env
	api *client
}

// commands by name, in the order the usage lists them.
var commands = []struct {
	name, about string
	run         func(*command, context.Context, []string) error
}{
	{"join", "join the private network with a connection key", (*command).join},
	{"status", "show the private network and this machine in it", (*command).status},
	{"leave", "leave the private network", (*command).leave},
	{"update", "install the new version, if there is one", (*command).update},
	{"prepare-template", "make this machine ready to be cloned", (*command).prepareTemplate},
}

// Is reports a command of this package.
func Is(name string) bool {
	for _, c := range commands {
		if c.name == name {
			return true
		}
	}
	return false
}

// Usage lists the commands.
func Usage(w io.Writer) {
	for _, c := range commands {
		fmt.Fprintf(w, "  %-17s %s\n", c.name, c.about)
	}
}

// Run runs a command and returns its exit code.
func Run(ctx context.Context, name string, args []string, env Env) int {
	if env.Poll == 0 {
		env.Poll = time.Second
	}
	if env.ServiceWait == 0 {
		env.ServiceWait = 30 * time.Second
	}
	if env.Getenv == nil {
		env.Getenv = os.Getenv
	}
	c := &command{Env: env, api: newClient(env.AccessFiles)}
	for _, cmd := range commands {
		if cmd.name == name {
			return c.exit(name, cmd.run(c, ctx, args))
		}
	}
	return c.exit(name, usagef("unknown command %q", name))
}

// usageError: the command line is wrong; shown: the flag package has said
// so already.
type usageError struct {
	text  string
	shown bool
}

func (e *usageError) Error() string { return e.text }

func usagef(format string, args ...any) error {
	return &usageError{text: fmt.Sprintf(format, args...)}
}

// notUpError: the command did what it could, the private network is not up.
type notUpError struct{ text string }

func (e *notUpError) Error() string { return e.text }

func (c *command) exit(name string, err error) int {
	var usage *usageError
	var notUp *notUpError
	switch {
	case err == nil:
		return ExitOK
	case errors.Is(err, flag.ErrHelp):
		return ExitOK
	case errors.As(err, &usage):
		if !usage.shown {
			fmt.Fprintf(c.Err, "nearspan-core %s: %s\n", name, usage.text)
		}
		return ExitUsage
	case errors.As(err, &notUp):
		if notUp.text != "" {
			fmt.Fprintf(c.Err, "nearspan-core %s: %s\n", name, notUp.text)
		}
		return ExitNotUp
	case errors.Is(err, errNotRunning):
		fmt.Fprintf(c.Err, "nearspan-core %s: %v (systemctl status nearspan-server)\n", name, err)
		return ExitNotRunning
	}
	fmt.Fprintf(c.Err, "nearspan-core %s: %s\n", name, plain(err.Error()))
	return ExitError
}

// flags makes a command's flag set; parse refuses anything after the flags.
func (c *command) flags(name, usage string) *flag.FlagSet {
	fs := flag.NewFlagSet(name, flag.ContinueOnError)
	fs.SetOutput(c.Err)
	fs.Usage = func() {
		fmt.Fprintf(c.Err, "usage: nearspan-core %s %s\n", name, usage)
		fs.PrintDefaults()
	}
	return fs
}

func parse(fs *flag.FlagSet, args []string) error {
	if err := fs.Parse(args); err != nil {
		if errors.Is(err, flag.ErrHelp) {
			return err
		}
		return &usageError{text: err.Error(), shown: true}
	}
	if fs.NArg() > 0 {
		// Never quoted: it may be a key.
		return usagef("unexpected argument after the options")
	}
	return nil
}

func (c *command) note(format string, args ...any) { fmt.Fprintf(c.Err, format+"\n", args...) }

func (c *command) printJSON(v any) error {
	enc := json.NewEncoder(c.Out)
	enc.SetIndent("", "  ")
	return enc.Encode(v)
}

// state is what the service says of itself and its network in one moment.
type state struct {
	status service.Status
	enroll service.EnrollmentInfo
	mesh   service.MeshInfo
}

func (c *command) state(ctx context.Context) (state, error) {
	var s state
	for _, part := range []struct {
		path string
		out  any
	}{{"/v1/status", &s.status}, {"/v1/enrollment", &s.enroll}, {"/v1/devices", &s.mesh}} {
		if err := c.api.get(ctx, part.path, part.out); err != nil {
			return state{}, err
		}
	}
	return s, nil
}

// waitService waits for the service to answer: at a first boot the command
// may run before it (cloud-init). A service that never comes: errNotRunning.
func (c *command) waitService(ctx context.Context) (state, error) {
	deadline := time.Now().Add(c.ServiceWait)
	said := false
	for {
		s, err := c.state(ctx)
		if err == nil || !errors.Is(err, errNotRunning) || time.Now().After(deadline) {
			return s, err
		}
		if !said {
			c.note("Waiting for the Nearspan service to start...")
			said = true
		}
		if err := sleep(ctx, c.Poll); err != nil {
			return s, err
		}
	}
}

func sleep(ctx context.Context, d time.Duration) error {
	t := time.NewTimer(d)
	defer t.Stop()
	select {
	case <-ctx.Done():
		return ctx.Err()
	case <-t.C:
		return nil
	}
}

// errNotServer: the commands that change something are for server installs.
// An ordinary install connects its VPN by itself after a restart: joining
// one from a script on a server is how a server gets cut off.
var errNotServer = errors.New("this is an ordinary Nearspan install, which can turn a VPN on by itself: use its app, " +
	"or install the nearspan-server package here instead (docs/server.md)")

// network names the private network this machine is in, "" for none.
func (s state) network() string {
	switch s.mesh.Network {
	case "relay":
		return s.enroll.PanelBase
	case "headscale", "tailscale":
		return s.mesh.ControlURL
	}
	return ""
}

func (s state) running() bool { return s.mesh.State == "Running" && len(s.addresses()) > 0 }

// addresses are this machine's in the private network.
func (s state) addresses() []string {
	for _, d := range s.mesh.Devices {
		if d.Self {
			return d.IPs
		}
	}
	return nil
}

// name is this machine's name in the private network.
func (s state) name() string {
	for _, d := range s.mesh.Devices {
		if d.Self && d.Name != "" {
			return d.Name
		}
	}
	return s.status.Device.Name
}

// condition puts the network's state in words.
func (s state) condition() string {
	switch {
	case s.status.MachineCopied:
		return "held down: this machine is a copy of another one"
	case s.network() == "":
		return "not joined"
	case s.enroll.Revoked:
		return "removed from the relay by its administrator"
	case s.running():
		return "running"
	case s.mesh.State == "NeedsLogin":
		return "waiting for a new key"
	case s.mesh.State == "NeedsMachineAuth":
		return "waiting for the network's administrator to approve this machine"
	}
	return "starting"
}

// Report is what status and join print with --json.
type Report struct {
	Version    string `json:"version"`
	ServerMode bool   `json:"server_mode"`
	// Joined: this machine is in a private network; Running: the network
	// is up on it.
	Joined  bool `json:"joined"`
	Running bool `json:"running"`
	// MachineCopied: the state came with a copy of another machine.
	MachineCopied bool          `json:"machine_copied"`
	Network       ReportNetwork `json:"network"`
	Name          string        `json:"name,omitempty"`
	Addresses     []string      `json:"addresses"`
	Devices       []ReportPeer  `json:"devices"`
	// Update is a version that is ready to install.
	Update string `json:"update,omitempty"`
}

// ReportNetwork is the private network this machine is in.
type ReportNetwork struct {
	Kind   string `json:"kind"`
	Server string `json:"server,omitempty"`
	State  string `json:"state"`
	Error  string `json:"error,omitempty"`
}

// ReportPeer is another machine of the network.
type ReportPeer struct {
	Name      string   `json:"name"`
	Addresses []string `json:"addresses"`
	OS        string   `json:"os,omitempty"`
	Online    bool     `json:"online"`
}

func (s state) report(up update.Status) Report {
	r := Report{
		Version: up.Current, ServerMode: s.status.ServerMode, MachineCopied: s.status.MachineCopied,
		Joined: s.network() != "" && !s.enroll.Revoked && !s.status.MachineCopied, Running: s.running(),
		Network: ReportNetwork{Kind: s.mesh.Network, Server: s.network(), State: s.condition(), Error: s.trouble()},
		Name:    s.name(), Addresses: s.addresses(), Devices: []ReportPeer{},
	}
	if r.Addresses == nil {
		r.Addresses = []string{}
	}
	for _, d := range s.mesh.Devices {
		if !d.Self {
			r.Devices = append(r.Devices, ReportPeer{Name: d.Name, Addresses: d.IPs, OS: d.OS, Online: d.Online})
		}
	}
	if up.State == update.StateReady {
		r.Update = up.Latest
	}
	return r
}

// trouble is what went wrong last, "" when nothing did.
func (s state) trouble() string {
	if s.running() {
		return ""
	}
	if s.status.MeshError != "" {
		return s.status.MeshError
	}
	return s.enroll.RefreshError
}

func (c *command) status(ctx context.Context, args []string) error {
	fs := c.flags("status", "[--json]")
	asJSON := fs.Bool("json", false, "print one JSON object")
	if err := parse(fs, args); err != nil {
		return err
	}
	s, err := c.state(ctx)
	if err != nil {
		return err
	}
	return c.show(ctx, s, *asJSON)
}

// show prints the state; a network that is not up is notUpError with no
// text: the state says it.
func (c *command) show(ctx context.Context, s state, asJSON bool) error {
	var up update.Status
	if err := c.api.get(ctx, "/v1/update", &up); err != nil {
		return err
	}
	r := s.report(up)
	if asJSON {
		if err := c.printJSON(r); err != nil {
			return err
		}
	} else {
		c.print(r)
	}
	if !r.Joined || !r.Running {
		return &notUpError{}
	}
	return nil
}

func (c *command) print(r Report) {
	mode := "ordinary install"
	if r.ServerMode {
		mode = "server: private network only, no VPN"
	}
	line := func(name, value string) {
		if value != "" {
			fmt.Fprintf(c.Out, "%-10s %s\n", name+":", plain(value))
		}
	}
	line("Nearspan", r.Version+" ("+mode+")")
	line("Network", strings.TrimSpace(r.Network.Kind+" "+r.Network.Server))
	line("State", r.Network.State)
	line("Error", r.Network.Error)
	if r.Joined {
		line("Name", r.Name)
		line("Address", strings.Join(r.Addresses, ", "))
	}
	if r.Update != "" {
		line("Update", r.Update+" is ready: nearspan-core update")
	}
	if len(r.Devices) > 0 {
		fmt.Fprintln(c.Out, "\nDevices:")
		for _, d := range r.Devices {
			online := "offline"
			if d.Online {
				online = "online"
			}
			address := ""
			if len(d.Addresses) > 0 {
				address = d.Addresses[0]
			}
			fmt.Fprintf(c.Out, "  %-16s %-8s %s\n", plain(address), online, plain(d.Name))
		}
	}
	if r.MachineCopied {
		fmt.Fprintln(c.Out, "\n"+copiedHelp)
	}
}

// plain takes the control characters out of text that came from the network
// (the name another machine gave itself, a server's error): on a terminal
// they are commands (sec-inj-log).
func plain(s string) string {
	return strings.Map(func(r rune) rune {
		if unicode.IsControl(r) {
			return '?'
		}
		return r
	}, s)
}

const copiedHelp = "This machine was copied from one that is in the private network. Give it a key of its own:\n" +
	"  nearspan-core join\n" +
	"If it is the same machine with new hardware, or restored from a backup:\n" +
	"  nearspan-core join --same-machine"
