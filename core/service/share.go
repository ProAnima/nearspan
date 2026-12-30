package service

import (
	"fmt"
	"strings"

	"rsc.io/qr"

	"github.com/ProAnima/nearspan/core/links"
)

// ShareInfo is what the app shows to pass an own route (or a subscription)
// on to another device.
type ShareInfo struct {
	Label string `json:"label"`
	// Link is the share link (the .conf text for WireGuard and AmneziaWG,
	// the URL for a subscription). It holds the server's secret.
	Link string `json:"link"`
	// QR is Link as a QR code, row by row: '1' is a dark module. Empty when
	// the link is too long for a code.
	QR []string `json:"qr"`
}

// Share returns the link and the QR code of one of the user's own routes
// (by id) or of a subscription (by its id or its URL).
func (s *Service) Share(routeID, subscription string) (ShareInfo, error) {
	local := s.Settings()
	if subscription != "" {
		for _, sub := range local.Subscriptions {
			if isSubscription(sub, subscription) {
				return shareInfo(sub.URL, sub.URL), nil
			}
		}
		return ShareInfo{}, fmt.Errorf("subscription not found")
	}
	for _, r := range local.ExtraRoutes {
		if r.ID != routeID {
			continue
		}
		link := r.Link
		// An Amnezia key is long and only Amnezia reads it: share the
		// config inside. A route without a link gets one written.
		if link == "" || strings.HasPrefix(strings.ToLower(link), "vpn://") {
			route, err := r.Route()
			if err != nil {
				return ShareInfo{}, err
			}
			if link, err = links.Format(route); err != nil {
				return ShareInfo{}, err
			}
		}
		return shareInfo(r.Label, link), nil
	}
	return ShareInfo{}, fmt.Errorf("route %q not found", routeID)
}

func shareInfo(label, link string) ShareInfo {
	info := ShareInfo{Label: label, Link: link, QR: []string{}}
	// The lowest error correction: a code on a screen is not damaged, and
	// fewer modules scan better from a small window.
	code, err := qr.Encode(link, qr.L)
	if err != nil {
		return info
	}
	row := make([]byte, code.Size)
	for y := 0; y < code.Size; y++ {
		for x := range row {
			row[x] = '0'
			if code.Black(x, y) {
				row[x] = '1'
			}
		}
		info.QR = append(info.QR, string(row))
	}
	return info
}
