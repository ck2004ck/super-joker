Name: super-joker
Version: %{sj_version}
Release: 1
Summary: Super Joker - offline and LAN tabletop games
License: LicenseRef-SuperJoker
AutoReqProv: no
Requires: glibc, libX11, libglvnd-glx, xdg-utils
%global debug_package %{nil}
%global __os_install_post %{nil}
%description
Local and LAN tabletop games.
%install
mkdir -p %{buildroot}
cp -a "%{sj_root}/usr" %{buildroot}/
%files
/usr/bin/super-joker
/usr/lib/super-joker
/usr/share/applications/super-joker.desktop
/usr/share/icons/hicolor/512x512/apps/super-joker.png
/usr/share/doc/super-joker
