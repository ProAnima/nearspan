package mobile

import (
	tun "github.com/sagernet/sing-tun"
	"github.com/sagernet/sing/common/control"
	"github.com/sagernet/sing/common/logger"
	"github.com/sagernet/sing/common/x/list"
)

// defaultMonitor follows Android's default network through the platform's
// NetworkCallback, so sing-box rebinds when Wi-Fi and mobile data swap.
type defaultMonitor struct {
	w      *platformWrapper
	logger logger.Logger

	callbacks    list.List[tun.DefaultInterfaceUpdateCallback]
	myInterfaces []string
	initialized  bool
}

var (
	_ tun.DefaultInterfaceMonitor = (*defaultMonitor)(nil)
	_ NetworkListener             = (*defaultMonitor)(nil)
)

func (m *defaultMonitor) Start() error { return m.w.p.StartNetworkMonitor(m) }
func (m *defaultMonitor) Close() error { return m.w.p.CloseNetworkMonitor() }

func (m *defaultMonitor) DefaultInterface() *control.Interface {
	m.w.access.Lock()
	defer m.w.access.Unlock()
	return m.w.defaultInterface
}

func (m *defaultMonitor) OverrideAndroidVPN() bool { return false }
func (m *defaultMonitor) AndroidVPNEnabled() bool  { return false }

func (m *defaultMonitor) RegisterCallback(cb tun.DefaultInterfaceUpdateCallback) *list.Element[tun.DefaultInterfaceUpdateCallback] {
	m.w.access.Lock()
	defer m.w.access.Unlock()
	return m.callbacks.PushBack(cb)
}

func (m *defaultMonitor) UnregisterCallback(e *list.Element[tun.DefaultInterfaceUpdateCallback]) {
	m.w.access.Lock()
	defer m.w.access.Unlock()
	m.callbacks.Remove(e)
}

func (m *defaultMonitor) RegisterMyInterface(name string) {
	m.w.access.Lock()
	defer m.w.access.Unlock()
	m.myInterfaces = append(m.myInterfaces, name)
}

func (m *defaultMonitor) MyInterfaces() []string {
	m.w.access.Lock()
	defer m.w.access.Unlock()
	return m.myInterfaces
}

// UpdateDefaultInterface is called by the platform (on its own thread).
func (m *defaultMonitor) UpdateDefaultInterface(name string, index int32, expensive bool) {
	nm := m.w.networkManager
	if nm != nil {
		if err := nm.UpdateInterfaces(); err != nil && m.logger != nil {
			m.logger.Error("update interfaces: ", err)
		}
	}
	m.w.access.Lock()
	m.w.expensive = expensive
	if index < 0 || nm == nil {
		m.w.defaultInterface = nil
		m.initialized = true
		callbacks := m.callbacks.Array()
		m.w.access.Unlock()
		for _, cb := range callbacks {
			cb(nil, 0)
		}
		return
	}
	m.w.access.Unlock()
	iface, err := nm.InterfaceFinder().ByIndex(int(index))
	if err != nil {
		if m.logger != nil {
			m.logger.Error("find default interface ", name, ": ", err)
		}
		return
	}
	m.w.access.Lock()
	old := m.w.defaultInterface
	m.w.defaultInterface = iface
	if m.initialized && old != nil && old.Name == iface.Name && old.Index == iface.Index {
		m.w.access.Unlock()
		return
	}
	m.initialized = true
	callbacks := m.callbacks.Array()
	m.w.access.Unlock()
	for _, cb := range callbacks {
		cb(iface, 0)
	}
}
