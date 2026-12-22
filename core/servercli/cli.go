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
	"strings"
	"time"
	"unicode"

	"github.com/ProAnima/nearspan/core/preflight"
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
	// JoinFile is where the service looks for a key to join with by itself;
	// a template must not carry one.
	JoinFile string
	// Preflight says what on this machine gets in the private network's way.
	Preflight func() []preflight.Problem
	// Session is SSH_CONNECTION of the session the command runs in, "" for
	// none (SSHSession).
	Session func() string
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

// removed: the relay's administrator took this machine out, and it is in no
// network of its own since.
func (s state) removed() bool {
	return s.enroll.Revoked && s.mesh.Network != "headscale" && s.mesh.Network != "tailscale"
}

func (s state) running() bool { return s.mesh.State == "Running" && len(s.addresses()) > 0 }

// online: the network's server answers this machine.
func (s state) online() bool { return s.running() && s.mesh.Online }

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

// joinConditions put into words where joining with the key file stands.
var joinConditions = map[string]string{
	service.JoinWaiting: "joining with the key file",
	service.JoinHeld:    "not joined: the key file waits",
	service.JoinRefused: "not joined: the key in the key file was refused",
}

// condition puts the network's state in words.
func (s state) condition() string {
	switch {
	case s.status.MachineCopied:
		return "held down: this machine is a copy of another one"
	case s.network() == "" || s.removed():
		if j := s.enroll.Join; j != nil {
			return joinConditions[j.State]
		}
		if s.removed() {
			return "removed from the relay by its administrator"
		}
		return "not joined"
	case s.running() && !s.online():
		return "running, but the network's server does not answer"
	case s.running():
		return "running"
	case s.mesh.NeedsKey:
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
	// is up on it. Online: the network's server (the relay's Headscale)
	// answers this machine; without it only devices with a direct path stay
	// connected, and nothing new is learned of the others.
	Joined  bool `json:"joined"`
	Running bool `json:"running"`
	Online  bool `json:"online"`
	// MachineCopied: the state came with a copy of another machine.
	MachineCopied bool          `json:"machine_copied"`
	Network       ReportNetwork `json:"network"`
	Name          string        `json:"name,omitempty"`
	Addresses     []string      `json:"addresses"`
	Devices       []ReportPeer  `json:"devices"`
	// KeyFile is where joining with the key file stands, when there is one.
	KeyFile *service.JoinStatus `json:"key_file,omitempty"`
	// Warnings are what on this machine gets in the network's way.
	Warnings []preflight.Problem `json:"warnings"`
	// Update is a version that is ready to install.
	Update string `json:"update,omitempty"`
}

// ReportNetwork is the private network this machine is in.
type ReportNetwork struct {
	Kind   string `json:"kind"`
	Server string `json:"server,omitempty"`
	State  string `json:"state"`
	// Error is why the network is not up; RelayError why the relay did not
	// answer last. A network that is up stays up without the relay.
	Error      string `json:"error,omitempty"`
	RelayError string `json:"relay_error,omitempty"`
	// RelayAnswered is when the relay last answered since the service
	// started, absent when it has not (or there is no relay).
	RelayAnswered time.Time `json:"relay_answered,omitzero"`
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
		Joined: s.network() != "" && !s.removed() && !s.status.MachineCopied, Running: s.running(), Online: s.online(),
		Network: ReportNetwork{Kind: s.mesh.Network, Server: s.network(), State: s.condition(), Error: s.trouble(),
			RelayError: s.enroll.RefreshError, RelayAnswered: s.enroll.LastAnswer},
		Name: s.name(), Addresses: s.addresses(), Devices: []ReportPeer{},
		KeyFile: s.enroll.Join, Warnings: []preflight.Problem{},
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
	if j := s.enroll.Join; j != nil && j.Error != "" {
		return j.Error
	}
	if s.status.MeshError != "" {
		return s.status.MeshError
	}
	if s.mesh.SignInError != "" {
		if s.mesh.NeedsKey {
			return "the private network's server refused this machine: " + s.mesh.SignInError
		}
		return "cannot sign in to the private network: " + s.mesh.SignInError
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
	if c.Preflight != nil {
		r.Warnings = append(r.Warnings, c.Preflight()...)
	}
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
	if r.KeyFile != nil && !r.KeyFile.Next.IsZero() {
		line("Next try", r.KeyFile.Next.Local().Format(time.DateTime))
	}
	if r.Joined {
		line("Name", r.Name)
		line("Address", strings.Join(r.Addresses, ", "))
	}
	if r.Joined && r.Network.Kind == "relay" {
		answered := "no answer since the service started"
		if !r.Network.RelayAnswered.IsZero() {
			answered = "answered " + r.Network.RelayAnswered.Local().Format(time.DateTime)
		}
		if r.Network.RelayError != "" && r.Network.RelayError != r.Network.Error {
			answered += "; now: " + r.Network.RelayError
		}
		line("Relay", answered)
	}
	for _, w := range r.Warnings {
		line("Warning", w.Text)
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
	} else if r.Running {
		// A server with a server key opens no connection itself: that it
		// sees nobody is how it should be.
		fmt.Fprintln(c.Out, "\nThis machine sees no other devices; those that may reach it see it.")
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
