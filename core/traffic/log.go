// Package traffic keeps the on-device traffic log (requirement T5): which
// app went where, by which path, why, how much and how it ended. Records stay
// in memory on the device only, bounded by count and age.
package traffic

import (
	"context"
	"net"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing-tun"
	"github.com/sagernet/sing/common/bufio"
	N "github.com/sagernet/sing/common/network"
)

// Record is one connection as the UI shows it.
type Record struct {
	ID      uint64    `json:"id"`
	Start   time.Time `json:"start"`
	End     time.Time `json:"end,omitempty"`
	App     string    `json:"app"`
	Dest    string    `json:"dest"`
	Network string    `json:"network"`
	// Path is the outbound actually used: a route id, "direct" or "mesh".
	Path string `json:"path"`
	// Rule is the matched routing rule, empty for the default route.
	Rule string `json:"rule,omitempty"`
	Up   int64  `json:"up"`
	Down int64  `json:"down"`
}

type entry struct {
	rec      Record
	up, down atomic.Int64
	ended    atomic.Bool
	endMu    sync.Mutex
}

// PathResolver maps an outbound tag to what the user sees; the engine uses it
// to turn the "proxy" selector into the currently selected route.
type PathResolver func(outboundTag string) string

// Log is a bounded in-memory traffic log. It implements
// adapter.ConnectionTracker so sing-box feeds it directly.
type Log struct {
	mu        sync.Mutex
	entries   []*entry
	nextID    uint64
	capacity  int
	retention time.Duration
	now       func() time.Time
	resolve   atomic.Pointer[PathResolver]
	onClose   atomic.Pointer[func(Record)]
}

var _ adapter.ConnectionTracker = (*Log)(nil)

// New creates a log holding at most capacity records no older than retention.
func New(capacity int, retention time.Duration, now func() time.Time) *Log {
	if now == nil {
		now = time.Now
	}
	return &Log{capacity: capacity, retention: retention, now: now}
}

// SetOnClose installs a listener called once for every connection that
// ends, with its final byte counts. It runs on the connection's goroutine
// and must not block.
func (l *Log) SetOnClose(fn func(Record)) { l.onClose.Store(&fn) }

// SetPathResolver installs the resolver used for new records.
func (l *Log) SetPathResolver(r PathResolver) { l.resolve.Store(&r) }

func (l *Log) open(metadata adapter.InboundContext, rule adapter.Rule, outbound adapter.Outbound) *entry {
	path := ""
	if outbound != nil {
		path = outbound.Tag()
		if r := l.resolve.Load(); r != nil {
			path = (*r)(path)
		}
	}
	dest := metadata.Domain
	if dest == "" {
		dest = metadata.Destination.AddrString()
	}
	e := &entry{rec: Record{
		Start:   l.now(),
		App:     appName(metadata.ProcessInfo),
		Dest:    dest,
		Network: metadata.Network,
		Path:    path,
	}}
	if rule != nil {
		e.rec.Rule = rule.String()
	}

	l.mu.Lock()
	defer l.mu.Unlock()
	l.nextID++
	e.rec.ID = l.nextID
	l.entries = append(l.entries, e)
	l.trimLocked()
	return e
}

func (l *Log) close(e *entry) {
	if e.ended.Swap(true) {
		return
	}
	e.endMu.Lock()
	e.rec.End = l.now()
	rec := e.rec
	e.endMu.Unlock()
	if fn := l.onClose.Load(); fn != nil {
		rec.Up, rec.Down = e.up.Load(), e.down.Load()
		(*fn)(rec)
	}
}

// Clear forgets every connection (the person deleted their data). The ids
// go on growing, so a reader's cursor (Since) stays good.
func (l *Log) Clear() {
	l.mu.Lock()
	l.entries = nil
	l.mu.Unlock()
}

// trimLocked enforces the capacity and retention bounds.
func (l *Log) trimLocked() {
	cut := 0
	if over := len(l.entries) - l.capacity; over > 0 {
		cut = over
	}
	if l.retention > 0 {
		limit := l.now().Add(-l.retention)
		for cut < len(l.entries) && l.entries[cut].rec.Start.Before(limit) {
			cut++
		}
	}
	if cut > 0 {
		l.entries = append([]*entry(nil), l.entries[cut:]...)
	}
}

