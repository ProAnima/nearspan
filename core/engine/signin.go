package engine

import (
	"regexp"
	"strings"
)

// SignIn is how signing in to the private network last went.
type SignIn struct {
	// Error is why it did not work, "" when it did or was not tried.
	Error string
	// Refused: the network's server answered and wants another key. Without
	// it an Error means that the server was not reached, or is in trouble.
	Refused bool
}

// notRefusals begin the errors of a sign-in that say nothing about the key
// (third_party/tailscale/control/controlclient/direct.go): the server was
// not reached, could not be understood or asks to wait. Whatever else comes
// is the server's own word (RegisterResponse.Error).
var notRefusals = []string{
	"create control key request", "fetch control key", "getNoiseClient", "register request",
	"node registration rate limited", "getMachinePrivKey", "hostinfo", "internal server error",
	"context ", "invalid character", "unexpected end", "weird: ",
}

// refusedStatus is an HTTP answer about this machine or its key: any 4xx
// but "too slow" and "too often".
var refusedStatus = regexp.MustCompile(`^register request: http 4(\d\d):`)

// bothFamilies is how sing-box reports a name neither an IPv4 nor an IPv6
// address was found for: the same reason twice.
var bothFamilies = regexp.MustCompile(`\(exchange[46]: (.+) \| exchange[46]: .+\)$`)

func signIn(text string) SignIn {
	text = bothFamilies.ReplaceAllString(strings.TrimSpace(text), "$1")
	s := SignIn{Error: text}
	if m := refusedStatus.FindStringSubmatch(text); m != nil {
		s.Refused = m[1] != "08" && m[1] != "29"
		return s
	}
	for _, prefix := range notRefusals {
		if strings.HasPrefix(strings.ToLower(text), strings.ToLower(prefix)) {
			return s
		}
	}
	s.Refused = text != ""
	return s
}
