package engine

import (
	"testing"

	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing-box/option"
	"github.com/sagernet/sing/service"

	"github.com/ProAnima/nearspan/core/internal/roots"
)

// Every config the core runs trusts Mozilla's roots as well as the
// system's: DNS over HTTPS must not wait for a root Windows fetches later.
func TestConfigsTrustMozillaRootsToo(t *testing.T) {
	var opts option.Options
	trustMozillaToo(&opts)
	if opts.Certificate == nil || opts.Certificate.Store != "" || len(opts.Certificate.Certificate) != 1 ||
		opts.Certificate.Certificate[0] != roots.PEM() {
		t.Fatalf("certificate options = %+v, want the system's store with Mozilla's list added", opts.Certificate)
	}

	// A config that names its own store keeps it.
	own := &option.CertificateOptions{Store: "chrome"}
	opts = option.Options{Certificate: own}
	trustMozillaToo(&opts)
	if opts.Certificate != own {
		t.Fatal("a store the config names was replaced")
	}
}

// sing-box builds the store from those options and hands its pool to every
// TLS client it makes (DNS over HTTPS among them).
func TestRunningEngineHasTheStore(t *testing.T) {
	e, _, _ := start(t, nil)
	store := service.FromContext[adapter.CertificateStore](e.ctx)
	if store == nil || store.Pool() == nil {
		t.Fatal("the running engine has no certificate store")
	}
	if store.ExclusiveAnchors() {
		t.Fatal("the store replaces the system's roots instead of adding to them")
	}
}
