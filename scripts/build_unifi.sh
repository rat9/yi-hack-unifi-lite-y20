#!/bin/bash
#
# unifi-lite: build the UniFi-Lite firmware package for the Yi 1080p Home
# (yi_home_1080p / y20). No sudo, no cross compiler: the binaries come from
# the official yi-hack-v5 release; this repository adds the changed scripts,
# config defaults and the web interface.
#
# Usage: scripts/build_unifi.sh <official release folder>
#   <official release folder> is the unpacked official yi_home_1080p folder
#   (the one holding home_y20, rootfs_y20 and yi-hack-v5/), e.g. from
#   yi_home_1080p_0.4.3.tgz. RELEASE_DIR=<folder> works too.
#
# Output:
#   out/yi_home_1080p/                     home_y20, rootfs_y20, yi-hack-v5/
#   out/yi_home_1080p_<version>.tgz        same, top folder yi_home_1080p/
#   <version> = $(cat VERSION)-unifi-<git short hash>
#
# The SD folder is the release yi-hack-v5 folder with:
#   script/   replaced by this repository's script folder
#   www/      pages, js, css, images, cgi-bin replaced by the compiled web
#             interface (www/onvif from the release is kept)
#   etc/      this repository's etc files copied over, then system.conf,
#             camera.conf and hostname removed (they belong to the camera:
#             check_conf.sh writes them at boot when missing, and copying
#             the folder over an existing card keeps the camera's own),
#             defaults.tar.bz2 removed (reset.sh no longer uses it)
#   bin/      ipc2file and ipc_read patched: 1 ms pause per message instead
#             of 500 ms (see patch_pause below)
#   fw_upgrade_in_progress removed (only used by the official upgrader)
#   version   set to the UniFi-Lite version

set -e

MODEL=yi_home_1080p
ROOT=$(cd "$(dirname "$0")/.." && pwd)
REL=${1:-$RELEASE_DIR}

if [ -z "$REL" ] || [ ! -d "$REL/yi-hack-v5" ] || [ ! -f "$REL/home_y20" ] || [ ! -f "$REL/rootfs_y20" ]; then
    echo "Usage: $0 <official $MODEL release folder (with home_y20, rootfs_y20, yi-hack-v5/)>" >&2
    exit 1
fi

cd "$ROOT"
VERSION="$(cat VERSION)-unifi-$(git rev-parse --short HEAD)"
if [ -n "$(git status --porcelain -- src scripts VERSION)" ]; then
    echo "WARNING: uncommitted changes, the version $VERSION does not describe them" >&2
fi

echo "=== Compiling the web interface"
rm -rf src/www/_install
sh src/www/compile.www

OUT=$ROOT/out
PKG=$OUT/$MODEL
SDF=$PKG/yi-hack-v5
SRC=src/static/static/home/yi-hack-v5

echo "=== Assembling $PKG"
rm -rf "$PKG"
mkdir -p "$PKG"
cp -r "$REL/yi-hack-v5" "$SDF"
cp "$REL/home_y20" "$REL/rootfs_y20" "$PKG/"

rm -rf "$SDF/script"
cp -r "$SRC/script" "$SDF/script"

(cd "$SRC/etc" && find . -type f) | while read -r F; do
    mkdir -p "$SDF/etc/$(dirname "$F")"
    cp "$SRC/etc/$F" "$SDF/etc/$F"
done
rm -f "$SDF/etc/system.conf" "$SDF/etc/camera.conf" "$SDF/etc/hostname" "$SDF/etc/defaults.tar.bz2"

for D in pages js css images cgi-bin; do
    rm -rf "$SDF/www/$D"
done
rm -f "$SDF/www/index.html" "$SDF/www/index.html.gz"
cp -r src/www/_install/www/. "$SDF/www/"

# The release programs pause 500 ms after every message, so their queue fills
# up and motion start/stop messages are lost (motion stuck on or missed). The
# source here is fixed too, but there is no cross compiler: change the one
# constant in the binary, and stop if it is not found exactly once.
patch_pause() {
    python3 -I - "$1" <<'EOF'
import sys
p = sys.argv[1]
d = open(p, "rb").read()
old = (500 * 1000).to_bytes(4, "little")
if d.count(old) != 1 or d.find(old) % 4:
    sys.exit("ERROR: %s: pause constant not found exactly once" % p)
open(p, "wb").write(d.replace(old, (1000).to_bytes(4, "little")))
EOF
}
echo "=== Patching ipc2file and ipc_read"
patch_pause "$SDF/bin/ipc2file"
patch_pause "$SDF/bin/ipc_read"

rm -f "$SDF/fw_upgrade_in_progress"
printf "%s\n" "$VERSION" > "$SDF/version"

# Permissions (the SD card is FAT, but keep the tgz tidy)
find "$PKG" -type d -exec chmod 755 {} +
find "$PKG" -type f -exec chmod 644 {} +
for D in bin sbin usr busybox lib script www/cgi-bin www/onvif; do
    [ -d "$SDF/$D" ] && find "$SDF/$D" -type f -exec chmod 755 {} +
done

TGZ=$OUT/${MODEL}_${VERSION}.tgz
rm -f "$TGZ"
tar --owner=0 --group=0 --numeric-owner --sort=name -C "$OUT" -czf "$TGZ" "$MODEL"

echo "=== Built $TGZ ($(stat -c %s "$TGZ") bytes)"
echo "$TGZ" > "$OUT/last_build"
