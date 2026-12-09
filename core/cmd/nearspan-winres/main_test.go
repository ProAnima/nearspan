package main

import (
	"encoding/binary"
	"testing"
)

func TestVersionNumbers(t *testing.T) {
	n, err := numbers("0.1.14")
	if err != nil || n != [4]uint16{0, 1, 14, 0} {
		t.Errorf("numbers = %v, %v", n, err)
	}
	for _, bad := range []string{"", "1.2", "1.2.3.4", "1.2.x", "1.2.70000", "0.1.14+15"} {
		if _, err := numbers(bad); err == nil {
			t.Errorf("%q: no error", bad)
		}
	}
	if _, err := Object(Info{Version: "dev", Year: 2026}); err == nil {
		t.Error("a build without a release version got a resource")
	}
}

// The parts a reader of the resource walks by: every block's length covers
// the block, and blocks start on four-byte boundaries.
func TestVersionInfoIsWellFormed(t *testing.T) {
	info, err := VersionInfo(Info{Version: "0.1.14", Year: 2026})
	if err != nil {
		t.Fatal(err)
	}
	if got := int(binary.LittleEndian.Uint16(info)); got != len(info) {
		t.Errorf("root length = %d, the block is %d bytes", got, len(info))
	}
	if got := binary.LittleEndian.Uint16(info[2:]); got != 52 {
		t.Errorf("fixed info length = %d, want 52", got)
	}
	if got := binary.LittleEndian.Uint32(info[40:]); got != 0xfeef04bd {
		t.Errorf("signature = %#x", got)
	}
	if len(info)%2 != 0 {
		t.Errorf("odd length %d", len(info))
	}

	object, err := Object(Info{Version: "0.1.14", Year: 2026})
	if err != nil {
		t.Fatal(err)
	}
	if machine := binary.LittleEndian.Uint16(object); machine != 0x8664 {
		t.Errorf("machine = %#x", machine)
	}
	symbols := binary.LittleEndian.Uint32(object[8:])
	if int(symbols)+18+4 != len(object) {
		t.Errorf("symbol table at %d, file is %d bytes", symbols, len(object))
	}
}
