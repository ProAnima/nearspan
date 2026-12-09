package contract

import (
	"encoding/json"
	"os"
	"testing"
)

// The via addresses of an enrollment link: the app reads them by the same
// rule, and app/test/enroll_input_test.dart runs these examples too.
func TestIngressAddressExamples(t *testing.T) {
	data, err := os.ReadFile("testdata/addresses.json")
	if err != nil {
		t.Fatal(err)
	}
	var examples struct {
		Ingress []struct {
			In  string  `json:"in"`
			Out *string `json:"out"` // nil: refused
		} `json:"ingress"`
	}
	if err := json.Unmarshal(data, &examples); err != nil || len(examples.Ingress) == 0 {
		t.Fatalf("examples: %v", err)
	}
	for _, c := range examples.Ingress {
		got, ok := NormalizeIngress(c.In)
		switch {
		case c.Out == nil && ok:
			t.Errorf("%q: accepted as %q, want refused", c.In, got)
		case c.Out != nil && (!ok || got != *c.Out):
			t.Errorf("%q: %q %v, want %q", c.In, got, ok, *c.Out)
		}
	}
}
