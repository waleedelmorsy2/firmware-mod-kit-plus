#!/bin/bash
# List extracted rootfs contents
DIR="${1:-fmk}"
ROOT="$DIR/rootfs"
if [ ! -d "$ROOT" ]; then
	echo "Rootfs not found: $ROOT"
	exit 1
fi
echo "== $ROOT =="
find "$ROOT" -maxdepth 3 -type f -o -type l -o -type d | sed "s|^$ROOT||" | sort | sed -n '1,400p'
echo
echo "== Interesting files =="
for p in etc/passwd etc/shadow etc/init.d/rcS etc/rcS bin/sh usr/bin/httpd usr/sbin/httpd usr/sbin/telnetd usr/sbin/dropbear; do
	[ -e "$ROOT/$p" ] && echo "  $p"
done
