#!/bin/sh
# Compatibility shim for older scripts
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE:-$0}")" 2>/dev/null && pwd)"
if [ -f "$SCRIPT_DIR/shared-ng.inc" ]; then
	. "$SCRIPT_DIR/shared-ng.inc"
fi
