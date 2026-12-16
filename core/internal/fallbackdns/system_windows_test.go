package fallbackdns

import (
	"net"
	"testing"
)

// The Windows service asks Go's own resolver (PreferGo): Windows' own client
// is asked as well, so the core finds names wherever other programs do.
func TestWindowsAsksItsOwnClientToo(t *testing.T) {
	was := net.DefaultResolver.PreferGo
	t.Cleanup(func() { net.DefaultResolver.PreferGo = was })

	net.DefaultResolver.PreferGo = true
	got := systemResolvers()
	if len(got) != 2 || got[0].PreferGo || got[1] != net.DefaultResolver {
		t.Fatalf("with Go's resolver: %d resolvers, want Windows' client and Go's", len(got))
	}
	net.DefaultResolver.PreferGo = false
	if got := systemResolvers(); len(got) != 1 || got[0] != net.DefaultResolver {
		t.Fatalf("without Go's resolver: %d resolvers, want the default one", len(got))
	}
}
