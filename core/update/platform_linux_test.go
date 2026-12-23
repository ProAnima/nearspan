//go:build linux && !android

package update

import (
	"errors"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

func TestALinuxPackageNamesItsFormat(t *testing.T) {
	defer func(old string) { packageFormat = old }(packageFormat)
	for format, server := range map[string]bool{"deb": false, "rpm": false, "server-deb": true, "server-rpm": true} {
		packageFormat = format
		if got, want := PlatformName(), "linux-"+Arch()+"-"+format; got != want {
			t.Errorf("PlatformName() = %q, want %q", got, want)
		}
		if ServerPackage() != server || (Unit() == "nearspan-server.service") != server {
			t.Errorf("%s: server %v, unit %s", format, ServerPackage(), Unit())
		}
	}
	// A build from no package finds no entry, so no update.
	packageFormat = ""
	if got := PlatformName(); got != "linux-"+Arch() || ServerPackage() || Unit() != "nearspan.service" {
		t.Errorf("PlatformName() = %q, server %v, unit %s", got, ServerPackage(), Unit())
	}
}

func TestOnlyPackagesAreInstalled(t *testing.T) {
	for _, file := range []string{"/tmp/Nearspan-1.0.0.exe", "/tmp/Nearspan-1.0.0.apk", "/tmp/Nearspan-1.0.0.tar.gz"} {
		err := StartInstaller(file)
		if err == nil || !strings.Contains(err.Error(), "not a package") {
			t.Errorf("%s: got %v", file, err)
		}
	}
}

func TestThePackageToolResolvesDependenciesWhereItCan(t *testing.T) {
	all := func(string) bool { return true }
	none := func(string) bool { return false }
	for _, c := range []struct {
		file string
		has  func(string) bool
		want string
	}{
		{"/var/lib/nearspan/updates/nearspan_1.0.0_amd64.deb", all, "/usr/bin/apt-get"},
		{"/var/lib/nearspan/updates/nearspan_1.0.0_amd64.deb", none, "/usr/bin/dpkg"},
		{"/var/lib/nearspan/updates/nearspan-1.0.0-1.x86_64.rpm", all, "/bin/sh"},
		{"/var/lib/nearspan/updates/nearspan-1.0.0-1.x86_64.rpm", none, "/usr/bin/rpm"},
	} {
		argv, err := installCommand(c.file, c.has)
		if err != nil || argv[0] != c.want || argv[len(argv)-1] != c.file {
			t.Fatalf("%s: %v %v", c.want, argv, err)
		}
		if c.want == "/usr/bin/apt-get" && !slices.Contains(argv, "DPkg::Lock::Timeout=300") {
			t.Fatalf("apt-get waits for the lock: %v", argv)
		}
		if c.want == "/bin/sh" && !strings.Contains(argv[2], "/usr/bin/dnf install") {
			t.Fatalf("not dnf: %v", argv)
		}
	}
}

// A core that does not start here is said to be one: "restart the service"
// is then the wrong advice.
func TestACoreThatDoesNotRunIsNoReasonToRestart(t *testing.T) {
	failure := errors.New("the service did not restart")
	broken := filepath.Join(t.TempDir(), "nearspan-core")
	if err := os.WriteFile(broken, []byte("#!/bin/sh\nexit 1\n"), 0o700); err != nil {
		t.Fatal(err)
	}
	for core, want := range map[string]error{"/bin/true": failure, broken: errDoesNotRun, "/no/such/core": errDoesNotRun} {
		if err := checkCore(core, failure); err != want {
			t.Errorf("%s: %v", core, err)
		}
	}
}

func TestSystemctlShowIsRead(t *testing.T) {
	p := properties("ActiveState=failed\nResult=exit-code\nExecMainStatus=100\n")
	if p["ActiveState"] != "failed" || p["Result"] != "exit-code" || p["ExecMainStatus"] != "100" {
		t.Fatalf("%v", p)
	}
}

// A package the tool refuses ends in an error, with the tool's words in the
// log, not in "installing" for good. It installs (or tries to): only in a
// throwaway Linux system with systemd, NEARSPAN_INSTALL_E2E=1.
func TestAFailedInstallIsReported(t *testing.T) {
	if os.Getenv("NEARSPAN_INSTALL_E2E") == "" {
		t.Skip("installs packages: set NEARSPAN_INSTALL_E2E=1 in a throwaway system with systemd")
	}
	name := "nearspan_0.0.1_amd64.deb"
	if !executable("/usr/bin/dpkg") {
		name = "nearspan-0.0.1-1.x86_64.rpm"
	}
	file := filepath.Join(t.TempDir(), name)
	if err := os.WriteFile(file, []byte("not a package"), 0o600); err != nil {
		t.Fatal(err)
	}
	// This test is no core: it would run itself.
	defer func(own func() (string, error)) { ownCore = own }(ownCore)
	ownCore = func() (string, error) { return "/bin/true", nil }
	err := StartInstaller(file)
	if err == nil || !strings.Contains(err.Error(), "package tool failed") {
		t.Fatalf("StartInstaller = %v, want the package tool's failure", err)
	}
}
