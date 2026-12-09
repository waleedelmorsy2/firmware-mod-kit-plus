#!/bin/bash
# Extract a raw segment from a binary: raw-extract <image> <offset> <size> <out>
IMG="$1"
OFFSET="$2"
SIZE="$3"
OUT="$4"
if [ -z "$IMG" ] || [ -z "$OFFSET" ] || [ -z "$SIZE" ] || [ -z "$OUT" ]; then
	echo "Usage: $0 <image> <offset_bytes> <size_bytes> <out_file>"
	exit 1
fi
if [ ! -f "$IMG" ]; then
	echo "File not found: $IMG"
	exit 1
fi
mkdir -p "$(dirname "$OUT")"
dd if="$IMG" of="$OUT" bs=1 skip="$OFFSET" count="$SIZE" status=none
echo "Wrote $OUT ($SIZE bytes from offset $OFFSET)"
