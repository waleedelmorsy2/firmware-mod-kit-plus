#!/bin/bash
# Show quick information about a firmware image
BINDIR="$(cd "$(dirname "$0")" && pwd)"
. "$BINDIR/common.inc"

IMG="$1"
if [ -z "$IMG" ] || [ "$IMG" = "-h" ] || [ "$IMG" = "--help" ]; then
	echo "Usage: $0 <firmware image>"
	exit 1
fi
if [ ! -f "$IMG" ]; then
	echo "File not found: $IMG"
	exit 1
fi

IMG=$(readlink -f "$IMG")
SIZE=$(ls -l "$IMG" | awk '{print $5}')
MD5=$( (command -v md5sum >/dev/null 2>&1 && md5sum "$IMG" | awk '{print $1}') || (command -v md5 >/dev/null 2>&1 && md5 -q "$IMG") || echo "n/a")
SHA256=$( (command -v sha256sum >/dev/null 2>&1 && sha256sum "$IMG" | awk '{print $1}') || (command -v shasum >/dev/null 2>&1 && shasum -a 256 "$IMG" | awk '{print $1}') || echo "n/a")

printf "Firmware: %s\n" "$IMG"
printf "Size: %s bytes\n" "$SIZE"
printf "MD5: %s\n" "$MD5"
printf "SHA256: %s\n" "$SHA256"
echo
echo "== Entropy / quick strings hints =="
if command -v strings >/dev/null 2>&1; then
	strings -n 8 "$IMG" | egrep -i "linux version|openwrt|dd-wrt|tomato|ubi|squashfs|cramfs|jffs2|u-boot|firmware|router|board|model" | head -n 20 || true
fi
echo
echo "== Binwalk scan =="
if [ -x "$BINDIR/src/binwalk-2.1.1/src/scripts/binwalk" ]; then
	"$BINDIR/src/binwalk-2.1.1/src/scripts/binwalk" "$IMG"
elif command -v binwalk >/dev/null 2>&1; then
	binwalk "$IMG"
else
	echo "binwalk not found."
fi
