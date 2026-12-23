package servercli

import (
	"bufio"
	"context"
	"errors"
	"flag"
	"fmt"
	"io"
	"net/http"
	"os"
	"runtime"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/joinkey"
	"github.com/ProAnima/nearspan/core/panel"
)

// enrollLimit is a little longer than the service gives an enrollment.
const enrollLimit = 95 * time.Second

func (c *command) join(ctx context.Context, args []string) error {
	fs := c.flags("join", "[--server ADDRESS] [--key-file FILE] [options]")
	server := fs.String("server", "", "the relay's `address`, as its panel shows it (not needed when the key comes as a link)")
	keyFile := fs.String("key-file", "", "read the connection key or link from this `file` (\"-\" or nothing: from standard input)")
	name := fs.String("name", "", "this machine's `name` in the relay's panel (default: its host name)")
	headscale := fs.String("headscale", "", "join your own Headscale at this `URL` instead of a relay; the key is its pre-auth key")
	force := fs.Bool("force", false, "join although something on this machine is in the network's way (it says what)")
	same := fs.Bool("same-machine", false, "this is the machine that joined, not a copy of it: bring its network back")
	wait := fs.Duration("wait", time.Minute, "how long to wait for the network to come up")
	asJSON := fs.Bool("json", false, "print one JSON object")
	var via list
	fs.Var(&via, "via", "an ingress `address` (host:port) to reach a blocked relay through; may be repeated")
	if err := parse(fs, args); err != nil {
		var usage *usageError
		if errors.As(err, &usage) && !usage.shown {
			return usagef("a key is not taken from the command line, where every user of the machine can see it: " +
				"run the command without it and paste the key when asked, or use --key-file")
		}
		return err
	}
	switch {
	case *headscale != "" && (*server != "" || *name != "" || len(via) > 0):
		return usagef("--headscale takes no --server, --name or --via")
	case *same && (*headscale != "" || *server != "" || *keyFile != "" || *name != "" || len(via) > 0):
		return usagef("--same-machine takes no key and no server")
	}
	s, err := c.waitService(ctx)
	if err != nil {
		return err
	}
	if !s.status.ServerMode {
		return errNotServer
	}
	switch {
	case *same:
		if !s.status.MachineCopied {
			c.note("This machine is not held as a copy: nothing to confirm.")
			return c.show(ctx, s, *asJSON)
		}
		if err := c.api.call(ctx, quick, http.MethodPost, "/v1/machine/confirm", nil, nil); err != nil {
			return err
		}
	case *headscale != "":
		err = c.joinHeadscale(ctx, s, *headscale, *keyFile, *force)
	default:
		err = c.joinRelay(ctx, s, *server, *keyFile, *name, via, *force)
	}
	if err != nil {
		return err
	}
	return c.waitNetwork(ctx, *wait, *asJSON)
}

// member says whether this machine is in the network at address already, so
// a script may run join again: the key is then not even read. Another
// network is an error, and so is any while none is named.
func (s state) member(address string) (bool, error) {
	in := s.network()
	if in == "" || s.removed() || s.status.MachineCopied {
		return false, nil
	}
	if address != "" && !strings.EqualFold(strings.TrimRight(address, "/"), strings.TrimRight(in, "/")) {
		return false, fmt.Errorf("this machine is in the private network of %s already; leave it first: nearspan-core leave", in)
	}
	// The network wants a new key (the old one expired, or the machine was
	// removed there): that is what the key is for.
	return !s.mesh.NeedsKey, nil
}

// checkMachine says what on this machine gets in the network's way before
// the key is asked for, and stops there when the network would not work.
func (c *command) checkMachine(force bool) error {
	if c.Preflight == nil {
		return nil
	}
	var blocks []string
	for _, p := range c.Preflight() {
		if p.Blocks && !force {
			blocks = append(blocks, p.Text)
			continue
		}
		c.note("Warning: %s.", p.Text)
	}
	if len(blocks) > 0 {
		return fmt.Errorf("not joined, and the key was not used: %s (or add --force)", strings.Join(blocks, "; "))
	}
	return nil
}

func (c *command) joinRelay(ctx context.Context, s state, server, keyFile, name string, via []string, force bool) error {
	if server != "" {
		base, err := panel.NormalizeBase(server)
		if err != nil {
			return usagef("%v", err)
		}
		server = base
	}
	extra, err := joinkey.CheckVia(via)
	if err != nil {
		return usagef("%v", err)
	}
	if server != "" || s.network() != "" {
		in, err := s.member(server)
		if err != nil {
			return err
		}
		if in {
			c.note("This machine is in the private network already; the key was not used.")
			return nil
		}
	}
	if err := c.checkMachine(force); err != nil {
		return err
	}
	text, err := c.readKey(ctx, keyFile, "Connection key or link: ")
	if err != nil {
		return err
	}
	key, err := joinkey.Parse(text)
	if err != nil {
		return err
	}
	switch {
	case server == "" && key.Server == "":
		return usagef("the relay's address is missing: add --server ADDRESS, or give the whole link from the relay's panel")
	case server == "":
		server = key.Server
	case key.Server != "" && key.Server != server:
		return usagef("the link is for %s, not for %s", key.Server, server)
	}
	if _, err := s.member(server); err != nil {
		return err
	}
	c.note("Joining %s ...", server)
	body := map[string]any{"server": server, "code": key.Code, "name": name, "via": append(key.Via, extra...)}
	return enrollError(c.api.call(ctx, enrollLimit, http.MethodPost, "/v1/enroll", body, nil))
}

