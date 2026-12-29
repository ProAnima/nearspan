package service

import (
	"encoding/json"
	"io"
	"os"
	"path/filepath"
	"strconv"
	"time"

	"github.com/ProAnima/nearspan/core/contract"
)

// The Windows installer asks about the usage statistics with a tick above
// "Install", on until the person takes it off (ProAnima Brand rule
// inst-statistics). It leaves the answer in setup-choice.json beside the
// programs before it starts the service, so the service takes it: the answer
// is the computer's, like every setting here, and the app finds the question
// answered when it opens. The language in the same file is the app's
// (app/lib/core/locale_controller.dart).

const (
	setupChoiceFile = "setup-choice.json"
	// The file holds a few short fields: anything larger is not the installer's.
	setupChoiceMax = 4096
)

// setupChoice is what the core takes from the file.
type setupChoice struct {
	// statistics is how the tick was left; nil when nobody saw it.
	statistics *bool
	// writtenAt (Unix seconds) names the choice: each is taken once.
	writtenAt int64
}

// TakeSetupChoice takes the choice the installer left in dir, the folder of
// the programs, unless it was taken before (LocalSettings.SetupHandoff). A
// tick left on is the yes of a person who was not asked yet, dated by the
// installation; an answer given in the app stays. A tick taken off turns the
// statistics off where they were on; where nobody answered, the app asks.
func (s *Service) TakeSetupChoice(dir string) error {
	choice, ok := readSetupChoice(dir)
	if !ok {
		return nil
	}
	off := false
	err := s.saveSettingsOnly(func(next *contract.LocalSettings) error {
		if choice.writtenAt == next.SetupHandoff {
			return errUnchanged
		}
		next.SetupHandoff = choice.writtenAt
		switch tick := choice.statistics; {
		case tick == nil:
		case *tick && next.StatisticsAsked == "":
			next.StatisticsEnabled = true
			next.StatisticsAsked = time.Unix(choice.writtenAt, 0).UTC().Format(time.DateOnly)
		case !*tick && next.StatsOn():
			next.StatisticsEnabled = false
			off = true
		}
		return nil
	})
	if err == nil && off && s.opts.OnStatsOff != nil {
		s.opts.OnStatsOff()
	}
	return err
}

func readSetupChoice(dir string) (setupChoice, bool) {
	path := filepath.Join(dir, setupChoiceFile)
	// A link is not followed: the installer writes a plain file.
	if info, err := os.Lstat(path); err != nil || !info.Mode().IsRegular() {
		return setupChoice{}, false
	}
	f, err := os.Open(path)
	if err != nil {
		return setupChoice{}, false
	}
	defer f.Close()
	text, err := io.ReadAll(io.LimitReader(f, setupChoiceMax+1))
	if err != nil {
		return setupChoice{}, false
	}
	return parseSetupChoice(text)
}

// parseSetupChoice takes the fields that make sense; without the time it was
// written the file is no choice.
func parseSetupChoice(text []byte) (setupChoice, bool) {
	var fields map[string]json.RawMessage
	if len(text) > setupChoiceMax || json.Unmarshal(text, &fields) != nil {
		return setupChoice{}, false
	}
	at, err := strconv.ParseInt(string(fields["written_at"]), 10, 64)
	if err != nil || at <= 0 {
		return setupChoice{}, false
	}
	choice := setupChoice{writtenAt: at}
	switch string(fields["statistics"]) {
	case "true", "false":
		on := string(fields["statistics"]) == "true"
		choice.statistics = &on
	}
	return choice, true
}
