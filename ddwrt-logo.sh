#!/bin/bash
# Manage DD-WRT web UI logo files (after ddwrt-gui-extract.sh)
set -e

usage() {
	cat <<EOF
Usage:
  $0 list [www_dir]
  $0 replace <new_logo_file> [www_dir] [match_glob]

Examples:
  $0 list www
  $0 replace /path/to/mylogo.png www
  $0 replace /path/to/mylogo.png www '*logo*.png'
  $0 replace /path/to/mylogo.gif www 'logo.gif'

Notes:
  - Run ddwrt-gui-extract.sh first (or ./fmk ddwrt-extract).
  - Default match glob is: *logo*
  - Matching is case-insensitive.
  - Original files are backed up once as <file>.bak
EOF
}

CMD="$1"
shift || true

case "$CMD" in
	list)
		DIR="${1:-www}"
		if [ ! -d "$DIR" ]; then
			echo "Directory not found: $DIR" >&2
			exit 1
		fi
		echo "Logo-like files in: $DIR"
		find "$DIR" -type f \( -iname '*logo*.png' -o -iname '*logo*.gif' -o -iname '*logo*.jpg' -o -iname '*logo*.jpeg' -o -iname '*logo*.svg' \) | sort || true
		;;
	replace)
		NEW="$1"
		DIR="${2:-www}"
		GLOB="${3:-*logo*}"
		if [ -z "$NEW" ] || [ "$NEW" = "-h" ] || [ "$NEW" = "--help" ]; then
			usage; exit 1
		fi
		if [ ! -f "$NEW" ]; then
			echo "New logo file not found: $NEW" >&2
			exit 1
		fi
		if [ ! -d "$DIR" ]; then
			echo "Directory not found: $DIR" >&2
			exit 1
		fi

		MATCHES_FILE=$(mktemp)
		find "$DIR" -type f -iname "$GLOB" | sort > "$MATCHES_FILE"
		if [ ! -s "$MATCHES_FILE" ]; then
			rm -f "$MATCHES_FILE"
			echo "No files matched '$GLOB' in $DIR" >&2
			echo "Try: $0 list $DIR" >&2
			exit 1
		fi

		COUNT=$(wc -l < "$MATCHES_FILE" | tr -d ' ')
		echo "Replacing $COUNT file(s) with: $NEW"
		while IFS= read -r f; do
			[ -z "$f" ] && continue
			if [ ! -f "$f.bak" ]; then
				cp -a "$f" "$f.bak"
				echo "  backup: $f.bak"
			fi
			cp -f "$NEW" "$f"
			echo "  replaced: $f"
		done < "$MATCHES_FILE"
		rm -f "$MATCHES_FILE"
		echo "Done. Rebuild DD-WRT web files with: ./ddwrt-gui-rebuild.sh $DIR <rootfs_dir>"
		;;
	""|-h|--help|help)
		usage
		;;
	*)
		echo "Unknown command: $CMD" >&2
		usage
		exit 1
		;;
esac
