// Command nearspan-winres writes the version resource of nearspan-core.exe:
// what Windows shows in the file's properties and in Task Manager (product,
// version, publisher, copyright).
//
//	nearspan-winres -version 0.1.14 -year 2026 -out cmd/nearspan-core/rsrc_windows_amd64.syso
//
// The Go linker picks up a *_windows_amd64.syso lying in the package's folder.
// The file is a COFF object with one .rsrc section, written here directly:
// the linker of Go does not read what cvtres.exe of Visual Studio produces,
// and this way the build needs no Windows SDK tool and no new dependency.
// packaging/windows/build.ps1 runs it before the build and removes the file
// after.
package main

import (
	"bytes"
	"encoding/binary"
	"flag"
	"fmt"
	"log"
	"os"
	"strconv"
	"strings"
	"unicode/utf16"
)

// Info is what the resource says. The names are those of ProAnima Brand
// (name.publisher, name.copyright); they are never translated.
type Info struct {
	Version string // "0.1.14"
	Year    int    // the year of the release, for the copyright line
}

const (
	company      = "ProAnima Studio"
	product      = "Nearspan"
	description  = "Nearspan service"
	internalName = "nearspan-core"
	fileName     = "nearspan-core.exe"

	langEnglishUS   = 0x0409
	codePageUnicode = 0x04b0 // 1200: the strings below are UTF-16
)

func main() {
	version := flag.String("version", "", "release version, e.g. 0.1.14")
	year := flag.Int("year", 0, "year of the release, for the copyright line")
	out := flag.String("out", "", "the .syso file to write")
	flag.Parse()
	if *version == "" || *year == 0 || *out == "" {
		flag.Usage()
		os.Exit(2)
	}
	object, err := Object(Info{Version: *version, Year: *year})
	if err != nil {
		log.Fatalf("nearspan-winres: %v", err)
	}
	if err := os.WriteFile(*out, object, 0o644); err != nil {
		log.Fatalf("nearspan-winres: %v", err)
	}
}

// Strings are the named values of the resource, in the order Windows lists
// them.
func (i Info) Strings() [][2]string {
	return [][2]string{
		{"CompanyName", company},
		{"FileDescription", description},
		{"FileVersion", i.Version},
		{"InternalName", internalName},
		{"LegalCopyright", fmt.Sprintf("© %d %s", i.Year, company)},
		{"OriginalFilename", fileName},
		{"ProductName", product},
		{"ProductVersion", i.Version},
	}
}

// numbers splits "0.1.14" into the four 16-bit parts Windows compares; the
// fourth is always zero, as in the installer and the app.
func numbers(version string) ([4]uint16, error) {
	var n [4]uint16
	parts := strings.Split(version, ".")
	if len(parts) != 3 {
		return n, fmt.Errorf("version %q: want three numbers", version)
	}
	for i, p := range parts {
		v, err := strconv.ParseUint(p, 10, 16)
		if err != nil {
			return n, fmt.Errorf("version %q: %w", version, err)
		}
		n[i] = uint16(v)
	}
	return n, nil
}

func wide(s string) []byte {
	units := append(utf16.Encode([]rune(s)), 0)
	b := make([]byte, 2*len(units))
	for i, u := range units {
		binary.LittleEndian.PutUint16(b[2*i:], u)
	}
	return b
}

func pad4(b []byte) []byte {
	for len(b)%4 != 0 {
		b = append(b, 0)
	}
	return b
}

// node is one block of a version resource: a header (its length, the length
// of its value, whether the value is text), a key, a value and child blocks,
// each part aligned to four bytes. valueLength is in characters for text and
// in bytes otherwise.
func node(key string, text bool, value []byte, valueLength int, children ...[]byte) []byte {
	b := make([]byte, 6)
	b = pad4(append(b, wide(key)...))
	b = append(b, value...)
	for _, child := range children {
		b = append(pad4(b), child...)
	}
	binary.LittleEndian.PutUint16(b[0:], uint16(len(b)))
	binary.LittleEndian.PutUint16(b[2:], uint16(valueLength))
	if text {
		binary.LittleEndian.PutUint16(b[4:], 1)
	}
	return b
}

