#!/bin/sh
# Builds the Linux app and packs it with the core into nearspan_<version>_amd64.deb
# and nearspan-<version>-1.x86_64.rpm. Runs in the image of the Dockerfile
# next to it; packaging/linux/build.ps1 builds the cores and starts it with
#   /src  the repository (read only)
#   /out  build/linux: core-deb/nearspan-core and core-rpm/nearspan-core in,
#         the packages out
#   VERSION, BUILD  from app/pubspec.yaml
#
# Both packages install the same files:
#   /opt/nearspan/            the app (Flutter bundle) and nearspan-core
#   /usr/bin/nearspan, /usr/bin/nearspan-core
#   /usr/lib/systemd/system/nearspan.service
#   /usr/share/applications/net.proanima.nearspan.desktop (nearspan: links)
#   /etc/xdg/autostart/net.proanima.nearspan.desktop (the tray icon at
#     sign-in, for every user; a user turns it off in the app's settings)
#   /usr/share/icons/hicolor/<n>x<n>/apps/net.proanima.nearspan.png
#   /usr/share/metainfo/net.proanima.nearspan.metainfo.xml
# The cores differ only in the package format they update with
# (core/update: linux-x86_64-deb or linux-x86_64-rpm in latest.json).
set -eu

: "${VERSION:?}" "${BUILD:?}"
case "$VERSION" in *[!0-9.]*|'') echo "bad VERSION $VERSION" >&2; exit 1 ;; esac
case "$BUILD" in *[!0-9]*|'') echo "bad BUILD $BUILD" >&2; exit 1 ;; esac

src=/src
out=/out
pkg=$src/packaging/linux
work=/work
maintainer='ProAnima <info@proanima.net>'
summary='A VPN and a private network for your devices'

for f in "$out/core-deb/nearspan-core" "$out/core-rpm/nearspan-core"; do
  [ -x "$f" ] || { echo "no core at $f" >&2; exit 1; }
done

rm -rf "$work"
mkdir -p "$work"
# The app's sources without the host's build state: .dart_tool holds the
# host's paths, and the other platforms' folders are not needed here.
tar -C "$src" \
  --exclude=./app/build --exclude=./app/.dart_tool \
  --exclude=./app/android --exclude=./app/ios --exclude=./app/macos \
  --exclude=./app/apple --exclude=./app/windows \
  -cf - ./app ./LICENSE | tar -C "$work" -xf -

echo "Building the app $VERSION+$BUILD..."
cd "$work/app"
flutter pub get --enforce-lockfile
flutter build linux --release
bundle=$work/app/build/linux/x64/release/bundle
[ -x "$bundle/nearspan" ] || { echo "no app in $bundle" >&2; exit 1; }

# stage <deb|rpm> <root>: the installed files under root.
stage() {
  root=$2
  rm -rf "$root"
  install -d "$root/opt/nearspan" "$root/usr/bin"
  cp -a "$bundle/." "$root/opt/nearspan/"
  install -m 0755 "$out/core-$1/nearspan-core" "$root/opt/nearspan/nearspan-core"
  ln -s /opt/nearspan/nearspan "$root/usr/bin/nearspan"
  ln -s /opt/nearspan/nearspan-core "$root/usr/bin/nearspan-core"
  install -D -m 0644 "$pkg/nearspan.service" "$root/usr/lib/systemd/system/nearspan.service"
  install -D -m 0644 "$pkg/net.proanima.nearspan.desktop" "$root/usr/share/applications/net.proanima.nearspan.desktop"
  install -D -m 0644 "$pkg/net.proanima.nearspan.metainfo.xml" "$root/usr/share/metainfo/net.proanima.nearspan.metainfo.xml"
  install -D -m 0644 "$pkg/net.proanima.nearspan-autostart.desktop" \
    "$root/etc/xdg/autostart/net.proanima.nearspan.desktop"
  for icon in "$pkg"/icons/*.png; do
    n=$(basename "$icon" .png)
    install -D -m 0644 "$icon" "$root/usr/share/icons/hicolor/${n}x${n}/apps/net.proanima.nearspan.png"
  done
  # Nothing in the tree is writable by anyone but root.
  chmod -R go-w "$root"
}

echo "Packing the .deb..."
deb=$work/deb
stage deb "$deb"
install -D -m 0644 "$work/LICENSE" "$deb/usr/share/doc/nearspan/copyright"
# The libraries the app links, as Debian names them (dpkg-shlibdeps reads
# them from the ELF files; the bundle's own libraries are private). Flutter
# loads libEGL and libGLESv2 at run time (libepoxy), so those are named by
# hand.
mkdir -p "$work/shlibs/debian"
printf 'Source: nearspan\n\nPackage: nearspan\nArchitecture: amd64\n' > "$work/shlibs/debian/control"
libs=$(cd "$work/shlibs" && dpkg-shlibdeps -O -l"$deb/opt/nearspan/lib" \
  "$deb/opt/nearspan/nearspan" "$deb"/opt/nearspan/lib/*.so 2>/dev/null | sed -n 's/^shlibs:Depends=//p')
[ -n "$libs" ] || { echo "dpkg-shlibdeps found no libraries" >&2; exit 1; }
install -d "$deb/DEBIAN"
for s in postinst prerm postrm; do install -m 0755 "$pkg/deb/$s" "$deb/DEBIAN/$s"; done
# A file in /etc the admin may change or remove: dpkg keeps their choice.
echo /etc/xdg/autostart/net.proanima.nearspan.desktop > "$deb/DEBIAN/conffiles"
chmod 0644 "$deb/DEBIAN/conffiles"
cat > "$deb/DEBIAN/control" <<EOF
Package: nearspan
Version: $VERSION
Architecture: amd64
Maintainer: $maintainer
Installed-Size: $(du -sk --exclude=DEBIAN "$deb" | cut -f1)
Depends: $libs, libegl1, libgles2, systemd
Recommends: network-manager
Suggests: gnome-shell-extension-appindicator
Section: net
Priority: optional
Homepage: https://github.com/ProAnima/nearspan
Description: $summary
 Nearspan protects your connection with a VPN through your own relay and
 joins your devices into a private network. The VPN runs as a system
 service (nearspan.service); the app shows it in the tray.
EOF
dpkg-deb --root-owner-group -Zxz --build "$deb" "$out/nearspan_${VERSION}_amd64.deb"

echo "Packing the .rpm..."
rpmroot=$work/rpmroot
stage rpm "$rpmroot"
install -D -m 0644 "$work/LICENSE" "$rpmroot/usr/share/licenses/nearspan/LICENSE"
top=$work/rpmbuild
mkdir -p "$top/SPECS"
sed -e "s|@VERSION@|$VERSION|g" -e "s|@ROOT@|$rpmroot|g" -e "s|@SUMMARY@|$summary|g" \
  "$pkg/rpm/nearspan.spec" > "$top/SPECS/nearspan.spec"
rpmbuild -bb --define "_topdir $top" "$top/SPECS/nearspan.spec"
cp "$top/RPMS/x86_64/nearspan-$VERSION-1.x86_64.rpm" "$out/"

echo "Packages:"
ls -l "$out"/nearspan_"$VERSION"_amd64.deb "$out"/nearspan-"$VERSION"-1.x86_64.rpm
