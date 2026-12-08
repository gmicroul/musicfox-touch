#!/bin/bash
# ======================================================================
# Build an independent Sailfish 5.0-compatible RPM for ai-song-player
# (AI八圭卜 single-song player). Same 5.0/glibc approach as the main app:
# relink with a custom crt1.o binding __libc_start_main to GLIBC_2.17.
#
# Output: ai-song-player/ai-song-player-<VERSION>-<RELEASE>.aarch64.rpm
# ======================================================================
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC="$ROOT"
BIN="ai-song-player"
ARCH="aarch64"
VERSION="0.1.0"
RELEASE="5"
DEFAULT_MP3="各個國家有各個國家個國歌.mp3"
LEGACY_MP3="各个国家有各个国家的国歌.mp3"
AUDIO_REL="usr/share/ai-song-player/audio"

WORK=$(mktemp -d /tmp/aiplayer.XXXXXX)
trap 'rm -rf "$WORK"' EXIT

echo "==> 1/4 Building and relinking Qt app ($SRC)"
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

cd "$SRC"
rm -f *.o moc_* qrc_* "$BIN"
qmake "$SRC/ai-song-player.pro" >/dev/null
make -j"$(nproc)" >/dev/null 2>&1
test -f "$SRC/main.o" || { echo "app compile failed"; exit 1; }

OBJS="main.o mpvcontroller.o pulselevels.o qrc_qml.o \
      moc_mpvcontroller.o moc_pulselevels.o"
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

echo "==> 2/4 Verifying __libc_start_main is bound to GLIBC_2.17"
objdump -T "$WORK/$BIN" | grep '__libc_start_main' | sed 's/^/   /'
grep -q 'GLIBC_2.34' "$WORK/$BIN" && { echo "ERROR: GLIBC_2.34 still present"; exit 1; } || echo "   no GLIBC_2.34 anywhere: OK"

echo "==> 3/4 Assembling RPM"
egg="$WORK/pkg"
mkdir -p "$egg/usr/bin" "$egg/$AUDIO_REL" \
  "$egg/usr/share/applications" "$egg/usr/share/icons/hicolor/128x128/apps"
install -m 0755 "$WORK/$BIN" "$egg/usr/bin/$BIN"
install -m 0644 "$SRC/audio/$DEFAULT_MP3" "$egg/$AUDIO_REL/$DEFAULT_MP3"
shopt -s nullglob
for audio in "$SRC/audio"/*.mp3; do
    name="${audio##*/}"
    if [ "$name" = "$DEFAULT_MP3" ] || [ "$name" = "$LEGACY_MP3" ]; then
        continue
    fi
    install -m 0644 "$audio" "$egg/$AUDIO_REL/$name"
done
install -m 0644 "$SRC/ai-song-player.desktop" "$egg/usr/share/applications/$BIN.desktop"
install -m 0644 "$SRC/ai-song-player.png" "$egg/usr/share/icons/hicolor/128x128/apps/$BIN.png"

cat > "$WORK/$BIN.spec" << SPEOF
Name:       $BIN
Summary:    AI八圭卜 single-song player for Sailfish OS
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

%description
AI八圭卜: standalone local-song player with the trigram-dial UI,
rhythm visualizer, scrolling lyrics, queue selection and song switching.

%install
rm -rf %{buildroot}
mkdir -p %{buildroot}
cp -r $egg/. %{buildroot}/

%files
%defattr(-,root,root,-)
/usr/bin/$BIN
/usr/share/ai-song-player/audio
/usr/share/applications/$BIN.desktop
/usr/share/icons/hicolor/128x128/apps/$BIN.png
SPEOF

rpmbuild -bb --build-in-place --define "_topdir $WORK/rpmtop" --define "_builddir $WORK" --define "_rpmdir $WORK/rpmtop/RPMS" "$WORK/$BIN.spec" >/dev/null 2>&1 || {
  rpmbuild -bb --define "_topdir $WORK/rpmtop" "$WORK/$BIN.spec" >/dev/null 2>&1
}

OUT=$(find "$WORK/rpmtop/RPMS" -name '*.rpm' | head -1)
if [ -z "$OUT" ]; then
  echo "RPM build failed"; exit 1
fi
INSTALL="$SRC/$BIN-$VERSION-$RELEASE.$ARCH.rpm"
cp "$OUT" "$INSTALL"
echo
echo "==> DONE: $INSTALL"
rpm -qp --requires "$INSTALL" | sed 's/^/    req: /'
