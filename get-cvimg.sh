#!/bin/bash
# Try to fetch Realtek cvimg.c from known public repositories.
# Usage: ./get-cvimg.sh [output_dir]
set -e
OUTDIR="${1:-$PWD/src/cvimg}"
mkdir -p "$OUTDIR"
OUT="$OUTDIR/cvimg.c"

URLS=(
  "https://git.archive.openwrt.org/openwrt/18.06.git/plain/tools/firmware-utils/src/cvimg.c"
  "https://raw.githubusercontent.com/jameshilliard/openwrt-rtk/master/tools/firmware-utils/src/cvimg.c"
  "https://raw.githubusercontent.com/krystianli/rtl819x-sdk/master/tools/firmware-utils/src/cvimg.c"
)

for url in "${URLS[@]}"; do
  echo "Trying: $url"
  if curl -fsSL "$url" -o "$OUT.tmp"; then
    if grep -q "#include" "$OUT.tmp" && grep -qi "cvimg" "$OUT.tmp"; then
      mv "$OUT.tmp" "$OUT"
      echo "Downloaded cvimg.c to: $OUT"
      echo "Source: $url"
      exit 0
    fi
  fi
  rm -f "$OUT.tmp"
done

echo "Could not auto-download cvimg.c from known URLs."
echo "Place cvimg.c manually in: $OUT"
echo "Or run: curl -fsSL <RAW_URL> -o $OUT"
exit 1
