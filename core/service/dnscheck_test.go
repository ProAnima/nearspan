package service

import (
	"errors"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/engine"
)

func TestDNSErrorNeedsFailuresInARow(t *testing.T) {
	eng := &engine.Engine{}
	s := &Service{engine: eng, opts: Options{Now: time.Now}}
	broken := errors.New("lookup www.gstatic.com: tls: failed to verify certificate")

	s.noteDNS(eng, 1, broken)
	if s.dnsError != "" {
		t.Fatalf("one failed check is shown: %q", s.dnsError)
	}
	s.noteDNS(eng, 2, broken)
	if s.dnsError != broken.Error() {
		t.Fatalf("two failed checks in a row: dnsError = %q", s.dnsError)
	}
	s.noteDNS(eng, 0, nil)
	if s.dnsError != "" {
		t.Fatalf("names resolve again, dnsError = %q", s.dnsError)
	}

	// A check of an engine that no longer runs changes nothing.
	s.noteDNS(&engine.Engine{}, 5, broken)
	if s.dnsError != "" {
		t.Fatalf("an old engine's check was kept: %q", s.dnsError)
	}
}
