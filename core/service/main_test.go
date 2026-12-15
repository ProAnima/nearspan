package service

import (
	"os"
	"testing"
	"time"
)

// TestMain shortens the waits of the service that tests would otherwise sit
// through. They are set here, before any test runs, so tests that run in
// parallel never race over them; a test that needs another value of a
// package variable sets it itself and does not run in parallel.
func TestMain(m *testing.M) {
	// The supervisor ticks every second in the app: an auto-connect, a
	// retry or a pause waits for a tick.
	supervisorTick = 100 * time.Millisecond
	os.Exit(m.Run())
}
