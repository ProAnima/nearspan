//go:build linux && !android

package update

import (
	"strings"
	"testing"
)

func TestALinuxPackageNamesItsFormat(t *testing.T) {
	defer func(old string) { packageFormat = old }(packageFormat)
	for _, format := range []string{"deb", "rpm"} {
		packageFormat = format
		if got, want := PlatformName(), "linux-"+Arch()+"-"+format; got != want {
			t.Errorf("PlatformName() = %q, want %q", got, want)
		}
	}
	// A build from no package finds no entry, so no update.
	packageFormat = ""
	if got := PlatformName(); got != "linux-"+Arch() {
		t.Errorf("PlatformName() = %q", got)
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
