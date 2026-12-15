// Command nearspan-release signs Nearspan releases for auto-update.
//
//	nearspan-release keygen -dir %USERPROFILE%\.proanima
//	nearspan-release sign -key <file> -version 0.1.2 <installer> <apk>   writes <file>.sig
//	nearspan-release verify <installer> <apk>   checks them against the core's key
//	nearspan-release manifest -version 0.1.2 -notes notes.md -out latest.json \
//	    windows-x86_64=<url>=<file> android-aarch64=<url>=<file> ...
//
// The private key never leaves the release machine; the core carries the
// public key (core/update/defaults.go) and installs only what it signed.
package main

import (
	"crypto/rand"
	"errors"
	"flag"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"strings"
	"time"

	"aead.dev/minisign"

	"github.com/ProAnima/nearspan/core/update"
)

func main() {
	if len(os.Args) < 2 {
		usage()
	}
	var err error
	switch os.Args[1] {
	case "keygen":
		err = keygen(os.Args[2:])
	case "sign":
		err = sign(os.Args[2:])
	case "manifest":
		err = manifest(os.Args[2:])
	case "verify":
		err = verify(os.Args[2:])
	default:
		usage()
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, "nearspan-release:", err)
		os.Exit(1)
	}
}

func usage() {
	fmt.Fprintln(os.Stderr, "usage: nearspan-release keygen|sign|verify|manifest ...")
	os.Exit(2)
}

const keyName = "nearspan-update"

func keygen(args []string) error {
	fs := flag.NewFlagSet("keygen", flag.ExitOnError)
	dir := fs.String("dir", "", "folder for nearspan-update.key and nearspan-update.pub")
	_ = fs.Parse(args)
	if *dir == "" {
		return errors.New("-dir is required")
	}
	priv := filepath.Join(*dir, keyName+".key")
	pub := filepath.Join(*dir, keyName+".pub")
	for _, p := range []string{priv, pub} {
		if _, err := os.Stat(p); err == nil {
			return fmt.Errorf("%s exists: a new key would orphan every installed copy", p)
		}
	}
	if err := os.MkdirAll(*dir, 0o700); err != nil {
		return err
	}
	publicKey, privateKey, err := minisign.GenerateKey(rand.Reader)
	if err != nil {
		return err
	}
	privText, err := privateKey.MarshalText()
	if err != nil {
		return err
	}
	pubText, err := publicKey.MarshalText()
	if err != nil {
		return err
	}
	if err := os.WriteFile(priv, privText, 0o600); err != nil {
		return err
	}
	if err := os.WriteFile(pub, pubText, 0o644); err != nil {
		return err
	}
	fmt.Println("public key:", publicKey.String())
	fmt.Println("private key:", priv, "(back it up; never commit it)")
	return nil
}

func loadKey(path string) (minisign.PrivateKey, error) {
	var key minisign.PrivateKey
	text, err := os.ReadFile(path)
	if err != nil {
		return key, err
	}
	if minisign.IsEncrypted(text) {
		return key, errors.New("an encrypted key is not supported here")
	}
	return key, key.UnmarshalText(text)
}

func sign(args []string) error {
	fs := flag.NewFlagSet("sign", flag.ExitOnError)
	keyPath := fs.String("key", "", "the private key file")
	ver := fs.String("version", "", "release version, e.g. 0.1.2 (signed with each file)")
	_ = fs.Parse(args)
	if *keyPath == "" || *ver == "" || fs.NArg() == 0 {
		return errors.New("usage: sign -key <file> -version V <file>...")
	}
	if strings.ContainsAny(*ver, " \t\r\n") {
		return fmt.Errorf("-version %q: not a version", *ver)
	}
	key, err := loadKey(*keyPath)
	if err != nil {
		return err
	}
	for _, path := range fs.Args() {
		f, err := os.Open(path)
		if err != nil {
			return err
		}
		reader := minisign.NewReader(f)
		_, err = io.Copy(io.Discard, reader)
		f.Close()
		if err != nil {
			return err
		}
		// The trusted comment is covered by the signature: the core installs
		// the file only as this version and under this name, whatever
		// latest.json says (sec-upd-downgrade).
		trusted := fmt.Sprintf("timestamp:%d\tfile:%s\tversion:%s", time.Now().Unix(), filepath.Base(path), *ver)
		sig := reader.SignWithComments(key, trusted, "signature from Nearspan release key")
		if err := os.WriteFile(path+".sig", sig, 0o644); err != nil {
			return err
		}
		fmt.Println("signed", path)
	}
	return nil
}

// manifest writes latest.json: platform=url=file, the signature read from
// file.sig (and checked against the key it came from is the core's job).
func manifest(args []string) error {
	fs := flag.NewFlagSet("manifest", flag.ExitOnError)
	ver := fs.String("version", "", "release version, e.g. 0.1.2")
	notesPath := fs.String("notes", "", "release notes file (Markdown)")
	out := fs.String("out", "latest.json", "output file")
	_ = fs.Parse(args)
	if *ver == "" || fs.NArg() == 0 {
		return errors.New("usage: manifest -version V [-notes F] [-out latest.json] platform=url=file ...")
	}
	m := update.Manifest{Version: *ver, PubDate: time.Now().UTC().Truncate(time.Second), Platforms: map[string]update.Platform{}}
	if *notesPath != "" {
		notes, err := os.ReadFile(*notesPath)
		if err != nil {
			return err
		}
		m.Notes = strings.TrimSpace(string(notes))
	}
	for _, arg := range fs.Args() {
		platform, rest, ok1 := strings.Cut(arg, "=")
		i := strings.LastIndex(rest, "=")
		if !ok1 || i < 0 {
			return fmt.Errorf("%q: want platform=url=file", arg)
		}
		url, file := rest[:i], rest[i+1:]
		sig, err := os.ReadFile(file + ".sig")
		if err != nil {
			return fmt.Errorf("%s: sign it first: %w", file, err)
		}
		m.Platforms[platform] = update.Platform{URL: url, Signature: update.EncodeSignature(sig)}
	}
	data, err := update.MarshalManifest(&m)
	if err != nil {
		return err
	}
	return os.WriteFile(*out, data, 0o644)
}

// verify checks each file's .sig against the public key built into the core
// (update.PublicKey): a release signed with any other key would be refused
// by every installed copy.
func verify(args []string) error {
	if len(args) == 0 {
		return errors.New("usage: verify <file>...")
	}
	var pub minisign.PublicKey
	if err := pub.UnmarshalText([]byte(update.PublicKey)); err != nil {
		return err
	}
	for _, path := range args {
		sig, err := os.ReadFile(path + ".sig")
		if err != nil {
			return err
		}
		f, err := os.Open(path)
		if err != nil {
			return err
		}
		reader := minisign.NewReader(f)
		_, err = io.Copy(io.Discard, reader)
		f.Close()
		if err != nil {
			return err
		}
		if !reader.Verify(pub, sig) {
			return fmt.Errorf("%s: the signature does not match the core's built-in key", path)
		}
		fmt.Println("verified", path)
	}
	return nil
}
