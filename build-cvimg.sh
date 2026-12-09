#!/bin/bash
# Build Realtek cvimg utility from src/cvimg/cvimg.c (if present)
set -e
BINDIR="$(cd "$(dirname "$0")" && pwd)"
SRC="$BINDIR/src/cvimg/cvimg.c"
OUT="$BINDIR/src/bin/cvimg"
mkdir -p "$BINDIR/src/bin"

if [ ! -f "$SRC" ]; then
	echo "cvimg.c not found at: $SRC"
	echo "Run ./get-cvimg.sh or place the file there manually."
	exit 1
fi
if ! command -v gcc >/dev/null 2>&1; then
	echo "gcc not found. Please install build-essential/gcc."
	exit 1
fi

gcc -O2 -Wall -o "$OUT" "$SRC"
echo "Built: $OUT"
