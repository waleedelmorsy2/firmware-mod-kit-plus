#!/bin/sh
# Shared settings for Firmware Mod Kit (ng)
# This file is sourced by FMK scripts. DIR must be set by the caller.

FMK_DIR="$(cd "$(dirname "${BASH_SOURCE:-$0}")" 2>/dev/null && pwd)"
# Fallback when sourced in odd contexts
if [ ! -d "$FMK_DIR/src" ] && [ -d "$(pwd)/src" ]; then
	FMK_DIR="$(pwd)"
fi

VERSION="$(cat "$FMK_DIR/firmware_mod_kit_version.txt" 2>/dev/null || echo "unknown")"

# Output locations (depend on DIR)
IMAGE_PARTS="${DIR}/image_parts"
LOGS="${DIR}/logs"
ROOTFS="${DIR}/rootfs"
FSIMG="${IMAGE_PARTS}/rootfs.img"
HEADER_IMAGE="${IMAGE_PARTS}/header.img"
FOOTER_IMAGE="${IMAGE_PARTS}/footer.img"
FWOUT="${DIR}/new-firmware.bin"
BINLOG="${LOGS}/binwalk.log"
CONFLOG="${LOGS}/config.log"

# Tool paths
BINWALK_LOCAL="$FMK_DIR/src/binwalk-2.1.1/src/scripts/binwalk"
BINWALK_SYSTEM=""
if command -v binwalk >/dev/null 2>&1; then
	BINWALK_SYSTEM="$(command -v binwalk)"
fi
# Prefer system binwalk if it is v3+ (better signatures), else prefer bundled v2, else system
BINWALK=""
BINWALK_VER="unknown"
detect_binwalk() {
	local bw="$1"
	[ -z "$bw" ] && return 1
	[ ! -x "$bw" ] && ! command -v "$bw" >/dev/null 2>&1 && return 1
	local verout
	verout=$("$bw" --help 2>&1 | head -5)
	if echo "$verout" | grep -qiE "binwalk v?3|binwalk 3\."; then
		echo "3"; return 0
	fi
	if echo "$verout" | grep -qiE "binwalk v?2|binwalk 2\."; then
		echo "2"; return 0
	fi
	# Heuristic: v3 has --profile/--directory style, v2 has -f/--log
	if echo "$verout" | grep -q "\-f,\|--log"; then
		echo "2"; return 0
	fi
	echo "3"; return 0
}

# Select best binwalk
if [ -n "$BINWALK_SYSTEM" ]; then
	_SYS_VER=$(detect_binwalk "$BINWALK_SYSTEM")
else
	_SYS_VER=""
fi
if [ -x "$BINWALK_LOCAL" ]; then
	_LOCAL_VER=$(detect_binwalk "$BINWALK_LOCAL")
else
	_LOCAL_VER=""
fi

# Prefer system v3, then system v2, then local
if [ "$_SYS_VER" = "3" ]; then
	BINWALK="$BINWALK_SYSTEM"; BINWALK_VER="3"
elif [ "$_SYS_VER" = "2" ]; then
	BINWALK="$BINWALK_SYSTEM"; BINWALK_VER="2"
elif [ "$_LOCAL_VER" != "" ]; then
	BINWALK="$BINWALK_LOCAL"; BINWALK_VER="$_LOCAL_VER"
elif [ -n "$BINWALK_SYSTEM" ]; then
	BINWALK="$BINWALK_SYSTEM"; BINWALK_VER="$_SYS_VER"
else
	BINWALK="$BINWALK_LOCAL"; BINWALK_VER="2"
fi

binwalk_scan() {
	# Usage: binwalk_scan <image> <logfile>
	local img="$1" log="$2"
	mkdir -p "$(dirname "$log")"
	if [ "$BINWALK_VER" = "3" ]; then
		# binwalk 3: stdout scan
		"$BINWALK" "$img" > "${log}.raw" 2>&1 || true
		# Normalize to FMK-friendly lines: "DECIMAL\tHEX\tDESCRIPTION"
		python3 - "$img" "${log}.raw" "$log" <<'PY2'
import re,sys
img,src,dst=sys.argv[1],sys.argv[2],sys.argv[3]
out=[]
try:
    lines=open(src,errors='ignore').read().splitlines()
except Exception:
    lines=[]
for line in lines:
    m=re.match(r'^\s*(\d+)\s+(0x[0-9A-Fa-f]+)\s+(.*\S)\s*$', line)
    if m:
        dec,hx,desc=m.group(1),m.group(2),m.group(3)
        if dec=='DECIMAL' or desc.upper()=='DESCRIPTION':
            continue
        out.append(f"{dec}\t{hx}\t{desc}")
        continue
    m=re.match(r'^\s*(0x[0-9A-Fa-f]+)\s+(0x[0-9A-Fa-f]+)\s+(.*\S)\s*$', line)
    if m:
        off=m.group(1); desc=m.group(3)
        try:
            dec=str(int(off,16))
        except Exception:
            continue
        out.append(f"{dec}\t{off}\t{desc}")
open(dst,'w').write('\n'.join(out)+"\n" if out else open(src,errors='ignore').read())
PY2
	else
		"$BINWALK" -f "$log" "$img" 2>/dev/null || "$BINWALK" "$img" > "$log" 2>&1 || true
	fi
}

binwalk_scan_cmd() {
	# Print scan to stdout (for info/scan commands)
	local img="$1"; shift || true
	if [ "$BINWALK_VER" = "3" ]; then
		"$BINWALK" "$@" "$img"
	else
		"$BINWALK" "$@" "$img"
	fi
}

# Common sudo helper
if [ "$(id -ru 2>/dev/null)" = "0" ] || [ "$UID" = "0" ]; then
	SUDO=""
else
	SUDO="sudo"
fi

Build_Tools()
{
	# Skip builds when requested (useful for quick scans/extract tests)
	if [ "${FMK_SKIP_BUILD}" = "1" ]; then
		return 0
	fi
	# Build bundled tools if make is available
	if command -v make >/dev/null 2>&1; then
		if [ -f "$FMK_DIR/src/Makefile" ]; then
			echo "Preparing tools (may take a moment on first run)..."
			make -C "$FMK_DIR/src" >/dev/null 2>&1 || true
		fi
	fi
	# Ensure binwalk is executable if present
	if [ -f "$BINWALK_LOCAL" ]; then
		chmod +x "$BINWALK_LOCAL" 2>/dev/null || true
	fi
}

Cleanup()
{
	# Basic cleanup of build artifacts
	if [ -d "$FMK_DIR/src" ] && command -v make >/dev/null 2>&1; then
		make -C "$FMK_DIR/src" clean >/dev/null 2>&1 || true
	fi
}
