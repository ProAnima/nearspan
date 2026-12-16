//go:build linux && !android

package wifi

import (
	"context"
	"errors"
	"fmt"
	"os/exec"
	"time"
)

// current asks NetworkManager (nmcli) which Wi-Fi network is in use. A
// computer without NetworkManager knows no Wi-Fi: trusted networks then
// never pause the VPN, as on a Windows server without the WLAN service.
func current() (Network, error) {
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, "nmcli", nmcliArgs...)
	// The C locale: the field values are NetworkManager's own words, never
	// translated.
	cmd.Env = []string{"LC_ALL=C", "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"}
	out, err := cmd.Output()
	if errors.Is(err, exec.ErrNotFound) {
		return Network{}, nil
	}
	if err != nil {
		var exit *exec.ExitError
		if errors.As(err, &exit) {
			// NetworkManager is not running, or no Wi-Fi device.
			return Network{}, nil
		}
		return Network{}, fmt.Errorf("wifi: nmcli: %w", err)
	}
	return parseNmcli(string(out)), nil
}
