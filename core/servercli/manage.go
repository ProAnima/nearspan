package servercli

import (
	"bufio"
	"context"
	"errors"
	"fmt"
	"net/http"
	"net/netip"
	"os"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/service"
	"github.com/ProAnima/nearspan/core/update"
)

func (c *command) leave(ctx context.Context, args []string) error {
	fs := c.flags("leave", "[--yes]")
	yes := fs.Bool("yes", false, "do not ask")
	if err := parse(fs, args); err != nil {
		return err
	}
	s, err := c.state(ctx)
	if err != nil {
		return err
	}
	if !s.status.ServerMode {
		return errNotServer
	}
	in := s.network()
	if in == "" {
		c.note("This machine is in no private network.")
		return nil
	}
	question := fmt.Sprintf("Leave the private network of %s? This machine will no longer be reachable through it.", in)
	if c.throughNetwork() {
		question = "This session comes through the private network and will be cut off.\n" + question
	}
	if err := c.confirm(*yes, question); err != nil {
		return err
	}
	var left struct {
		StillListed bool `json:"still_listed"`
	}
	if err := c.api.call(ctx, time.Minute, http.MethodPost, "/v1/leave", nil, &left); err != nil {
		return err
	}
	fmt.Fprintf(c.Out, "Left the private network of %s.\n", in)
	if left.StillListed {
		c.note("The relay still lists this machine: remove %q in its panel.", s.status.Device.Name)
	}
	return nil
}

// networkRanges are the private network's addresses (configgen.MeshPrefixes).
var networkRanges = []netip.Prefix{netip.MustParsePrefix("100.64.0.0/10"), netip.MustParsePrefix("fd7a:115c:a1e0::/48")}

// throughNetwork: this SSH session came to one of this machine's addresses
// in the private network (SSH_CONNECTION: client, its port, server, its port).
func (c *command) throughNetwork() bool {
	f := strings.Fields(c.Getenv("SSH_CONNECTION"))
	if len(f) != 4 {
		return false
	}
	addr, err := netip.ParseAddr(f[2])
	if err != nil {
		return false
	}
	for _, p := range networkRanges {
		if p.Contains(addr.Unmap()) {
			return true
		}
	}
	return false
}

// confirm asks the person at the terminal; a script says --yes.
func (c *command) confirm(yes bool, question string) error {
	if yes {
		return nil
	}
	if !c.Terminal {
		return usagef("add --yes: nobody is at the terminal to confirm")
	}
	fmt.Fprintf(c.Err, "%s [y/N] ", question)
	line, _ := bufio.NewReader(c.In).ReadString('\n')
	switch strings.ToLower(strings.TrimSpace(line)) {
	case "y", "yes":
		return nil
	}
	return errors.New("cancelled, nothing was changed")
}

// How long an update may take to download, and then to install (the package
// tool may wait for another one's lock).
const (
	downloadLimit = 15 * time.Minute
	installLimit  = 20 * time.Minute
)

// update installs a new version on the administrator's word only: the
// service checks and downloads by itself, and stops there.
func (c *command) update(ctx context.Context, args []string) error {
	fs := c.flags("update", "[--check]")
	check := fs.Bool("check", false, "only say whether there is a new version")
	if err := parse(fs, args); err != nil {
		return err
	}
	s, err := c.state(ctx)
	if err != nil {
		return err
	}
	if !s.status.ServerMode {
		return errNotServer
	}
	var before update.Status
	if err := c.api.get(ctx, "/v1/update", &before); err != nil {
		return err
	}
	if !before.Enabled {
		return errors.New("this build gets no updates: it is not a released package")
	}
	now := before
	if now.State != update.StateReady {
		if err := c.api.call(ctx, quick, http.MethodPost, "/v1/update/check", nil, nil); err != nil {
			return err
		}
		c.note("Asking for a new version ...")
		if now, err = c.waitCheck(ctx, before); err != nil {
			return err
		}
	}
	switch now.State {
	case update.StateReady:
	case update.StateError:
		return fmt.Errorf("the check for a new version failed: %s", now.Error)
	default:
		fmt.Fprintf(c.Out, "Nearspan %s is the latest version.\n", now.Current)
		return nil
	}
	if *check {
		fmt.Fprintf(c.Out, "Nearspan %s is ready to install (this is %s): nearspan-core update\n", now.Latest, now.Current)
		return nil
	}
	c.note("Installing %s; the private network is away for a few seconds ...", now.Latest)
	if err := c.api.call(ctx, quick, http.MethodPost, "/v1/update/install", map[string]any{}, nil); err != nil {
		return err
	}
	return c.waitInstall(ctx, now)
}

