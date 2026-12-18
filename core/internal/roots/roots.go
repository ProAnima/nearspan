// Package roots is the set of certificate authorities the core trusts: the
// system's, and Mozilla's included list as well.
//
// Windows ships few root certificates and fetches the rest from Windows
// Update the first time a certificate needs one. With the VPN on that fetch
// needs the VPN's DNS, and the VPN's DNS (DNS over HTTPS) needs the root: a
// computer that had never met a root - SSL.com's, which now signs 1.1.1.1 -
// was left with every name that goes through the VPN unresolved while the
// routes themselves answered. Mozilla's list, the one sing-box carries for
// its "mozilla" store, settles such a certificate without the network. The
// system's store stays first, so roots a company or the person installed
// keep working.
package roots

import (
	"crypto/x509"
	"sync"
	_ "unsafe" // go:linkname

	// The list comes from sing-box's certificate package (linked below).
	_ "github.com/sagernet/sing-box/common/certificate"
)

// mozillaIncludedPEM is sing-box's copy of Mozilla's included roots, the
// list of its "mozilla" certificate store, updated with sing-box.
//
//go:linkname mozillaIncludedPEM github.com/sagernet/sing-box/common/certificate.mozillaIncludedPEM
func mozillaIncludedPEM() string

// PEM is Mozilla's included roots, PEM encoded. sing-box takes it as the
// "certificate" of its certificate options: added to the system's store.
func PEM() string { return mozillaIncludedPEM() }

// Pool is the system's roots with Mozilla's added, for the core's own TLS
// clients. On Windows the system's verifier is asked first and the added
// roots only when it fails (crypto/x509), as in sing-box.
var Pool = sync.OnceValue(func() *x509.CertPool {
	pool, err := x509.SystemCertPool()
	if err != nil || pool == nil {
		pool = x509.NewCertPool()
	}
	pool.AppendCertsFromPEM([]byte(PEM()))
	return pool
})
