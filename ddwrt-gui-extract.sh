#!/bin/bash

OUT="$1"
DIR="$2"

if [ "$DIR" == "" ]
then
	DIR="fmk/rootfs"
fi

if [ "$OUT" == "" ]
then
	OUT="www"
fi

if [ $UID -ne 0 ]
then
	SUDO="sudo"
fi

DIR=$(readlink -f $DIR)
OUT=$(readlink -f $OUT)

# Make sure we're operating out of the FMK directory
cd $(dirname $(readlink -f $0))

eval $(cat shared-ng.inc)
HTTPD="$DIR/usr/sbin/httpd"
WWW="$DIR/etc/www"
#KEYFILE="$DIR/webcomp.key"

# Auto-detect alternate common DD-WRT locations
if [ ! -e "$HTTPD" ]; then
	for p in "$DIR/usr/sbin/httpd" "$DIR/sbin/httpd" "$DIR/usr/bin/httpd"; do
		[ -e "$p" ] && HTTPD="$p" && break
	done
fi
if [ ! -e "$WWW" ]; then
	for p in "$DIR/etc/www" "$DIR/www" "$DIR/usr/www"; do
		[ -e "$p" ] && WWW="$p" && break
	done
fi

echo -e "Firmware Mod Kit (ddwrt-gui-extract) $VERSION, (c)2013 Craig Heffner, Jeremy Collake\nhttp://www.bitsum.com\n"

if [ ! -d "$DIR" ] || [ "$1" == "-h" ] || [ "$1" == "--help" ]
then
	echo -e "Usage: $0 [output directory] [rootfs directory]\n"
	exit 1
fi

if [ ! -e "$HTTPD" ] || [ ! -e "$WWW" ]
then
	echo "Unable to locate httpd / www files in directory $DIR. Quitting..."
	exit 1
fi

# Extract!
./src/webcomp-tools/webdecomp --httpd="$HTTPD" --www="$WWW" --dir="$OUT" --extract

