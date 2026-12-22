#!/bin/sh
# Packs the core alone, for a machine without a screen, into
# nearspan-server_<version>_amd64.deb and nearspan-server-<version>-1.x86_64.rpm
# (docs/server.md). Runs in the image of the Dockerfile next to it;
# packaging/linux/build.ps1 builds the cores and starts it with
#   /src  the repository (read only)
#   /out  build/linux: core-server-deb/nearspan-core,
#         core-server-rpm/nearspan-core and THIRD-PARTY-LICENSES.txt in, the
#         packages out
#   VERSION  from app/pubspec.yaml
#
# Both packages install the same files:
#   /opt/nearspan-server/nearspan-core
#   /usr/bin/nearspan-core
#   /usr/lib/systemd/system/nearspan-server.service
#   the licences of Nearspan and of what the core is built from
# The state is in /var/lib/nearspan-server. All names differ from the desktop
# package's on purpose: its scripts stop nearspan.service and delete
# /var/lib/nearspan when it is replaced by this one.
# The cores differ only in the package they update with (core/update:
# linux-x86_64-server-deb or linux-x86_64-server-rpm in latest.json).
set -eu

: "${VERSION:?}"
case "$VERSION" in *[!0-9.]*|'') echo "bad VERSION $VERSION" >&2; exit 1 ;; esac

src=/src
out=/out
pkg=$src/packaging/linux/server
work=/work
name=nearspan-server
maintainer='ProAnima <info@proanima.net>'
summary='The Nearspan private network for servers, without a VPN or a window'

for f in "$out/core-server-deb/nearspan-core" "$out/core-server-rpm/nearspan-core" "$out/THIRD-PARTY-LICENSES.txt"; do
  [ -s "$f" ] || { echo "no $f" >&2; exit 1; }
done

rm -rf "$work"
mkdir -p "$work"

# stage <server-deb|server-rpm> <root>: the installed files under root.
stage() {
  root=$2
  install -d "$root/usr/bin"
  install -D -m 0755 "$out/core-$1/nearspan-core" "$root/opt/$name/nearspan-core"
  ln -s "/opt/$name/nearspan-core" "$root/usr/bin/nearspan-core"
  install -D -m 0644 "$pkg/$name.service" "$root/usr/lib/systemd/system/$name.service"
  # Nothing in the tree is writable by anyone but root.
  chmod -R go-w "$root"
}

echo "Packing the .deb..."
deb=$work/deb
stage server-deb "$deb"
install -D -m 0644 "$src/LICENSE" "$deb/usr/share/doc/$name/copyright"
install -D -m 0644 "$out/THIRD-PARTY-LICENSES.txt" "$deb/usr/share/doc/$name/THIRD-PARTY-LICENSES.txt"
install -d "$deb/DEBIAN"
for s in postinst prerm postrm; do install -m 0755 "$pkg/deb/$s" "$deb/DEBIAN/$s"; done
cat > "$deb/DEBIAN/control" <<CONTROL
Package: $name
Version: $VERSION
Architecture: amd64
Maintainer: $maintainer
Installed-Size: $(du -sk --exclude=DEBIAN "$deb" | cut -f1)
Depends: systemd
Conflicts: nearspan
Section: net
Priority: optional
Homepage: https://github.com/ProAnima/nearspan
Description: $summary
 Joins a server, a hypervisor, a virtual machine or a container to the
 private network of your devices with one command (nearspan-core join). It
 never starts a VPN or a kill switch and leaves the default route and the
 system's DNS alone. On a computer with a desktop install the package
 nearspan instead.
CONTROL
dpkg-deb --root-owner-group -Zxz --build "$deb" "$out/${name}_${VERSION}_amd64.deb"

echo "Packing the .rpm..."
rpmroot=$work/rpmroot
stage server-rpm "$rpmroot"
install -D -m 0644 "$src/LICENSE" "$rpmroot/usr/share/licenses/$name/LICENSE"
install -D -m 0644 "$out/THIRD-PARTY-LICENSES.txt" "$rpmroot/usr/share/licenses/$name/THIRD-PARTY-LICENSES.txt"
top=$work/rpmbuild
mkdir -p "$top/SPECS"
sed -e "s|@VERSION@|$VERSION|g" -e "s|@ROOT@|$rpmroot|g" -e "s|@SUMMARY@|$summary|g" \
  "$pkg/rpm/$name.spec" > "$top/SPECS/$name.spec"
rpmbuild -bb --define "_topdir $top" "$top/SPECS/$name.spec"
cp "$top/RPMS/x86_64/$name-$VERSION-1.x86_64.rpm" "$out/"

echo "Packages:"
ls -l "$out/${name}_${VERSION}_amd64.deb" "$out/$name-$VERSION-1.x86_64.rpm"