// VersionInfo is the VS_VERSIONINFO structure for i.
func VersionInfo(i Info) ([]byte, error) {
	n, err := numbers(i.Version)
	if err != nil {
		return nil, err
	}
	var fixed bytes.Buffer
	ms, ls := uint32(n[0])<<16|uint32(n[1]), uint32(n[2])<<16|uint32(n[3])
	for _, v := range []uint32{
		0xfeef04bd, // signature
		0x00010000, // structure version
		ms, ls,     // file version
		ms, ls, // product version
		0x3f, 0, // flags mask, flags: a release build
		0x00040004, // VOS_NT_WINDOWS32
		1,          // VFT_APP
		0,          // subtype
		0, 0,       // date
	} {
		_ = binary.Write(&fixed, binary.LittleEndian, v)
	}

	var values [][]byte
	for _, kv := range i.Strings() {
		value := wide(kv[1])
		values = append(values, node(kv[0], true, value, len(value)/2))
	}
	table := node(fmt.Sprintf("%04x%04x", langEnglishUS, codePageUnicode), true, nil, 0, values...)
	translation := make([]byte, 4)
	binary.LittleEndian.PutUint16(translation[0:], langEnglishUS)
	binary.LittleEndian.PutUint16(translation[2:], codePageUnicode)
	return node("VS_VERSION_INFO", false, fixed.Bytes(), fixed.Len(),
		node("StringFileInfo", true, nil, 0, table),
		node("VarFileInfo", true, nil, 0, node("Translation", false, translation, len(translation))),
	), nil
}

// Object is a COFF object for windows/amd64 with the version resource of i
// in a .rsrc section.
func Object(i Info) ([]byte, error) {
	info, err := VersionInfo(i)
	if err != nil {
		return nil, err
	}
	const (
		rtVersion = 16
		dirSize   = 16 + 8 // a directory with one entry
		entryAt   = 3 * dirSize
		dataAt    = entryAt + 16
		subdir    = 0x80000000
	)
	// The resource tree: type (version) -> name (1) -> language -> the data.
	var section bytes.Buffer
	put := func(values ...any) {
		for _, v := range values {
			_ = binary.Write(&section, binary.LittleEndian, v)
		}
	}
	directory := func(id, to uint32) {
		put(uint32(0), uint32(0), uint16(0), uint16(0)) // characteristics, time, version
		put(uint16(0), uint16(1))                       // named entries, id entries
		put(id, to)
	}
	directory(rtVersion, subdir|dirSize)
	directory(1, subdir|2*dirSize)
	directory(langEnglishUS, entryAt)
	// The address of the data is relative to the image: the linker adds the
	// section's own address to this offset (the relocation below).
	put(uint32(dataAt), uint32(len(info)), uint32(0), uint32(0))
	section.Write(info)
	for section.Len()%8 != 0 {
		section.WriteByte(0)
	}

	const (
		headerSize        = 20
		sectionHeaderSize = 40
		relocationSize    = 10
		machineAMD64      = 0x8664
		relAddr32NB       = 3          // IMAGE_REL_AMD64_ADDR32NB
		initializedRead   = 0x40000040 // initialized data, readable
		storageStatic     = 3
	)
	name := [8]byte{'.', 'r', 's', 'r', 'c'}
	dataOffset := uint32(headerSize + sectionHeaderSize)
	relocationsOffset := dataOffset + uint32(section.Len())
	symbolsOffset := relocationsOffset + relocationSize

	var object bytes.Buffer
	write := func(values ...any) {
		for _, v := range values {
			_ = binary.Write(&object, binary.LittleEndian, v)
		}
	}
	// File header: one section, one symbol.
	write(uint16(machineAMD64), uint16(1), uint32(0), symbolsOffset, uint32(1), uint16(0), uint16(0))
	// Section header.
	write(name, uint32(0), uint32(0), uint32(section.Len()), dataOffset, relocationsOffset, uint32(0),
		uint16(1), uint16(0), uint32(initializedRead))
	object.Write(section.Bytes())
	// The one relocation: the data's address, against the section's symbol.
	write(uint32(entryAt), uint32(0), uint16(relAddr32NB))
	// Symbol table: the section itself; then an empty string table.
	write(name, uint32(0), int16(1), uint16(0), uint8(storageStatic), uint8(0))
	write(uint32(4))
	return object.Bytes(), nil
}
