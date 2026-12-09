package rdp

import (
	"context"
	"sync"
	"time"
)

// Cached wraps a Manager so Status is worked out at most once per ttl for
// each user. On Windows a status check starts PowerShell twice plus netsh
// and sc (about two seconds of work), and the app asks every two seconds:
// uncached, the core never stopped spawning processes and every refresh of
// the app waited for it. Allow, Disallow and CloseBuiltin drop the cache, so
// the app sees its own change at once; a change made outside the app shows
// within ttl.
func Cached(m Manager, ttl time.Duration) Manager {
	return &cached{Manager: m, ttl: ttl, now: time.Now, entries: map[string]cacheEntry{}}
}

type cached struct {
	Manager
	ttl time.Duration
	now func() time.Time

	// mu is held while a status is worked out, so callers arriving meanwhile
	// wait for that answer instead of starting their own.
	mu      sync.Mutex
	entries map[string]cacheEntry
}

type cacheEntry struct {
	st  Status
	at  time.Time
	err error
}

func (c *cached) Status(ctx context.Context, user string) (Status, error) {
	c.mu.Lock()
	defer c.mu.Unlock()
	if e, ok := c.entries[user]; ok && c.now().Sub(e.at) < c.ttl {
		return e.st, e.err
	}
	st, err := c.Manager.Status(ctx, user)
	if ctx.Err() != nil {
		// The caller gave up: do not keep a half-done answer.
		return st, err
	}
	c.entries[user] = cacheEntry{st: st, at: c.now(), err: err}
	return st, err
}

func (c *cached) forget() {
	c.mu.Lock()
	clear(c.entries)
	c.mu.Unlock()
}

func (c *cached) Allow(ctx context.Context, user string) error {
	defer c.forget()
	return c.Manager.Allow(ctx, user)
}

func (c *cached) Disallow(ctx context.Context) error {
	defer c.forget()
	return c.Manager.Disallow(ctx)
}

func (c *cached) CloseBuiltin(ctx context.Context) error {
	defer c.forget()
	return c.Manager.CloseBuiltin(ctx)
}
