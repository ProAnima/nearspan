//go:build windows

package wfp

import "testing"

// A process without a service SID (a service installed without one, the
// core run by hand, this test) still gets a descriptor: it used to fail with
// "The specified group does not exist" and the kill switch never came on.
func TestSecurityDescriptorWithoutServiceSID(t *testing.T) {
	sd, err := getCurrentProcessSecurityDescriptor()
	if err != nil {
		t.Fatalf("no descriptor: %v", err)
	}
	if !sd.IsValid() {
		t.Fatal("the descriptor is not valid")
	}
	dacl, _, err := sd.DACL()
	if err != nil || dacl == nil {
		t.Fatalf("the descriptor needs a DACL: %v", err)
	}
}
