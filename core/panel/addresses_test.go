package panel

import (
	"encoding/json"
	"errors"
	"os"
	"testing"
)

// A relay's server address: the app checks it by the same rule before it
// asks the core, and app/test/enroll_input_test.dart runs these examples too.
func TestServerAddressExamples(t *testing.T) {
	data, err := os.ReadFile("../contract/testdata/addresses.json")
	if err != nil {
		t.Fatal(err)
	}
	var examples struct {
		Server []struct {
			In  string  `json:"in"`
			Out *string `json:"out"` // nil: refused
		} `json:"server"`
	}
	if err := json.Unmarshal(data, &examples); err != nil || len(examples.Server) == 0 {
		t.Fatalf("examples: %v", err)
	}
	for _, c := range examples.Server {
		got, err := NormalizeBase(c.In)
		switch {
		case c.Out == nil && err == nil:
			t.Errorf("%q: accepted as %q, want refused", c.In, got)
		case c.Out == nil && !errors.Is(err, ErrInvalidBase) && !errors.Is(err, ErrNoBase):
			t.Errorf("%q: %v, want ErrInvalidBase or ErrNoBase", c.In, err)
		case c.Out != nil && (err != nil || got != *c.Out):
			t.Errorf("%q: %q %v, want %q", c.In, got, err, *c.Out)
		}
		// A base the client accepted is one it can use.
		if err == nil {
			if verr := ValidateBase(got); verr != nil {
				t.Errorf("%q: normalised to %q, which ValidateBase refuses: %v", c.In, got, verr)
			}
		}
	}
}
