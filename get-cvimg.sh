#!/bin/bash
# Fetch Realtek cvimg sources (cvimg.c + apmib.h) from known public repositories.
# Usage: ./get-cvimg.sh [output_dir]
set -e
OUTDIR="${1:-$PWD/src/cvimg}"
mkdir -p "$OUTDIR"

download() {
  local url="$1" out="$2"
  echo "Trying: $url"
  curl -fsSL "$url" -o "$out.tmp"
  mv "$out.tmp" "$out"
}

# Primary source (includes matching apmib.h)
BASE="https://raw.githubusercontent.com/cgoder/openwrt_rtk/master/rtk_openwrt_sdk/tools/rtk-tools/src"
if download "$BASE/cvimg.c" "$OUTDIR/cvimg.c" && download "$BASE/apmib.h" "$OUTDIR/apmib.h"; then
  if grep -q "#include" "$OUTDIR/cvimg.c" && grep -q "IMG_HEADER_T" "$OUTDIR/apmib.h"; then
    echo "Downloaded cvimg sources to: $OUTDIR"
    echo "Source: $BASE"
    exit 0
  fi
fi

echo "Could not auto-download cvimg sources."
echo "Place cvimg.c and apmib.h manually in: $OUTDIR"
exit 1
