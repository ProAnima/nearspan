// Package update keeps Nearspan current through ProAnima Hub: it
// asks the hub which release this install should run (the channel and the
// rollout are decided there), downloads that release's file, checks its
// signature against the key built into the core, and hands the verified
// file to the platform to install. The hub never holds a signing key: a
// file the release tool did not sign is never installed.
//
// The hub speaks Tauri's updater protocol, so a release carries a
// latest.json with one entry per platform ("windows-x86_64",
// "android-aarch64", ...): the file's URL and its minisign signature, the
// .sig file's text in base64.
package update

import (
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"regexp"
	"strconv"
	"strings"
	"time"

	"aead.dev/minisign"
)

// Manifest is a release's latest.json.
type Manifest struct {
	Version   string              `json:"version"`
	Notes     string              `json:"notes,omitempty"`
	PubDate   time.Time           `json:"pub_date"`
	Platforms map[string]Platform `json:"platforms"`
}

// Platform is one file of a release.
type Platform struct {
	// Signature is the minisign signature file's text, base64-encoded.
	Signature string `json:"signature"`
	URL       string `json:"url"`
}

// PlatformKey names a platform the way the hub and latest.json do.
func PlatformKey(target, arch string) string { return target + "-" + arch }

// ParseManifest reads a latest.json and checks its shape.
func ParseManifest(data []byte) (*Manifest, error) {
	var m Manifest
	if err := json.Unmarshal(data, &m); err != nil {
		return nil, fmt.Errorf("update: latest.json: %w", err)
	}
	if _, err := parseVersion(m.Version); err != nil {
		return nil, err
	}
	if len(m.Platforms) == 0 {
		return nil, errors.New("update: latest.json lists no platform")
	}
	return &m, nil
}

// SignatureText decodes a platform's signature into minisign's text form.
func (p Platform) SignatureText() ([]byte, error) {
	sig, err := base64.StdEncoding.DecodeString(strings.TrimSpace(p.Signature))
	if err != nil {
		return nil, fmt.Errorf("update: signature is not base64: %w", err)
	}
	var s minisign.Signature
	if err := s.UnmarshalText(sig); err != nil {
		return nil, fmt.Errorf("update: signature: %w", err)
	}
	return sig, nil
}

// EncodeSignature turns a .sig file's text into latest.json's form.
func EncodeSignature(sigText []byte) string { return base64.StdEncoding.EncodeToString(sigText) }

// version is major.minor.patch with an optional pre-release ("0.2.0-beta.1").
type version struct {
	nums [3]int
	pre  string
}

// versionShape is SemVer: the hub's version names a file in the update
// folder, so nothing else (a path separator, "..") may pass.
var versionShape = regexp.MustCompile(`^v?\d+\.\d+\.\d+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$`)

func parseVersion(s string) (version, error) {
	var v version
	s = strings.TrimSpace(s)
	if !versionShape.MatchString(s) {
		return v, fmt.Errorf("update: %q is not a version", s)
	}
	// Build metadata goes first (it may hold a "-" of its own) and plays no
	// part in the order: 1.0.0-rc.1+b2 is 1.0.0-rc.1.
	s, _, _ = strings.Cut(strings.TrimPrefix(s, "v"), "+")
	core, pre, _ := strings.Cut(s, "-")
	parts := strings.Split(core, ".")
	if len(parts) != 3 {
		return v, fmt.Errorf("update: %q is not a version", s)
	}
	for i, p := range parts {
		n, err := strconv.Atoi(p)
		if err != nil || n < 0 {
			return v, fmt.Errorf("update: %q is not a version", s)
		}
		v.nums[i] = n
	}
	v.pre = pre
	return v, nil
}

// Newer reports whether a is a later release than b. Versions that do not
// parse are never newer (a dev build is never offered anything either: see
// version.Released).
func Newer(a, b string) bool {
	va, errA := parseVersion(a)
	vb, errB := parseVersion(b)
	if errA != nil || errB != nil {
		return false
	}
	for i := range va.nums {
		if va.nums[i] != vb.nums[i] {
			return va.nums[i] > vb.nums[i]
		}
	}
	// 1.0.0 is newer than 1.0.0-beta.1; two pre-releases compare as text.
	switch {
	case va.pre == vb.pre:
		return false
	case va.pre == "":
		return true
	case vb.pre == "":
		return false
	default:
		return va.pre > vb.pre
	}
}

// MarshalManifest writes a latest.json.
func MarshalManifest(m *Manifest) ([]byte, error) {
	data, err := json.MarshalIndent(m, "", "  ")
	if err != nil {
		return nil, err
	}
	return append(data, '\n'), nil
}
