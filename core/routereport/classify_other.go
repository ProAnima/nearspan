//go:build !windows

package routereport

// Elsewhere the syscall package's own errors cover every class.
var (
	platformRefused []error
	platformReset   []error
	platformTimeout []error
)
