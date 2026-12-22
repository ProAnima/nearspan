// Package machine tells one computer from a copy of it: a virtual machine
// or a container cloned with its disk (service.Options.MachineIDs).
package machine

import (
	"os"
	"path/filepath"
	"strings"
)

// The ids IDs reports.
const (
	// MachineID is systemd's id of this installation (/etc/machine-id).
	MachineID = "machine-id"
	// ProductUUID is the hardware's id: the board's, or the one the
	// hypervisor gave a virtual machine.
	ProductUUID = "product-uuid"
)

// IDs returns the ids of this computer that can be read, by name. Reading
// the hardware's needs root.
func IDs() map[string]string { return idsIn("/") }

// idsIn is IDs for the system under root.
func idsIn(root string) map[string]string {
	ids := map[string]string{}
	add := func(name, file string) {
		data, err := os.ReadFile(filepath.Join(root, file))
		if err != nil {
			return
		}
		// "uninitialized" is what an image prepared for cloning holds until
		// its first start.
		if v := strings.ToLower(strings.TrimSpace(string(data))); v != "" && v != "uninitialized" {
			ids[name] = v
		}
	}
	add(MachineID, "etc/machine-id")
	// In a container the hardware is the host's: it changes when the
	// container moves to another host, and is the same in every container
	// next to it.
	if !inContainer(root) {
		add(ProductUUID, "sys/class/dmi/id/product_uuid")
	}
	return ids
}

// inContainer: systemd leaves the kind of container it was started in in
// /run/systemd/container; Docker and Podman have files of their own.
func inContainer(root string) bool {
	for _, file := range []string{"run/systemd/container", ".dockerenv", "run/.containerenv"} {
		if _, err := os.Stat(filepath.Join(root, file)); err == nil {
			return true
		}
	}
	return false
}
