# Packs the files packaging/linux/server/build.sh has staged in @ROOT@;
# nothing is built here. The architecture is rpmbuild's --target.
Name:           nearspan-server
Version:        @VERSION@
Release:        1
Summary:        @SUMMARY@
License:        GPL-3.0-or-later
URL:            https://github.com/ProAnima/nearspan
Requires:       systemd
Conflicts:      nearspan

# The core is built already: no debug package, no rebuilding of what the
# distribution's helper scripts would touch.
%global debug_package %{nil}
%global __os_install_post %{nil}
%global _build_id_links none

%description
Joins a server, a hypervisor, a virtual machine or a container to the
private network of your devices with one command (nearspan-core join). It
never starts a VPN or a kill switch and leaves the default route and the
system's DNS alone. On a computer with a desktop install the package
nearspan instead.

%install
cp -a @ROOT@/. %{buildroot}/

%post
# Enabled even where systemd is not running (an image being built, a
# chroot): enabling only makes links. Started only where it runs.
if [ "$1" -eq 1 ]; then
    systemctl enable nearspan-server.service >/dev/null 2>&1 || :
fi
if [ -d /run/systemd/system ]; then
    systemctl daemon-reload >/dev/null 2>&1 || :
    if [ "$1" -eq 1 ]; then
        # Not waited for: the unit starts after cloud-init, which may be
        # what installs this.
        systemctl --no-block start nearspan-server.service >/dev/null 2>&1 || :
    fi
fi
if [ "$1" -eq 1 ]; then
    echo "Nearspan is installed. Join the private network: nearspan-core join"
fi

%preun
if [ "$1" -eq 0 ]; then
    # Disabled also where systemd is not running (a chroot): no link left.
    systemctl disable nearspan-server.service >/dev/null 2>&1 || :
    if [ -d /run/systemd/system ]; then
        systemctl stop nearspan-server.service >/dev/null 2>&1 || :
    fi
fi

%postun
if [ -d /run/systemd/system ]; then
    systemctl daemon-reload >/dev/null 2>&1 || :
    # An upgrade: the new core takes over.
    # Not when it does not run here at all: the old one still does, and the
    # session that installs this may have come through it.
    if [ "$1" -ge 1 ]; then
        if /opt/nearspan-server/nearspan-core version >/dev/null 2>&1; then
            systemctl try-restart nearspan-server.service >/dev/null 2>&1 || :
        else
            echo "nearspan-server: the new version does not run on this machine; the old one runs until the service restarts. Install the old version again." >&2
        fi
    fi
fi
# Removed: the state goes too (keys, the enrollment).
if [ "$1" -eq 0 ]; then
    rm -rf /var/lib/nearspan-server
fi

%files
%defattr(-,root,root,-)
/opt/nearspan-server
/usr/bin/nearspan-core
/usr/lib/systemd/system/nearspan-server.service
%license /usr/share/licenses/nearspan-server/LICENSE
%license /usr/share/licenses/nearspan-server/THIRD-PARTY-LICENSES.txt