// waitCheck waits until the check asked for is over: its answer is newer
// than the one before.
func (c *command) waitCheck(ctx context.Context, before update.Status) (update.Status, error) {
	started, deadline := time.Now(), time.Now().Add(downloadLimit)
	for {
		if err := sleep(ctx, c.Poll); err != nil {
			return before, err
		}
		var now update.Status
		if err := c.api.get(ctx, "/v1/update", &now); err != nil {
			return before, err
		}
		busy := now.State == update.StateChecking || now.State == update.StateDownloading
		// A check that has not begun yet leaves the old answer for a moment.
		fresh := !now.CheckedAt.Equal(before.CheckedAt) || now.State != before.State || time.Since(started) > 30*time.Second
		if !busy && fresh {
			return now, nil
		}
		if time.Now().After(deadline) {
			return now, errors.New("the new version is still downloading; try again later")
		}
	}
}

// waitInstall follows the install through the service's restart.
func (c *command) waitInstall(ctx context.Context, from update.Status) error {
	deadline := time.Now().Add(installLimit)
	for {
		if err := sleep(ctx, c.Poll); err != nil {
			return err
		}
		var now update.Status
		err := c.api.get(ctx, "/v1/update", &now)
		switch {
		case err == nil && now.Current != from.Current:
			fmt.Fprintf(c.Out, "Nearspan %s is installed.\n", now.Current)
			return nil
		case err == nil && now.State != update.StateInstalling && now.Error != "":
			return errors.New(now.Error)
		case err != nil && !errors.Is(err, errNotRunning):
			return err
		case time.Now().After(deadline):
			return errors.New("the install is not over yet; look at `nearspan-core status` later")
		}
	}
}

func (c *command) prepareTemplate(ctx context.Context, args []string) error {
	fs := c.flags("prepare-template", "[--yes]")
	yes := fs.Bool("yes", false, "do not ask")
	if err := parse(fs, args); err != nil {
		return err
	}
	if c.StateDir == "" || c.Systemctl == nil {
		return errors.New("only the nearspan-server package prepares templates")
	}
	if _, err := os.Stat(c.StateDir); err != nil && !errors.Is(err, os.ErrNotExist) {
		if errors.Is(err, os.ErrPermission) {
			return errNotRoot
		}
		return err
	}
	question := "Delete everything Nearspan keeps on this machine, so that its copies start clean?"
	if s, err := c.state(ctx); err == nil && s.network() != "" {
		question = fmt.Sprintf("This machine is in the private network of %s and will leave it.\n%s", s.network(), question)
	}
	if err := c.confirm(*yes, question); err != nil {
		return err
	}
	// Stopped first: a running service would write its state back.
	if err := c.Systemctl("stop"); err != nil {
		return err
	}
	if err := os.RemoveAll(c.StateDir); err != nil {
		return err
	}
	if c.JoinFile != "" {
		for _, name := range []string{c.JoinFile, c.JoinFile + service.JoinRefusedSuffix} {
			if err := os.Remove(name); err != nil && !errors.Is(err, os.ErrNotExist) {
				return err
			}
		}
	}
	fmt.Fprintln(c.Out, "Nearspan is ready to be cloned: it starts with each copy and waits for a key.")
	c.note("Shut this machine down now and turn it into a template. Give the copies their own /etc/machine-id " +
		"too (docs/server.md).")
	return nil
}
