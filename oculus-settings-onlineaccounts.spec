
Name:           oculus-settings-onlineaccounts
Version:        27.0
Release:        %autorelease -b 11
Summary:        Online accounts settings page
License:        GPL-3.0-or-later
URL:            https://github.com/oculus-desktop/oculus-settings-onlineaccounts
# This spec lives in the source repository; the archive is "git archive" of the released commit
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  gcc
BuildRequires:  vala
BuildRequires:  gettext
BuildRequires:  desktop-file-utils
BuildRequires:  libappstream-glib
BuildRequires:  sassc
BuildRequires:  git
BuildRequires:  pkgconfig(camel-1.2)
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(goa-1.0)
BuildRequires:  pkgconfig(goa-backend-1.0)
BuildRequires:  pkgconfig(gobject-2.0)
BuildRequires:  pkgconfig(granite-9)
BuildRequires:  pkgconfig(gtk4)
BuildRequires:  pkgconfig(libadwaita-1)
BuildRequires:  pkgconfig(libedataserver-1.2)
BuildRequires:  pkgconfig(orbylissettings)
Requires:       evolution-data-server
Requires:       gnome-online-accounts
Requires:       gnome-online-accounts-gtk

BuildRequires:  dbus-daemon
BuildRequires:  xorg-x11-server-Xvfb

%description
The page of System Settings for the accounts apps use for mail, calendars and
files.

It originated at elementary OS
(https://github.com/elementary/settings-onlineaccounts) and is now maintained
by Oculus Desktop.

%prep
%autosetup

%build
%meson 
%meson_build

%install
%meson_install
%find_lang com.oculusdesktop.settings.onlineaccounts

%check
# as the repositories' CI runs them: a virtual X display, no accessibility bus, software rendering
export LANG=C.UTF-8 NO_AT_BRIDGE=1 GTK_A11Y=none GSK_RENDERER=cairo GSETTINGS_BACKEND=memory GDK_BACKEND=x11
export XDG_RUNTIME_DIR="$(mktemp -d)"
xvfb-run -a -s '-screen 0 1280x800x24' dbus-run-session -- meson test -C %{_vpath_builddir} --print-errorlogs --timeout-multiplier 3

%files -f com.oculusdesktop.settings.onlineaccounts.lang
%license LICENSE
%{_libdir}/orbylissettings/
%{_datadir}/icons/hicolor/128x128/apps/com.oculusdesktop.settings.onlineaccounts.svg
%{_datadir}/icons/hicolor/128x128@2/apps/com.oculusdesktop.settings.onlineaccounts.svg
%{_datadir}/icons/hicolor/32x32/apps/com.oculusdesktop.settings.onlineaccounts.svg
%{_datadir}/icons/hicolor/32x32@2/apps/com.oculusdesktop.settings.onlineaccounts.svg
%{_datadir}/icons/hicolor/48x48/apps/com.oculusdesktop.settings.onlineaccounts.svg
%{_datadir}/icons/hicolor/48x48@2/apps/com.oculusdesktop.settings.onlineaccounts.svg
%{_datadir}/icons/hicolor/64x64/apps/com.oculusdesktop.settings.onlineaccounts.svg
%{_datadir}/icons/hicolor/64x64@2/apps/com.oculusdesktop.settings.onlineaccounts.svg
%{_metainfodir}/com.oculusdesktop.settings.onlineaccounts.metainfo.xml

%changelog
%autochangelog
