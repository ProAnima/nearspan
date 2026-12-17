package killswitch

import (
	"fmt"
	"net"

	"github.com/ProAnima/nearspan/core/internal/wfp"
	"golang.zx2c4.com/wireguard/windows/tunnel/winipcfg"
)

// The filters live in the core's own WFP session: no other program removes
// them while it runs.
func platformHeld() func() bool { return nil }

func platformFunc() Func {
	return func(on bool, vpnInterfaces []string) error {
		if !on {
			wfp.Disable()
			return nil
		}
		var luids []uint64
		for _, vpnInterface := range vpnInterfaces {
			ifc, err := net.InterfaceByName(vpnInterface)
			if err != nil {
				return fmt.Errorf("kill switch: find %s: %w", vpnInterface, err)
			}
			luid, err := winipcfg.LUIDFromIndex(uint32(ifc.Index))
			if err != nil {
				return fmt.Errorf("kill switch: %s: %w", vpnInterface, err)
			}
			luids = append(luids, uint64(luid))
		}
		if err := wfp.Enable(luids, Permitted(), PermittedDNS()); err != nil {
			return fmt.Errorf("kill switch: %w", err)
		}
		return nil
	}
}