// Received is how many bytes have come back so far over the connections in
// the log that took path, the live ones included. It only grows while
// something answers through that path (records that age out of the log can
// make it shrink), which is what the failover's passive signal asks.
func (l *Log) Received(path string) int64 {
	l.mu.Lock()
	entries := append([]*entry(nil), l.entries...)
	l.mu.Unlock()
	var total int64
	for _, e := range entries {
		// rec.Path is set once, before the entry is shared.
		if e.rec.Path == path {
			total += e.down.Load()
		}
	}
	return total
}

// Since returns copies of records with ID > since, oldest first. Active
// records are included with their live byte counters.
func (l *Log) Since(since uint64) []Record {
	l.mu.Lock()
	l.trimLocked()
	entries := append([]*entry(nil), l.entries...)
	l.mu.Unlock()

	out := make([]Record, 0, len(entries))
	for _, e := range entries {
		if e.rec.ID <= since && e.ended.Load() {
			continue
		}
		e.endMu.Lock()
		r := e.rec
		e.endMu.Unlock()
		r.Up, r.Down = e.up.Load(), e.down.Load()
		out = append(out, r)
	}
	sort.Slice(out, func(i, j int) bool { return out[i].ID < out[j].ID })
	return out
}

// RoutedConnection wraps a TCP connection to count bytes and mark its end.
func (l *Log) RoutedConnection(_ context.Context, conn net.Conn, metadata adapter.InboundContext, rule adapter.Rule, outbound adapter.Outbound) net.Conn {
	e := l.open(metadata, rule, outbound)
	// conn is the client side: reading from it is upload, writing is download.
	counted := bufio.NewCounterConn(conn,
		[]N.CountFunc{func(n int64) { e.up.Add(n) }},
		[]N.CountFunc{func(n int64) { e.down.Add(n) }})
	return &trackedConn{CounterConn: counted, done: func() { l.close(e) }}
}

// RoutedPacketConnection wraps a UDP association the same way.
func (l *Log) RoutedPacketConnection(_ context.Context, conn N.PacketConn, metadata adapter.InboundContext, rule adapter.Rule, outbound adapter.Outbound) N.PacketConn {
	e := l.open(metadata, rule, outbound)
	counted := bufio.NewCounterPacketConn(conn,
		[]N.CountFunc{func(n int64) { e.up.Add(n) }},
		[]N.CountFunc{func(n int64) { e.down.Add(n) }})
	return &trackedPacketConn{CounterPacketConn: counted, done: func() { l.close(e) }}
}

// RoutedFlow tracks a flow handled inside the TUN stack.
func (l *Log) RoutedFlow(_ context.Context, metadata adapter.InboundContext, rule adapter.Rule, outbound adapter.Outbound) tun.FlowTracker {
	return &flowTracker{e: l.open(metadata, rule, outbound), l: l}
}

type trackedConn struct {
	*bufio.CounterConn
	once sync.Once
	done func()
}

func (c *trackedConn) Close() error {
	c.once.Do(c.done)
	return c.CounterConn.Close()
}

type trackedPacketConn struct {
	*bufio.CounterPacketConn
	once sync.Once
	done func()
}

func (c *trackedPacketConn) Close() error {
	c.once.Do(c.done)
	return c.CounterPacketConn.Close()
}

type flowTracker struct {
	e *entry
	l *Log
}

func (f *flowTracker) AttachFlow(tun.FlowHandle)     {}
func (f *flowTracker) CountForward(n int)            { f.e.up.Add(int64(n)) }
func (f *flowTracker) CountReverse(n int)            { f.e.down.Add(int64(n)) }
func (f *flowTracker) FlowEstablished()              {}
func (f *flowTracker) CloseFlow(tun.FlowCloseReason) { f.l.close(f.e) }

// appName shows the executable name on Windows and the package on Android.
func appName(owner *adapter.ConnectionOwner) string {
	if owner == nil {
		return ""
	}
	if len(owner.AndroidPackageNames) > 0 {
		return owner.AndroidPackageNames[0]
	}
	if owner.ProcessPath != "" {
		return filepath.Base(strings.ReplaceAll(owner.ProcessPath, `\`, "/"))
	}
	return ""
}
