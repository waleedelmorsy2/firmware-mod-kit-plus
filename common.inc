#!/bin/sh
# Compatibility shim - some scripts source common.inc
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE:-$0}")" 2>/dev/null && pwd)"
if [ -f "$SCRIPT_DIR/shared-ng.inc" ]; then
	. "$SCRIPT_DIR/shared-ng.inc"
fi
