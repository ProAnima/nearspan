package awg

import (
	"strings"
	"testing"

	upstream "github.com/amnezia-vpn/amneziawg-go/device/awg"
)

// What amneziawg-go does with a template, without taking the test down.
func upstreamParse(template string) (panicked bool, err error) {
	defer func() {
		if recover() != nil {
			panicked = true
		}
	}()
	_, err = upstream.Parse("i1", template)
	return false, err
}

// Every template the grammar lets through is one amneziawg-go parses, and
// what makes its parser panic never gets past the grammar.
func TestTemplateGrammarKeepsTheParserAlive(t *testing.T) {
	for _, template := range []string{
		"<b 0xc2000000011419fa>", "<b 0XC2><r 16>", "<r 1000>", "<r 0>", "<c>", "<t>", "<wt 5000>",
		"<b 0x01><c><t><r 32><wt 10><b 0xff>", "<b 0x" + strings.Repeat("ab", 1200) + ">",
	} {
		if !validTemplate(template) {
			t.Errorf("%q is a template", template)
			continue
		}
		if panicked, err := upstreamParse(template); panicked || err != nil {
			t.Errorf("%q passes the grammar and amneziawg-go does not take it: panic=%v %v", template, panicked, err)
		}
	}
	crashes := 0
	for _, template := range []string{
		"<1>", "<r -1>", "<r 1001>", "<r>", "<wt 5001>", "<wt -5>", "<b 0x>", "<b 0xzz>", "<b c2>", "<x 1>", "<>", "<c><c>", "<t><t>",
		"plain text", "<b 0x01", "b 0x01>", "<b 0x01>trailing", "<b 0x01> <r 5>", "<wr>", "<c 1>", "<r 5><1>", "<->", "< >",
	} {
		if validTemplate(template) {
			t.Errorf("%q is not a template", template)
		}
		if panicked, _ := upstreamParse(template); panicked {
			crashes++
		}
	}
	// The reason for the grammar: the day upstream stops panicking, this
	// says so (the grammar stays either way).
	t.Logf("amneziawg-go panics on %d of the refused templates", crashes)

	bad := Params{I1: "<1>"}
	if err := bad.check(); err == nil {
		t.Fatal("an outbound with such a template must not be built")
	}
	for name, p := range map[string]Params{
		"jc":         {Jc: 5000},
		"jmax":       {Jmin: 10, Jmax: 70000},
		"jmin, jmax": {Jmin: 80, Jmax: 70},
		"h1":         {H1: "1\npublic_key=00"},
	} {
		if err := p.check(); err == nil {
			t.Errorf("%s: must not be built", name)
		}
	}
	if err := (Params{Jc: 200, Jmin: 40, Jmax: 1400, S1: 15, H1: "100-200", I1: "<b 0x01><r 16>"}).check(); err != nil {
		t.Fatalf("a route that worked goes on working: %v", err)
	}
}
