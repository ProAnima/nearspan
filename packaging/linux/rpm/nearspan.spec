# Packs the files packaging/linux/build.sh has staged in @ROOT@; nothing is
# built here.
Name:           nearspan
Version:        @VERSION@
Release:        1
Summary:        @SUMMARY@
License:        GPL-3.0-or-later
URL:            https://github.com/ProAnima/nearspan
BuildArch:      x86_64
Requires:       systemd
# Flutter loads libEGL and libGLESv2 at run time (libepoxy): no ELF
# dependency names them.
Requires:       libEGL.so.1()(64bit)
Requires:       libGLESv2.so.2()(64bit)
Recommends:     NetworkManager
# GNOME has no tray of its own; with GNOME only (no GNOME pulled in on KDE).
# The app turns the extension on for the user (app/linux/runner/tray.h).
Recommends:     (gnome-shell-extension-appindicator if gnome-shell)

# The files are built already: no debug package, no rebuilding of what
# the distribution's helper scripts would touch.
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none
# The app's own libraries in /opt/nearspan/lib are private: the package
# neither provides them nor needs them from the system.
%global __provides_exclude_from ^/opt/nearspan/.*$
%global __requires_exclude ^(libapp|libflutter_linux_gtk|lib[a-z_]+_plugin)\\.so.*$

%description
Nearspan protects your connection with a VPN through your own relay and
joins your devices into a private network. The VPN runs as a system
service (nearspan.service); the app shows it in the tray.

%install
cp -a @ROOT@/. %{buildroot}/

%post
# Enabled even where systemd is not running (an image being built, a
# chroot): enabling only makes links. Started only where it runs.
if [ "$1" -eq 1 ]; then
    systemctl enable nearspan.service >/dev/null 2>&1 || :
fi
if [ -d /run/systemd/system ]; then
    systemctl daemon-reload >/dev/null 2>&1 || :
    if [ "$1" -eq 1 ]; then
        systemctl start nearspan.service >/dev/null 2>&1 || :
    fi
fi

%preun
if [ "$1" -eq 0 ]; then
    # Disabled also where systemd is not running (a chroot): no link left.
    systemctl disable nearspan.service >/dev/null 2>&1 || :
    if [ -d /run/systemd/system ]; then
        systemctl stop nearspan.service >/dev/null 2>&1 || :
    fi
    # The kill switch's firewall table, should the core have left it.
    /opt/nearspan/nearspan-core service release >/dev/null 2>&1 || :
fi

%postun
if [ -d /run/systemd/system ]; then
    systemctl daemon-reload >/dev/null 2>&1 || :
    # An upgrade: the new core takes over.
    if [ "$1" -ge 1 ]; then
        systemctl try-restart nearspan.service >/dev/null 2>&1 || :
    fi
fi
# Removed: the state goes too (routes, keys, the enrollment), as on Windows.
if [ "$1" -eq 0 ]; then
    rm -rf /var/lib/nearspan
fi

%files
%defattr(-,root,root,-)
/opt/nearspan
/usr/bin/nearspan
/usr/bin/nearspan-core
/usr/lib/systemd/system/nearspan.service
/usr/share/applications/net.proanima.nearspan.desktop
%config(noreplace) /etc/xdg/autostart/net.proanima.nearspan.desktop
/usr/share/metainfo/net.proanima.nearspan.metainfo.xml
/usr/share/icons/hicolor/*/apps/net.proanima.nearspan.png
%license /usr/share/licenses/nearspan/LICENSE
