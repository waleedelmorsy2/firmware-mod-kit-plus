#!/bin/bash
# Find interesting strings in firmware image
IMG="$1"
PATTERN="${2:-linux version|openwrt|dd-wrt|tomato|passwd|shadow|telnet|dropbear|uart|gpio|mtd|squashfs|uboot|u-boot|tplink|netgear|dlink|huawei|zte}"
if [ -z "$IMG" ]; then
	echo "Usage: $0 <firmware.bin> [egrep-pattern]"
	exit 1
fi
if [ ! -f "$IMG" ]; then
	echo "File not found: $IMG"
	exit 1
fi
if ! command -v strings >/dev/null 2>&1; then
	echo "strings command not found"
	exit 1
fi
strings -n 6 "$IMG" | egrep -i "$PATTERN" | sed -n '1,200p'
