// Package access is how a client finds the core's local API and proves who
// it is: an access file holds the port the API listens on and a bearer
// token, and the token tells the API who is calling.
//
// A core run by one person (`nearspan-core run`, Android, Apple) writes one
// file, <state>/api.json, readable by its owner only; its holder may do
// everything. The Windows service gives every user signed in to the
// computer a file of their own, %ProgramData%\Nearspan\access\<SID>.json,
// readable by that user only, with a token of their own (see Dir); the API
// then knows the user and whether they are an administrator.
//
// Every file is written after the API's port is bound, and every start
// issues new tokens: a token sent to another program that held the port
// while the core was down is worth nothing once the core is back.
package access

import (
	"crypto/rand"
	"crypto/subtle"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"
)

// DefaultPort is the port the core tries first, and the one a client uses
// when an access file names none (a core up to 0.5).
const DefaultPort = 47321

// FileName is the access file of a core run by one person, in its state
// folder.
const FileName = "api.json"

// LegacyTokenFile is where a core up to 0.5 kept its token (the whole
// file, no port). A newer core removes it.
const LegacyTokenFile = "api.token"

// File is the content of an access file.
type File struct {
	Port  int    `json:"port"`
	Token string `json:"token"`
}

// maxFile bounds what is read of an access file.
const maxFile = 4 << 10

// Parse reads an access file: {"port": N, "token": "..."}, or a bare token
// (a core up to 0.5: the port is then DefaultPort).
func Parse(data []byte) (File, error) {
	text := strings.TrimSpace(string(data))
	if text == "" {
		return File{}, errors.New("access: the file is empty")
	}
	if !strings.HasPrefix(text, "{") {
		if !tokenLike(text) {
			return File{}, errors.New("access: the file holds no token")
		}
		return File{Port: DefaultPort, Token: text}, nil
	}
	var f File
	if err := json.Unmarshal([]byte(text), &f); err != nil {
		return File{}, fmt.Errorf("access: %w", err)
	}
	if !tokenLike(f.Token) {
		return File{}, errors.New("access: the file holds no token")
	}
	if f.Port == 0 {
		f.Port = DefaultPort
	}
	if f.Port < 1 || f.Port > 65535 {
		return File{}, fmt.Errorf("access: port %d is out of range", f.Port)
	}
	return f, nil
}

// tokenLike: a token goes into an HTTP header, so nothing but printable
// ASCII without spaces.
func tokenLike(s string) bool {
	if s == "" || len(s) > 512 {
		return false
	}
	for _, c := range []byte(s) {
		if c <= ' ' || c > '~' {
			return false
		}
	}
	return true
}

// Read reads and parses an access file.
func Read(path string) (File, error) {
	f, err := os.Open(path)
	if err != nil {
		return File{}, err
	}
	defer f.Close()
	data, err := io.ReadAll(io.LimitReader(f, maxFile+1))
	if err != nil {
		return File{}, err
	}
	if len(data) > maxFile {
		return File{}, errors.New("access: the file is too large")
	}
	return Parse(data)
}

// NewToken returns a fresh random token (256 bits, hex).
func NewToken() (string, error) {
	buf := make([]byte, 32)
	if _, err := rand.Read(buf); err != nil {
		return "", err
	}
	return hex.EncodeToString(buf), nil
}

func (f File) encode() []byte {
	data, _ := json.Marshal(f)
	return append(data, '\n')
}

// WriteOwnerOnly writes the access file of a core run by one person: mode
// 0600 in the state folder, which only its owner reaches. The file is
// replaced in one step, so a client never reads half of it.
func WriteOwnerOnly(path string, f File) error {
	tmp, err := os.CreateTemp(filepath.Dir(path), ".api-*.tmp")
	if err != nil {
		return err
	}
	name := tmp.Name()
	defer os.Remove(name) // after a successful rename: nothing there
	// CreateTemp makes it 0600. Windows has no mode bits beyond read-only:
	// there the folder's access list (the user's own %LOCALAPPDATA%) keeps
	// others out.
	if _, err := tmp.Write(f.encode()); err != nil {
		tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	return os.Rename(name, path)
}

// Caller is who sent a request to the API.
type Caller struct {
	// SID and Name are the account of a user of the system service: on
	// Windows the SID and the account ("S-1-5-21-...", `PC\anna`), on Linux
	// the user id and the user name ("1000", "anna"). Empty for the one
	// user of a core run by one person.
	SID  string
	Name string
	// Admin: the user may do everything, also what changes the computer
	// beyond the VPN or gives out secrets. On Windows a member of
	// Administrators, also while UAC holds the membership back (they can
	// elevate anyway); on Linux root and the members of sudo, wheel or
	// admin, who can become root anyway.
	Admin bool
}

// Authorizer finds the caller a bearer token belongs to; false refuses
// the request.
type Authorizer interface {
	Caller(token string) (Caller, bool)
}

// Single is the one token of a core run by one person: its holder may do
// everything. An empty token accepts every request (a transport that is
// access-controlled already; tests).
type Single string

func (s Single) Caller(token string) (Caller, bool) {
	if s == "" {
		return Caller{Admin: true}, true
	}
	if subtle.ConstantTimeCompare([]byte(token), []byte(s)) != 1 {
		return Caller{}, false
	}
	return Caller{Admin: true}, true
}

// Nobody refuses every token: the Windows service when it could not write
// the users' access files. The VPN and the kill switch keep working.
type Nobody struct{}

func (Nobody) Caller(string) (Caller, bool) { return Caller{}, false }
