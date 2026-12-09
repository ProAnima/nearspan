package routereport

import (
	"context"
	"crypto/tls"
	"crypto/x509"
	"errors"
	"fmt"
	"net"
	"net/url"
	"os"
	"syscall"
	"testing"
)

func TestClassifyByType(t *testing.T) {
	wrapURL := func(err error) error {
		return &url.Error{Op: "Get", URL: "https://example.test/generate_204", Err: err}
	}
	dial := func(errno syscall.Errno) error {
		return &net.OpError{Op: "dial", Net: "tcp", Err: os.NewSyscallError("connect", errno)}
	}
	for _, c := range []struct {
		name string
		err  error
		want string
	}{
		{"nil", nil, ""},
		{"context deadline", wrapURL(context.DeadlineExceeded), ErrTimeout},
		{"wrapped deadline", fmt.Errorf("probe: %w", context.DeadlineExceeded), ErrTimeout},
		{"socket deadline", &net.OpError{Op: "read", Err: os.ErrDeadlineExceeded}, ErrTimeout},
		{"ETIMEDOUT", dial(syscall.ETIMEDOUT), ErrTimeout},
		{"refused", wrapURL(dial(syscall.ECONNREFUSED)), ErrRefused},
		{"reset", dial(syscall.ECONNRESET), ErrReset},
		{"broken pipe", fmt.Errorf("write: %w", syscall.EPIPE), ErrReset},
		{"aborted", dial(syscall.ECONNABORTED), ErrReset},
		{"name not found", &net.DNSError{Err: "no such host", Name: "example.test", IsNotFound: true}, ErrDNS},
		{"lookup timed out", &net.OpError{Op: "dial", Err: &net.DNSError{Err: "i/o timeout", IsTimeout: true}}, ErrDNS},
		{"record header", wrapURL(tls.RecordHeaderError{Msg: "first record does not look like a TLS handshake"}), ErrTLS},
		{"alert", fmt.Errorf("remote: %w", tls.AlertError(40)), ErrTLS},
		{"unknown authority", &tls.CertificateVerificationError{Err: x509.UnknownAuthorityError{}}, ErrTLS},
		{"host name", fmt.Errorf("verify: %w", x509.HostnameError{Host: "example.test", Certificate: &x509.Certificate{}}), ErrTLS},
		{"expired", x509.CertificateInvalidError{Reason: x509.Expired, Cert: &x509.Certificate{}}, ErrTLS},
		{"canceled", context.Canceled, ErrOther},
		{"plain", errors.New("engine: unknown route"), ErrOther},
	} {
		if got := Classify(c.err); got != c.want {
			t.Errorf("%s: Classify(%v) = %q, want %q", c.name, c.err, got, c.want)
		}
	}
}

// Causes that reach the probe only as text (sing-box passes many on that
// way), in the words Go, Windows and the protocols use.
func TestClassifyByText(t *testing.T) {
	for _, c := range []struct {
		msg  string
		want string
	}{
		{"dial tcp 203.0.113.1:443: connectex: No connection could be made because the target machine actively refused it.", ErrRefused},
		{"dial tcp 203.0.113.1:443: connect: connection refused", ErrRefused},
		{"read tcp 10.0.0.2:5000->203.0.113.1:443: wsarecv: An existing connection was forcibly closed by the remote host.", ErrReset},
		{"read: connection reset by peer", ErrReset},
		{"write: broken pipe", ErrReset},
		{"dial tcp 203.0.113.1:443: i/o timeout", ErrTimeout},
		{"Get \"https://www.gstatic.com/generate_204\": context deadline exceeded", ErrTimeout},
		{"A connection attempt failed because the connected party did not properly respond after a period of time", ErrTimeout},
		{"lookup relay.example.test on 1.1.1.1:53: no such host", ErrDNS},
		{"dial tcp: lookup relay.example.test: i/o timeout", ErrDNS},
		{"tls: failed to verify certificate: x509: certificate signed by unknown authority", ErrTLS},
		{"reality verification failed", ErrTLS},
		{"remote error: tls: handshake failure", ErrTLS},
		{"EOF", ErrOther},
		{"unexpected HTTP response status: 502", ErrOther},
	} {
		if got := Classify(errors.New(c.msg)); got != c.want {
			t.Errorf("Classify(%q) = %q, want %q", c.msg, got, c.want)
		}
	}
}
