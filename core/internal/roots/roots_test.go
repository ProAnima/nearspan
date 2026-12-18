package roots

import (
	"crypto/x509"
	"encoding/pem"
	"os"
	"testing"
	"time"
)

func readChain(t *testing.T, path string) []*x509.Certificate {
	t.Helper()
	data, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	var certs []*x509.Certificate
	for {
		var block *pem.Block
		if block, data = pem.Decode(data); block == nil {
			break
		}
		cert, err := x509.ParseCertificate(block.Bytes)
		if err != nil {
			t.Fatal(err)
		}
		certs = append(certs, cert)
	}
	if len(certs) < 2 {
		t.Fatalf("%s: %d certificates, want a leaf and its issuers", path, len(certs))
	}
	return certs
}

func mozillaOnly(t *testing.T) *x509.CertPool {
	t.Helper()
	pool := x509.NewCertPool()
	if !pool.AppendCertsFromPEM([]byte(PEM())) {
		t.Fatal("Mozilla's list does not parse")
	}
	return pool
}

// The DNS servers the relay gives clients (1.1.1.1 through the VPN, Yandex
// directly) verify with Mozilla's list alone: no root from Windows Update is
// needed. The chains were taken on 2026-12-18; the check runs at that time.
func TestMozillaListCoversTheDNSServers(t *testing.T) {
	at := time.Date(2026, 12, 18, 12, 0, 0, 0, time.UTC)
	for _, c := range []struct{ file, name string }{
		{"testdata/one-one-one-one.pem", "1.1.1.1"},
		{"testdata/yandex-dns.pem", "77.88.8.8"},
	} {
		chain := readChain(t, c.file)
		inter := x509.NewCertPool()
		for _, cert := range chain[1:] {
			inter.AddCert(cert)
		}
		opts := x509.VerifyOptions{DNSName: c.name, Intermediates: inter, CurrentTime: at}
		if _, err := chain[0].Verify(withRoots(opts, mozillaOnly(t))); err != nil {
			t.Errorf("%s with Mozilla's roots: %v", c.name, err)
		}
		// The check means something: without roots the chain fails.
		if _, err := chain[0].Verify(withRoots(opts, x509.NewCertPool())); err == nil {
			t.Errorf("%s verified with no roots at all", c.name)
		}
	}
}

func withRoots(o x509.VerifyOptions, roots *x509.CertPool) x509.VerifyOptions {
	o.Roots = roots
	return o
}

func TestPoolHasTheList(t *testing.T) {
	if n := len(mozillaOnly(t).Subjects()); n < 100 { //nolint:staticcheck // counting only
		t.Fatalf("Mozilla's list has %d roots", n)
	}
	if Pool() == nil || Pool() != Pool() {
		t.Fatal("Pool is built once")
	}
}
