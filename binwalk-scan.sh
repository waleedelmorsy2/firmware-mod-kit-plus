#!/bin/bash
# Standalone binwalk scan helper
BINDIR="$(cd "$(dirname "$0")" && pwd)"
IMG="$1"
[ -z "$IMG" ] && { echo "Usage: $0 <firmware image> [extra binwalk args...]"; exit 1; }
shift || true
IMG=$(readlink -f "$IMG")
DIR_FOR_COMMON="$(pwd)"
. "$BINDIR/common.inc"
if [ -z "$BINWALK" ]; then
	echo "binwalk not found (install binwalk or build bundled tools)."
	exit 1
fi
exec "$BINWALK" "$@" "$IMG" 
