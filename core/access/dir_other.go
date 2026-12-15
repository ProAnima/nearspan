//go:build !windows

package access

// The access files are the Windows service's; elsewhere Dir keeps plain
// files of their owner, so its logic can be tested on any system.

func prepareDir(path string) error { return plainOps.prepare(path) }

func writeUserFile(path, sid string, data []byte) error { return plainOps.write(path, sid, data) }

// ServiceDir: the Windows service only.
func ServiceDir() string { return "" }

// OwnServiceFile: the Windows service only.
func OwnServiceFile() string { return "" }
