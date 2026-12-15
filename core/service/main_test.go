package service

import (
	"os"
	"testing"
	"time"
)

// TestMain shortens the waits of the service that tests would otherwise sit
// through. They are set here, before any test runs, so tests that run in
// parallel never race over them.
//
// A test calls t.Parallel unless it sets a package variable itself (a stub
// of a probe or a client, a delay), counts the goroutines of the process,
// times something or needs short supervisor ticks.
func TestMain(m *testing.M) {
	// The supervisor ticks every second in the app: an auto-connect, a
	// retry or a pause waits for a tick.
	supervisorTick = 100 * time.Millisecond
	// Only a jump of a test's clock (a wake from sleep) uses it.
	resumeSettle = 50 * time.Millisecond
	// Only RunReports uses it.
	reportTick = 50 * time.Millisecond
	// Only a service with Options.WiFi polls, and only a report of no
	// Wi-Fi after a network starts the blip.
	wifiPoll, wifiBlip = 30*time.Millisecond, 500*time.Millisecond
	os.Exit(m.Run())
}
