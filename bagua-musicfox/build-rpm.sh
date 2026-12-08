#!/bin/bash
# Build bagua-musicfox RPM for Sailfish OS
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP_SRC="$ROOT"
BIN="bagua-musicfox"
ARCH="aarch64"
VERSION="0.5.0"
RELEASE="1"

WORK=$(mktemp -d /tmp/bmpkg.XXXXXX)
trap 'rm -rf "$WORK"' EXIT

echo "==> Building $BIN ($APP_SRC)"
cd "$APP_SRC"
rm -f *.o moc_* qrc_* "$BIN"
qmake harbour-musicfox.pro >/dev/null
make -j"$(nproc)" >/dev/null 2>&1
test -f "$APP_SRC/main.o" || { echo "app compile failed"; exit 1; }

echo "==> Relinking for Sailfish 5.0 compatibility"
cat > "$WORK/mycrt1.s" << 'SASM'
.section .text
.global _start
_start:
    nop
    mov     x29, #0
    mov     x30, #0
    mov     x5, x0
    ldr     x1, [sp]
    add     x2, sp, #8
    mov     x6, sp
    adrp    x0, :got:main
    ldr     x0, [x0, #:got_lo12:main]
    mov     x3, #0
    mov     x4, #0
    .symver __libc_start_main, __libc_start_main@GLIBC_2.17
    bl      __libc_start_main
    bl      abort
.size _start, .-_start
SASM
gcc -c "$WORK/mycrt1.s" -o "$WORK/mycrt1.o"

OBJS="main.o neteaseapi.o mpvcontroller.o playqueue.o lyricsync.o covercache.o pulselevels.o qrc_qml.o \
      moc_neteaseapi.o moc_mpvcontroller.o moc_playqueue.o moc_lyricsync.o moc_covercache.o moc_pulselevels.o"
CRTB=$(gcc -print-file-name=crtbeginS.o)
CRTE=$(gcc -print-file-name=crtendS.o)
CRTI=$(gcc -print-file-name=crti.o)
CRTN=$(gcc -print-file-name=crtn.o)
g++ -nostartfiles -pie -rdynamic -Wl,-O1 -o "$WORK/$BIN" \
  "$WORK/mycrt1.o" "$CRTI" "$CRTB" \
  $OBJS \
  "$CRTE" "$CRTN" \
  -L/usr/lib64 -l:libsailfishapp.so.1 -lsailfishsilica \
  -lQt5Quick -lQt5Multimedia -lQt5Gui -lQt5Qml -lQt5Network -lQt5DBus -lQt5Core -lGLESv2 -lpthread
test -x "$WORK/$BIN" || { echo "app relink failed"; exit 1; }

echo "==> Building daemon"
(cd "$ROOT/../daemon" && CGO_ENABLED=0 ~/toolchain/go/bin/go build -ldflags '-s -w' -o "$WORK/musicfox-daemon" .)

echo "==> Assembling RPM"
egg="$WORK/pkg"
mkdir -p "$egg/usr/bin" "$egg/usr/libexec" "$egg/usr/share/applications" "$egg/usr/share/icons/hicolor/128x128/apps" "$egg/usr/share/doc/$BIN"
install -m 0755 "$WORK/$BIN" "$egg/usr/bin/$BIN"
install -m 0755 "$WORK/musicfox-daemon" "$egg/usr/libexec/musicfox-daemon"
cat > "$egg/usr/share/applications/$BIN.desktop" << 'DESK'
[Desktop Entry]
Type=Application
Name=Bagua MusicFox
Icon=bagua-musicfox
Exec=/usr/bin/bagua-musicfox
Comment=NetEase Cloud Music player with Bagua theme
X-Nemo-Application-Type=silica-qt5
X-Desktop-File-Install-Version=0.26

[X-Sailjail]
Sandboxing=Disabled
DESK
install -m 0644 "$APP_SRC/qml/kitty-dark.png" "$egg/usr/share/icons/hicolor/128x128/apps/$BIN.png"
install -m 0644 "$ROOT/../DISCLAIMER.md" "$egg/usr/share/doc/$BIN/DISCLAIMER.md"

cat > "$WORK/$BIN.spec" << SPEOF
Name:       $BIN
Summary:    NetEase Cloud Music player with Bagua theme for Sailfish OS
Version:    $VERSION
Release:    $RELEASE
License:    GPLv3
BuildArch:  $ARCH
AutoReqProv: no
Requires:   libc.so.6()(64bit)
Requires:   libc.so.6(GLIBC_2.17)(64bit)
Requires:   libm.so.6()(64bit)
Requires:   libgcc_s.so.1()(64bit)
Requires:   libstdc++.so.6()(64bit)
Requires:   libQt5Core.so.5()(64bit)
Requires:   libQt5Gui.so.5()(64bit)
Requires:   libQt5Qml.so.5()(64bit)
Requires:   libQt5Quick.so.5()(64bit)
Requires:   libQt5Network.so.5()(64bit)
Requires:   libQt5Multimedia.so.5()(64bit)
Requires:   libQt5DBus.so.5()(64bit)
Requires:   libsailfishapp.so.1()(64bit)
Requires:   libsailfishsilica.so.1()(64bit)
Requires:   libGLESv2.so.2()(64bit)
Requires:   qt5-qtmultimedia-plugin-audio-pulseaudio
Requires:   qt5-qtmultimedia-plugin-resourcepolicy-resourceqt
Requires:   mpris-qt5

%description
Touch-friendly music player powered by NetEase Cloud Music.
Features: Bagua-themed player with taiji disc, trigram dial,
search songs, top charts, playlists, playback with cover art,
synced lyrics, and an in-app about/disclaimer page.
Built for Sailfish 5.0 (glibc 2.28) compatibility.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}
cp -r $egg/. %{buildroot}/

%files
%defattr(-,root,root,-)
/usr/bin/$BIN
/usr/libexec/musicfox-daemon
/usr/share/applications/$BIN.desktop
/usr/share/icons/hicolor/128x128/apps/$BIN.png
/usr/share/doc/$BIN/DISCLAIMER.md
SPEOF

rpmbuild -bb --build-in-place --define "_topdir $WORK/rpmtop" --define "_builddir $WORK" --define "_rpmdir $WORK/rpmtop/RPMS" "$WORK/$BIN.spec" >/dev/null 2>&1 || {
  rpmbuild -bb --define "_topdir $WORK/rpmtop" "$WORK/$BIN.spec" >/dev/null 2>&1
}

OUT=$(find "$WORK/rpmtop/RPMS" -name '*.rpm' | head -1)
if [ -z "$OUT" ]; then
  echo "RPM build failed; output files:"; find "$WORK" -name '*.rpm' -o -name '*error*' 2>/dev/null; exit 1
fi
INSTALL="$ROOT/$BIN-$VERSION-$RELEASE.$ARCH.rpm"
cp "$OUT" "$INSTALL"
echo
echo "==> DONE: $INSTALL"
rpm -qp --requires "$INSTALL" | sed 's/^/    req: /'
