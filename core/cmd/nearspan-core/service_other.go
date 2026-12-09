//go:build !windows

package main

import "errors"

func serviceCommand([]string) error {
	return errors.New("the service command is Windows-only; Android runs the core inside its VpnService")
}
