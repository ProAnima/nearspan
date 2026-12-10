package contract

import "testing"

// Statistics go to the hub only after the person was asked and agreed
// (ProAnima Brand rules stat-consent and set-defaults).
func TestStatsOnOnlyAfterConsent(t *testing.T) {
	cases := []struct {
		asked, off, want bool
	}{
		{false, false, false}, // never asked: nothing goes
		{false, true, false},
		{true, true, false}, // asked, said no
		{true, false, true}, // asked, said yes
	}
	for _, c := range cases {
		s := LocalSettings{StatsAsked: c.asked, NoStats: c.off}
		if got := s.StatsOn(); got != c.want {
			t.Errorf("asked=%v off=%v: StatsOn() = %v, want %v", c.asked, c.off, got, c.want)
		}
	}
}
