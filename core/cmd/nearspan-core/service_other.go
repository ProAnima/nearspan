//go:build !windows && (!linux || android)

package main

import "errors"

func serviceCommand([]string) error {
	return errors.New("the service command is for Windows and Linux; Android and Apple run the core inside their VPN")
}