// enrollError says what to do about a relay's refusal.
func enrollError(err error) error {
	var r *refusal
	if !errors.As(err, &r) {
		return err
	}
	switch r.code {
	case "invalid_code":
		return errors.New("the relay did not accept the key: it is wrong, used already or expired (a device's key works once, for 10 minutes)")
	case "server_key_spent":
		return errors.New("the server key has expired, was revoked or has been used by as many machines as it allows: make a new one in the relay's panel")
	case "mesh_rules_external":
		return errors.New("the relay takes no servers yet: its panel does not manage the access rules of the private network (docs/client-api.md of Nearspan Relay, Servers)")
	case "server_name_shared":
		return errors.New("another user of the relay has the same name in its private network: its administrator has to rename one of them")
	case "device_limit":
		return errors.New("the relay's user has as many devices as the relay allows: remove one in the panel, or add this machine to another user")
	case "inactive":
		return errors.New("the relay's user is switched off or has expired")
	case "rate_limited":
		return errors.New("the relay has had too many attempts: wait a few minutes")
	case "panel_unavailable":
		return fmt.Errorf("the relay cannot be reached from this machine: %w", err)
	}
	return err
}

func (c *command) joinHeadscale(ctx context.Context, s state, url, keyFile string, force bool) error {
	if !strings.HasPrefix(url, "https://") {
		return usagef("--headscale needs an https:// address")
	}
	in, err := s.member(url)
	if err != nil {
		return err
	}
	if in {
		c.note("This machine is in the private network already; the key was not used.")
		return nil
	}
	if err := c.checkMachine(force); err != nil {
		return err
	}
	key, err := c.readKey(ctx, keyFile, "Pre-auth key: ")
	if err != nil {
		return err
	}
	if key = strings.TrimSpace(key); key == "" || strings.ContainsAny(key, " \t\r\n") {
		return errors.New("this is not a Headscale pre-auth key")
	}
	c.note("Joining %s ...", url)
	body := map[string]string{"kind": "headscale", "control_url": url, "auth_key": key}
	return c.api.call(ctx, enrollLimit, http.MethodPut, "/v1/network", body, nil)
}

// waitNetwork waits for the network to come up and shows it.
func (c *command) waitNetwork(ctx context.Context, wait time.Duration, asJSON bool) error {
	deadline := time.Now().Add(wait)
	for {
		s, err := c.state(ctx)
		if err != nil {
			return err
		}
		if s.running() || s.removed() || time.Now().After(deadline) {
			err := c.show(ctx, s, asJSON)
			var notUp *notUpError
			if s.removed() && errors.As(err, &notUp) {
				// The service had not heard of it when join looked.
				return &notUpError{text: "the relay has removed this machine, and the key was not used: run join again"}
			}
			if s.mesh.NeedsKey && errors.As(err, &notUp) {
				return &notUpError{text: "the private network's server did not take this machine in: run join again with a new key"}
			}
			if errors.As(err, &notUp) {
				return &notUpError{text: "joined, but the private network is not up yet; the service keeps trying " +
					"(nearspan-core status)"}
			}
			return err
		}
		if err := sleep(ctx, c.Poll); err != nil {
			return err
		}
	}
}

// readKey reads a key from a file, from standard input, or from the person
// at the terminal, who does not see it typed: it is in no process list, no
// shell history and on no screen (sec-secret-log, sec-secret-store).
func (c *command) readKey(ctx context.Context, file, prompt string) (string, error) {
	if file != "" && file != "-" {
		info, err := os.Stat(file)
		if err != nil {
			return "", err
		}
		if runtime.GOOS != "windows" && info.Mode().Perm()&0o077 != 0 {
			c.note("Warning: other users can read %s; chmod 600 it, and delete it once this machine has joined.", file)
		}
		f, err := os.Open(file)
		if err != nil {
			return "", err
		}
		defer f.Close()
		return readAll(f)
	}
	if c.Terminal && file == "" {
		fmt.Fprint(c.Err, prompt)
		text, err := c.Secret(ctx)
		fmt.Fprintln(c.Err)
		return text, err
	}
	if file == "" {
		// Over ssh without a terminal nothing would be asked, and nothing said.
		c.note("Reading the key from standard input ...")
	}
	return firstLine(ctx, c.In)
}

func readAll(r io.Reader) (string, error) {
	data, err := io.ReadAll(io.LimitReader(r, joinkey.MaxText+2))
	return strings.TrimSpace(string(data)), err
}

// firstLine reads the first line that is not empty: whoever types the key
// has no other way to end it than Enter.
func firstLine(ctx context.Context, r io.Reader) (string, error) {
	type answer struct {
		line string
		err  error
	}
	read := make(chan answer, 1)
	go func() {
		in := bufio.NewReader(io.LimitReader(r, joinkey.MaxText+2))
		for {
			line, err := in.ReadString('\n')
			if line = strings.TrimSpace(line); line != "" || err != nil {
				if errors.Is(err, io.EOF) {
					err = nil
				}
				read <- answer{line, err}
				return
			}
		}
	}()
	select {
	case <-ctx.Done():
		return "", ctx.Err()
	case a := <-read:
		return a.line, a.err
	}
}

// list is a flag that may be repeated.
type list []string

func (l *list) String() string     { return strings.Join(*l, ",") }
func (l *list) Set(v string) error { *l = append(*l, v); return nil }

var _ flag.Value = (*list)(nil)
