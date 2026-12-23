package service

import (
	"context"
	"crypto/rand"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"log"
	"os"
	"time"

	"github.com/ProAnima/nearspan/core/contract"
)

// A copied server. A virtual machine or a container cloned after it joined
// the private network carries the original's identity: the relay's token and
// the node key. Two machines with one key take the address from each other
// every few seconds, and neither can be reached. So a server install keeps
// what tells its machine from others (machineFile) and compares it at every
// start: on a copy the private network stays down and nothing is asked of
// the relay in the original's name, until the copy joins with a key of its
// own (Enroll, SetNetwork) or an administrator says that this is the same
// machine after all, with new hardware (ConfirmMachine).

// machineFile holds the salted hashes of the ids of the machine this state
// belongs to: enough to compare, nothing to read.
const machineFile = "machine.json"

// ErrMachineCopied: the state came here with a copy of another machine.
var ErrMachineCopied = errors.New("service: this machine is a copy of one that is in the private network already: " +
	"join it with a key of its own")

type machineState struct {
	Salt string            `json:"salt"`
	IDs  map[string]string `json:"ids"`
}

func machineHash(salt, name, value string) string {
	sum := sha256.Sum256([]byte(salt + "\n" + name + "\n" + value))
	return hex.EncodeToString(sum[:])
}

func (s *Service) machineIDs() map[string]string {
	if s.opts.MachineIDs == nil {
		return nil
	}
	return s.opts.MachineIDs()
}

// hasIdentity: this state holds something a second machine must not use.
// Called from New, before anything else runs.
func (s *Service) hasIdentity() bool {
	return s.enroll.device != nil || s.server != nil ||
		(s.local.Network != nil && s.local.Network.Kind != contract.NetworkNone)
}

// checkMachine compares the machine with the one the state was kept on.
// Any id that differs tells a copy: Proxmox gives a cloned virtual machine
// another hardware id and leaves /etc/machine-id as it was, a cloned
// container gets another machine-id and has no hardware id of its own. An
// id that cannot be read now, or was not known before, says nothing.
func (s *Service) checkMachine() {
	ids := s.machineIDs()
	if len(ids) == 0 {
		return
	}
	saved, ok := s.loadMachine()
	if ok && s.hasIdentity() {
		known := true
		for name, value := range ids {
			hash, had := saved.IDs[name]
			switch {
			case !had:
				known = false
			case hash != machineHash(saved.Salt, name, value):
				log.Printf("service: this machine is a copy (another %s): the private network stays down until it joins with a key of its own", name)
				s.machineCopied.Store(true)
				return
			}
		}
		if known {
			return
		}
	}
	if err := s.keepMachine(); err != nil {
		log.Printf("service: %s: %v", machineFile, err)
	}
}

func (s *Service) loadMachine() (machineState, bool) {
	var saved machineState
	data, err := os.ReadFile(s.path(machineFile))
	if err != nil {
		return saved, false
	}
	if err := json.Unmarshal(data, &saved); err != nil || saved.Salt == "" {
		log.Printf("service: %s could not be read; written anew", machineFile)
		return machineState{}, false
	}
	return saved, true
}

// keepMachine makes this machine the one the state belongs to.
func (s *Service) keepMachine() error {
	ids := s.machineIDs()
	if len(ids) > 0 {
		var salt [16]byte
		if _, err := rand.Read(salt[:]); err != nil {
			return err
		}
		next := machineState{Salt: hex.EncodeToString(salt[:]), IDs: map[string]string{}}
		for name, value := range ids {
			next.IDs[name] = machineHash(next.Salt, name, value)
		}
		data, err := json.MarshalIndent(next, "", "  ")
		if err != nil {
			return err
		}
		if err := writeFile(s.path(machineFile), data); err != nil {
			return err
		}
	}
	s.machineCopied.Store(false)
	return nil
}

// ConfirmMachine: an administrator says that this is the machine that
// joined, whatever changed about it (a new board, a restored backup). The
// private network comes back with the identity it had.
func (s *Service) ConfirmMachine() error {
	if !s.machineCopied.Load() {
		return nil
	}
	if err := s.keepMachine(); err != nil {
		return err
	}
	log.Print("service: an administrator confirmed that this is the same machine")
	s.mu.Lock()
	s.meshRetry = time.Time{}
	s.mu.Unlock()
	s.pokeSupervisor()
	s.requestRefresh()
	return nil
}

// forgetOriginal drops everything a copied machine brought from the
// original before it joins a network as itself, the install id too. Caller
// holds enroll.applying.
func (s *Service) forgetOriginal(ctx context.Context) error {
	if err := s.leaveNetworks(ctx); err != nil {
		return err
	}
	if s.opts.OnErase != nil {
		s.opts.OnErase()
	}
	return nil
}
