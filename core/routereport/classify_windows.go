package routereport

import "syscall"

// Windows reports socket errors with its own numbers (Winsock and Win32),
// which syscall.ECONNREFUSED and the like do not match.
var (
	platformRefused = []error{
		syscall.Errno(10061), // WSAECONNREFUSED
		syscall.Errno(1225),  // ERROR_CONNECTION_REFUSED
	}
	platformReset = []error{
		syscall.Errno(10054), // WSAECONNRESET
		syscall.Errno(10053), // WSAECONNABORTED
		syscall.Errno(64),    // ERROR_NETNAME_DELETED
		syscall.Errno(1236),  // ERROR_CONNECTION_ABORTED
	}
	platformTimeout = []error{
		syscall.Errno(10060), // WSAETIMEDOUT
		syscall.Errno(121),   // ERROR_SEM_TIMEOUT
	}
)
