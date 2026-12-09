package routereport

import (
	"context"
	"crypto/tls"
	"crypto/x509"
	"errors"
	"net"
	"os"
	"strings"
	"syscall"
)

// Classify names the class of a probe's failure: a deadline or timeout is
// "timeout", a refused connection "refused", a reset connection or a broken
// pipe "reset", a TLS or certificate error "tls", a name that did not
// resolve "dns", anything else "other". The error's own types decide where
// they are kept (errors.Is and errors.As through every wrapper); the text is
// read only when they say nothing, because sing-box and the protocols under
// it often pass a cause on as text. Nil is "".
func Classify(err error) string {
	if err == nil {
		return ""
	}
	if class := classifyTyped(err); class != "" {
		return class
	}
	return classifyText(err.Error())
}

func classifyTyped(err error) string {
	var dnsErr *net.DNSError
	if errors.As(err, &dnsErr) {
		// A lookup that timed out is a name that did not resolve, too.
		return ErrDNS
	}
	if isTLS(err) {
		return ErrTLS
	}
	for _, errno := range refusedErrnos {
		if errors.Is(err, errno) {
			return ErrRefused
		}
	}
	for _, errno := range resetErrnos {
		if errors.Is(err, errno) {
			return ErrReset
		}
	}
	if errors.Is(err, context.DeadlineExceeded) || errors.Is(err, os.ErrDeadlineExceeded) {
		return ErrTimeout
	}
	for _, errno := range timeoutErrnos {
		if errors.Is(err, errno) {
			return ErrTimeout
		}
	}
	var timeout interface{ Timeout() bool }
	if errors.As(err, &timeout) && timeout.Timeout() {
		return ErrTimeout
	}
	return ""
}

func isTLS(err error) bool {
	var (
		header    tls.RecordHeaderError
		headerPtr *tls.RecordHeaderError
		alert     tls.AlertError
		verify    *tls.CertificateVerificationError
		echReject *tls.ECHRejectionError
		authority x509.UnknownAuthorityError
		hostname  x509.HostnameError
		invalid   x509.CertificateInvalidError
		system    x509.SystemRootsError
		constrain x509.ConstraintViolationError
		unhandled x509.UnhandledCriticalExtension
	)
	return errors.As(err, &header) || errors.As(err, &headerPtr) || errors.As(err, &alert) ||
		errors.As(err, &verify) || errors.As(err, &echReject) || errors.As(err, &authority) ||
		errors.As(err, &hostname) || errors.As(err, &invalid) || errors.As(err, &system) ||
		errors.As(err, &constrain) || errors.As(err, &unhandled)
}

// Syscall errors of each class; the platform files add their own numbers.
var (
	refusedErrnos = append([]error{syscall.ECONNREFUSED}, platformRefused...)
	resetErrnos   = append([]error{syscall.ECONNRESET, syscall.EPIPE, syscall.ECONNABORTED}, platformReset...)
	timeoutErrnos = append([]error{syscall.ETIMEDOUT}, platformTimeout...)
)

// textClasses are read in order; the first class with a matching phrase
// wins. A failed lookup comes first: its text often ends in "i/o timeout"
// or "connection refused" (of the DNS server).
var textClasses = []struct {
	class   string
	phrases []string
}{
	{ErrDNS, []string{"no such host", "server misbehaving", "lookup ", "name resolution", "name not resolved",
		"no address found", "dns: ", "resolve "}},
	{ErrTLS, []string{"tls:", "tls handshake", "x509:", "certificate", "reality verification", "handshake failure",
		"bad record mac", "ech rejected"}},
	{ErrRefused, []string{"connection refused", "actively refused", "refused the network connection",
		"econnrefused"}},
	{ErrReset, []string{"connection reset", "reset by peer", "broken pipe", "forcibly closed",
		"connection aborted", "econnreset", "epipe"}},
	{ErrTimeout, []string{"deadline exceeded", "i/o timeout", "timed out", "timeout", "did not properly respond"}},
}

func classifyText(msg string) string {
	msg = strings.ToLower(msg)
	for _, c := range textClasses {
		for _, p := range c.phrases {
			if strings.Contains(msg, p) {
				return c.class
			}
		}
	}
	return ErrOther
}
