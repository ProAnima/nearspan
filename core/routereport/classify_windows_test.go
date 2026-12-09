package routereport

import (
	"net"
	"os"
	"syscall"
	"testing"
)

func TestClassifyWindowsSocketErrors(t *testing.T) {
	for errno, want := range map[syscall.Errno]string{
		10061: ErrRefused, // WSAECONNREFUSED
		1225:  ErrRefused, // ERROR_CONNECTION_REFUSED
		10054: ErrReset,   // WSAECONNRESET
		10053: ErrReset,   // WSAECONNABORTED
		10060: ErrTimeout, // WSAETIMEDOUT
	} {
		err := &net.OpError{Op: "dial", Net: "tcp", Err: os.NewSyscallError("connectex", errno)}
		if got := Classify(err); got != want {
			t.Errorf("errno %d: %q, want %q", errno, got, want)
		}
	}
}
