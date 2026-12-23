package machine

import (
	"maps"
	"os"
	"path/filepath"
	"testing"
)

func write(t *testing.T, root, name, data string) {
	t.Helper()
	path := filepath.Join(root, name)
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, []byte(data), 0o600); err != nil {
		t.Fatal(err)
	}
}

func TestIDs(t *testing.T) {
	const machine, board = "0123456789abcdef0123456789abcdef", "4C4C4544-0000-1111-2222-333344445555"
	root := t.TempDir()
	if ids := idsIn(root); len(ids) != 0 {
		t.Fatalf("nothing to read: %v", ids)
	}
	write(t, root, "etc/machine-id", machine+"\n")
	write(t, root, "sys/class/dmi/id/product_uuid", board+"\n")
	want := map[string]string{MachineID: machine, ProductUUID: "4c4c4544-0000-1111-2222-333344445555"}
	if ids := idsIn(root); !maps.Equal(ids, want) {
		t.Fatalf("a virtual machine: %v, want %v", ids, want)
	}
	// A container shows the host's hardware: not its own id.
	write(t, root, "run/systemd/container", "lxc\n")
	if ids := idsIn(root); !maps.Equal(ids, map[string]string{MachineID: machine}) {
		t.Fatalf("a container: %v", ids)
	}
	// An image prepared for cloning has no id until its first start.
	for _, empty := range []string{"", "\n", "uninitialized\n"} {
		write(t, root, "etc/machine-id", empty)
		if ids := idsIn(root); len(ids) != 0 {
			t.Fatalf("a prepared image (%q): %v", empty, ids)
		}
	}
}
