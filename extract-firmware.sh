#!/bin/bash
BINDIR=`dirname $0`
. "$BINDIR/common.inc"

IMG="${1}"
DIR="${2}"

if [ "${DIR}" = "" ]; then
	DIR="fmk"
fi

# Need to extract file systems as ROOT
if [ "$(id -ru)" != "0" ]; then
	SUDO="sudo"
else
	SUDO=""
fi

IMG=$(readlink -f "$IMG")
DIR=$(readlink -f "$DIR")

# Make sure we're operating out of the FMK directory
cd $(dirname $(readlink -f $0))

# Source in/Import shared settings. ${DIR} MUST be defined prior to this!
. ./shared-ng.inc

printf "Firmware Mod Kit (extract) ${VERSION}, (c)2011-2013 Craig Heffner, Jeremy Collake\n\n"

# Check usage
if [ "${IMG}" = "" ] || [ "${IMG}" = "-h" ]; then
	printf "Usage: ${0} <firmware image>\n\n"
	exit 1
fi

if [ ! -f "${IMG}" ]; then
	echo "File does not exist!"
	exit 1
fi

if [ -e "${DIR}" ]; then
	echo "Directory ${DIR} already exists! Quitting..."
	exit 1
fi

Build_Tools

# Get the size, in bytes, of the target firmware image
FW_SIZE=$(ls -l "${IMG}" | cut -d' ' -f5)

# Create output directories
mkdir -p "${DIR}/logs"
mkdir -p "${DIR}/image_parts"

echo "Scanning firmware..."

# Log binwalk results to the ${BINLOG} file.
# Uses binwalk_scan() from shared-ng.inc (supports binwalk v2 and v3).
binwalk_scan "${IMG}" "${BINLOG}"

# Set Internal Field Separator (IFS) via two lines to newline only (bashism would be $'\n')
IFS='
'

# Header image offset is ALWAYS 0. Header checksums are simply updated by build-ng.sh.
HEADER_IMAGE_OFFSET=0

# Loop through binwalk log file (line-safe)
while IFS= read -r LINE; do
	[ -z "$LINE" ] && continue
	# Get decimal file offset and the first word of the description
	OFFSET=$(echo ${LINE} | awk '{print $1}')
	DESCRIPTION=$(echo ${LINE} | awk '{print tolower($3)}')
	LINE_LC=$(echo "${LINE}" | tr 'A-Z' 'a-z')

	# Offset 0 is firmware header (but may also be a container like tar/cpio)
	if [ "${OFFSET}" = "0" ]; then
		HEADER_OFFSET=${OFFSET}
		HEADER_TYPE=${DESCRIPTION}
		HEADER_SIZE=$(echo ${LINE} | sed -e 's/.*header size: //' | cut -d' ' -f1)
		HEADER_IMAGE_SIZE=$(echo ${LINE} | sed -e 's/.*image size: //' | cut -d' ' -f1)
		# Special case: tar/cpio archive at offset 0 is the payload container itself
		if [ "${FS_OFFSET}" = "" ] && echo "${LINE_LC}" | grep -Eqi "posix tar archive|ustar archive|tar archive|cpio archive|ascii cpio"; then
			FS_OFFSET=0
			if echo "${LINE_LC}" | grep -Eqi "cpio archive|ascii cpio"; then FS_TYPE="cpio"; fi
			if echo "${LINE_LC}" | grep -Eqi "posix tar archive|ustar archive|tar archive"; then FS_TYPE="tar"; fi
			ENDIANESS="-le"
			FS_COMPRESSION="unknown"
		fi

	# Detect common filesystem/container signatures
	elif [ "${FS_OFFSET}" = "" ] && echo "${LINE_LC}" | grep -Eqi "squashfs filesystem|cramfs filesystem|jffs2 filesystem|yaffs filesystem|romfs filesystem|ext2 filesystem|ext3 filesystem|ext4 filesystem|ubifs filesystem|ubi erase count header|cpio archive|ascii cpio|erofs filesystem|posix tar archive|ustar archive|tar archive"; then
		FS_OFFSET=${OFFSET}
		# normalize type
		if echo "${LINE_LC}" | grep -qi "squashfs filesystem"; then FS_TYPE="squashfs"; fi
		if echo "${LINE_LC}" | grep -qi "cramfs filesystem"; then FS_TYPE="cramfs"; fi
		if echo "${LINE_LC}" | grep -qi "jffs2 filesystem"; then FS_TYPE="jffs2"; fi
		if echo "${LINE_LC}" | grep -qi "yaffs filesystem"; then FS_TYPE="yaffs"; fi
		if echo "${LINE_LC}" | grep -qi "romfs filesystem"; then FS_TYPE="romfs"; fi
		if echo "${LINE_LC}" | grep -qi "erofs filesystem"; then FS_TYPE="erofs"; fi
		if echo "${LINE_LC}" | grep -Eqi "ext2 filesystem|ext3 filesystem|ext4 filesystem"; then FS_TYPE="ext2"; fi
		if echo "${LINE_LC}" | grep -Eqi "ubifs filesystem|ubi erase count header"; then FS_TYPE="ubifs"; fi
		if echo "${LINE_LC}" | grep -Eqi "cpio archive|ascii cpio"; then FS_TYPE="cpio"; fi
		if echo "${LINE_LC}" | grep -Eqi "posix tar archive|ustar archive|tar archive"; then FS_TYPE="tar"; fi

		# Endianess
		if echo "${LINE_LC}" | grep -qi "big endian"; then
			ENDIANESS="-be"
		elif echo "${LINE_LC}" | grep -qi "little endian"; then
			ENDIANESS="-le"
		else
			ENDIANESS="-le"
		fi

		# Compression type
		if echo "${LINE_LC}" | grep -qi "zstd"; then
			FS_COMPRESSION="zstd"
		elif echo "${LINE_LC}" | grep -qi "lz4"; then
			FS_COMPRESSION="lz4"
		elif echo "${LINE_LC}" | grep -qi "gzip"; then
			FS_COMPRESSION="gzip"
		elif echo "${LINE_LC}" | grep -qi "xz compression"; then
			FS_COMPRESSION="xz"
		elif echo "${LINE_LC}" | grep -qi "lzma"; then
			FS_COMPRESSION="lzma"
		else
			FS_COMPRESSION="unknown"
		fi

		# Block size (used only by squashfs)
		if echo "${LINE_LC}" | grep -qi "blocksize"; then
			FS_BLOCKSIZE=$(echo "${LINE}" | sed -n 's/.*blocksize:[[:space:]]*\([0-9][0-9]*\).*/\1/p' | head -1)
		fi
	fi
done < <(sort -n ${BINLOG} | grep -v -e '^DECIMAL' -e '^---')

# Header image size is everything from the header image offset (0) up to the file system
if [ -n "${FS_OFFSET}" ]; then
	HEADER_IMAGE_SIZE=$((${FS_OFFSET}-${HEADER_IMAGE_OFFSET}))
else
	HEADER_IMAGE_SIZE=0
fi

# Extract the header + image up to the file system (skip if FS starts at 0, e.g. tar-wrapped images)
if [ "${HEADER_IMAGE_SIZE}" -gt 0 ]; then
	echo "Extracting ${HEADER_IMAGE_SIZE} bytes of ${HEADER_TYPE} header image at offset ${HEADER_IMAGE_OFFSET}"
	dd if="${IMG}" bs=1 skip=${HEADER_IMAGE_OFFSET} count=${HEADER_IMAGE_SIZE} of="${HEADER_IMAGE}" 2>/dev/null
else
	echo "No separate header image to extract (filesystem starts at offset 0 or unknown)."
	: > "${HEADER_IMAGE}"
fi

FOOTER_SIZE=0
FOOTER_OFFSET=0

# Footer detection (best-effort, safe)
FOOTER_SIZE=0
FOOTER_OFFSET=0
FOOTER_FIRST=0
FOOTER_LAST=0
if command -v hexdump >/dev/null 2>&1; then
	hexdump -C "$IMG" | tail -11 | sed -n '/^\*/,$p' > "${DIR}/footer.txt" 2>/dev/null || true
	FOOTER_FIRST_HEX=$(head -2 "${DIR}/footer.txt" 2>/dev/null | tail -1 | awk '{print $1}' | tr -cd '0-9a-fA-F')
	FOOTER_LAST_HEX=$(tail -1 "${DIR}/footer.txt" 2>/dev/null | awk '{print $1}' | tr -cd '0-9a-fA-F')
	if [ -n "$FOOTER_FIRST_HEX" ] && [ -n "$FOOTER_LAST_HEX" ]; then
		FOOTER_FIRST=$((16#$FOOTER_FIRST_HEX))
		FOOTER_LAST=$((16#$FOOTER_LAST_HEX))
		if [ "$FOOTER_LAST" -gt "$FOOTER_FIRST" ]; then
			FOOTER_SIZE=$(($FOOTER_LAST - $FOOTER_FIRST))
		else
			FOOTER_SIZE=0
		fi
		echo "Footer scan: first=$FOOTER_FIRST last=$FOOTER_LAST size=$FOOTER_SIZE"
	else
		FOOTER_SIZE=0
	fi
else
	FOOTER_SIZE=0
fi

#If a footer was found, dump it out
if [ "${FOOTER_SIZE}" != "0" ]; then
	FOOTER_OFFSET=${FOOTER_FIRST}
	echo "Extracting ${FOOTER_SIZE} byte footer from offset ${FOOTER_FIRST}"
	dd if="${IMG}" bs=1 skip=${FOOTER_FIRST} count=${FOOTER_SIZE} of="${FOOTER_IMAGE}" 2>/dev/null
else
	FOOTER_OFFSET=${FW_SIZE}
fi

# Safety checks
if [ -z "${FS_OFFSET}" ]; then
	# Fallback: file(1) may identify container types binwalk misses/parses oddly
	FILE_DESC=$(file -b "${IMG}" 2>/dev/null | tr 'A-Z' 'a-z')
	if echo "$FILE_DESC" | grep -Eqi "posix tar archive|ustar archive|tar archive"; then
		FS_OFFSET=0
		FS_TYPE="tar"
		ENDIANESS="-le"
		FS_COMPRESSION="unknown"
	elif echo "$FILE_DESC" | grep -Eqi "cpio archive|ascii cpio"; then
		FS_OFFSET=0
		FS_TYPE="cpio"
		ENDIANESS="-le"
		FS_COMPRESSION="unknown"
	fi
fi
if [ -z "${FS_OFFSET}" ]; then
	echo "ERROR: No supported file system found! Aborting..."
	rm -rf "${DIR}"
	exit 1
fi
if [ "${FOOTER_OFFSET}" = "0" ] || [ -z "${FOOTER_OFFSET}" ]; then
	FOOTER_OFFSET=${FW_SIZE}
fi
if [ "${FOOTER_OFFSET}" -le "${FS_OFFSET}" ]; then
	FOOTER_OFFSET=${FW_SIZE}
	FOOTER_SIZE=0
fi

# Extract filesystem, which is everything from $FS_OFFSET to $FOOTER_OFFSET.
echo "Extracting ${FS_TYPE} file system at offset ${FS_OFFSET}"
dd if="${IMG}" bs=1 skip=${FS_OFFSET} count=$((${FOOTER_OFFSET}-${FS_OFFSET})) of="${FSIMG}" 2>/dev/null

# Try to determine if there is a footer at the end of the firmware image.
# Grab the last 10 lines of a hexdump of the firmware image, excluding the
# last line in the hexdump. Reverse the line order and replace any lines
# that start with '*' with the word 'FILLER'.
# for LINE in $(hexdump -C ${IMG} | tail -11 | head -10 | sed -n '1!G;h;$p' | sed -e 's/^*/FILLER/')
#  do
# 	if [ "${LINE}" = "FILLER" ]; then
# 		break
# 	else
# 		FOOTER_SIZE=$((${FOOTER_SIZE}+16))
# 	fi
# done
# 
# # If a footer was found, dump it out
# if [ "${FOOTER_SIZE}" != "0" ]; then
# 	FOOTER_OFFSET=$((${FW_SIZE}-${FOOTER_SIZE}))
# 	echo "Extracting ${FOOTER_SIZE} byte footer from offset ${FOOTER_OFFSET}"
# 	dd if="${IMG}" bs=1 skip=${FOOTER_OFFSET} count=${FOOTER_SIZE} of="${FOOTER_IMAGE}" 2>/dev/null
# else
# 	FOOTER_OFFSET=${FW_SIZE}
# fi

# Log the parsed values to the CONFLOG for use when re-building the firmware
echo "FW_SIZE='${FW_SIZE}'" > ${CONFLOG}
echo "HEADER_TYPE='${HEADER_TYPE}'" >> ${CONFLOG}
echo "HEADER_SIZE='${HEADER_SIZE}'" >> ${CONFLOG}
echo "HEADER_IMAGE_SIZE='${HEADER_IMAGE_SIZE}'" >> ${CONFLOG}
echo "HEADER_IMAGE_OFFSET='${HEADER_IMAGE_OFFSET}'" >> ${CONFLOG}
echo "FOOTER_SIZE='${FOOTER_SIZE}'" >> ${CONFLOG}
echo "FOOTER_OFFSET='${FOOTER_OFFSET}'" >> ${CONFLOG}
echo "FS_TYPE='${FS_TYPE}'" >> ${CONFLOG}
echo "FS_OFFSET='${FS_OFFSET}'" >> ${CONFLOG}
echo "FS_COMPRESSION='${FS_COMPRESSION}'" >> ${CONFLOG}
echo "FS_BLOCKSIZE='${FS_BLOCKSIZE}'" >> ${CONFLOG}
echo "ENDIANESS='${ENDIANESS}'" >> ${CONFLOG}

# Extract the file system and save the MKFS variable to the CONFLOG
case ${FS_TYPE} in
	"squashfs")
		echo "Extracting SquashFS file system..."
		FS_ARGS=""
		FS_MKFS=$(${SUDO} ./unsquashfs_all.sh "${FSIMG}" "${ROOTFS}" 2>/dev/null | grep MKFS)
		if [ "${FS_MKFS}" = "" ] && command -v unsquashfs >/dev/null 2>&1; then
			echo "Bundled unsquashfs failed, trying system unsquashfs..."
			${SUDO} unsquashfs -dest "${ROOTFS}" "${FSIMG}" >/dev/null 2>&1 && FS_MKFS="MKFS=\"$(command -v mksquashfs 2>/dev/null || echo mksquashfs)\""
		fi
		if [ "${FS_MKFS}" = "" ] && command -v sasquatch >/dev/null 2>&1; then
			echo "Trying sasquatch..."
			${SUDO} sasquatch -dest "${ROOTFS}" "${FSIMG}" >/dev/null 2>&1 && FS_MKFS="MKFS=\"$(command -v sasquatch 2>/dev/null)\""
		fi
		echo ${FS_MKFS} >> "${CONFLOG}"
		MKFS=$(echo ${FS_MKFS} | awk  -F"[=]" '{print $2}' | sed 's/\"//g')
		if [ "${MKFS}" != "" ]; then
		    MKFS_DIR=$(dirname ${MKFS})
		    UNSQUASHFS="${MKFS_DIR}/unsquashfs"
		    if [ -x "${UNSQUASHFS}" ]; then
		        #Xattrs are not stored
		        Xattrs=$(${UNSQUASHFS} -s ${FSIMG} 2>/dev/null | grep -i Xattrs)
		        if [ "${Xattrs}" != "" ]; then
		            if [ "$(echo ${Xattrs} | grep -i not)" != "" ]; then
		                echo "COMP_XZ_XATTRS='-no-xattrs'" >> ${CONFLOG}
		            fi
		        fi
		        #Number of ids 5
		        NumOfIds=$(${UNSQUASHFS} -s ${FSIMG} 2>/dev/null | grep -i "Number of ids")
		        if [ "${NumOfIds}" != "" ]; then
		            if [ "$(echo ${NumOfIds} | grep -P '\d+' -o)" = "1" ]; then
		                echo "COMP_XZ_ALL_ROOT='-all-root'" >> ${CONFLOG}
		            fi
		        fi
		    fi
		fi
		if [ "${FS_COMPRESSION}" = "xz" ]; then
		    if [ "$(echo $MKFS | grep 'squashfs-4.2')" != "" ]; then
		        typeset -u XZ_MAGIC
		        #FD377A585A xz block magic 7zXZ, '-noappend' offset is 96 without '-noappend' offeset is 106
		        XZ_MAGIC=$(dd if="${FSIMG}" bs=1 count=5 skip=96 2>/dev/zero | xxd -p 2>/dev/null)
		        if [ "${XZ_MAGIC}" = "FD377A585A" ]; then
		            FS_ARGS="${FS_ARGS} -noappend"
		            echo "FS_ARGS='${FS_ARGS}'" >> ${CONFLOG}
		        fi
		    fi
		fi
		;;
	"cramfs")
		echo "Extracting CramFS file system..."
		${SUDO} ./uncramfs_all.sh "${FSIMG}" "${ROOTFS}" ${ENDIANESS} 2>/dev/null | grep MKFS >> "${CONFLOG}"
		if [ ! -d "${ROOTFS}" ] || [ "$(ls "${ROOTFS}" 2>/dev/null)" = "" ]; then
			if command -v 7z >/dev/null 2>&1; then
				echo "Trying 7z fallback for cramfs..."
				mkdir -p "${ROOTFS}" && 7z x -o"${ROOTFS}" "${FSIMG}" >/dev/null 2>&1 || true
			fi
		fi
		;;
	"yaffs"|"yaffs2")
		echo "Extracting YAFFS file system..."
		if [ -x ./src/yaffs2utils/unyaffs2 ]; then
			${SUDO} ./src/yaffs2utils/unyaffs2 "${FSIMG}" "${ROOTFS}" 2>/dev/null
		elif command -v unyaffs >/dev/null 2>&1; then
			${SUDO} unyaffs -o "${ROOTFS}" "${FSIMG}" 2>/dev/null || ${SUDO} unyaffs "${FSIMG}" "${ROOTFS}" 2>/dev/null || true
		fi
		echo "MKFS='./src/yaffs2utils/mkyaffs2'" >> "${CONFLOG}"
		;;
	"jffs2")
		echo "Extracting JFFS2 file system..."
		if [ -x ./src/jffs2/unjffs2 ]; then
			${SUDO} ./src/jffs2/unjffs2 "${FSIMG}" 1>&2 2>/dev/null
			# unjffs2 extracts to hard-coded directory of 'rootfs'
			if [ -e "rootfs" ] && [ ! -e "${ROOTFS}" ]; then
				${SUDO} mv rootfs "${ROOTFS}"
			elif [ -e "rootfs" ] && [ -e "${ROOTFS}" ]; then
				${SUDO} cp -a rootfs/* "${ROOTFS}/" 2>/dev/null || true
				${SUDO} rm -rf rootfs
			fi
		fi
		if [ ! -d "${ROOTFS}" ] || [ "$(ls "${ROOTFS}" 2>/dev/null)" = "" ]; then
			if command -v jefferson >/dev/null 2>&1; then
				echo "Trying jefferson fallback for JFFS2..."
				${SUDO} jefferson "${FSIMG}" -d "${ROOTFS}" >/dev/null 2>&1 || true
			fi
		fi
		echo "MKFS='./src/jffs2/mkfs.jffs2'" >> "${CONFLOG}"
		;;
	"cpio")
		echo "Extracting CPIO archive..."
		mkdir -p "${ROOTFS}"
		( cd "${ROOTFS}" && ${SUDO} cpio -idm --no-absolute-filenames < "${FSIMG}" 2>/dev/null ) || \
		( cd "${ROOTFS}" && ${SUDO} cpio -id --no-absolute-filenames < "${FSIMG}" 2>/dev/null ) || true
		echo "MKFS='cpio'" >> "${CONFLOG}"
		;;
	"romfs")
		echo "Extracting ROMFS file system..."
		if command -v romfsck >/dev/null 2>&1; then
			${SUDO} romfsck -x "${ROOTFS}" "${FSIMG}" >/dev/null 2>&1 || true
		elif command -v genromfs >/dev/null 2>&1 && command -v 7z >/dev/null 2>&1; then
			mkdir -p "${ROOTFS}" && 7z x -o"${ROOTFS}" "${FSIMG}" >/dev/null 2>&1 || true
		else
			echo "ROMFS extractor not found (romfsck). Leaving image only."
		fi
		echo "MKFS='genromfs'" >> "${CONFLOG}"
		;;
	"ext2"|"ext3"|"ext4")
		echo "Extracting EXT filesystem..."
		mkdir -p "${ROOTFS}"
		EXTRACTED=0
		if command -v debugfs >/dev/null 2>&1; then
			# debugfs can dump files; use rdump
			${SUDO} debugfs -R "rdump / \"${ROOTFS}\"" "${FSIMG}" >/dev/null 2>&1 && EXTRACTED=1 || true
		fi
		if [ "$EXTRACTED" = "0" ] && command -v 7z >/dev/null 2>&1; then
			7z x -o"${ROOTFS}" "${FSIMG}" >/dev/null 2>&1 && EXTRACTED=1 || true
		fi
		if [ "$EXTRACTED" = "0" ]; then
			echo "EXT extractor not found (debugfs/7z). Attempting loop mount..."
			TMPMNT="${DIR}/_mnt_ext"
			mkdir -p "${TMPMNT}"
			if ${SUDO} mount -o loop,ro "${FSIMG}" "${TMPMNT}" 2>/dev/null; then
				${SUDO} cp -a "${TMPMNT}/." "${ROOTFS}/" 2>/dev/null || true
				${SUDO} umount "${TMPMNT}" 2>/dev/null || true
				EXTRACTED=1
			fi
			rmdir "${TMPMNT}" 2>/dev/null || true
		fi
		echo "MKFS='mkfs.ext2'" >> "${CONFLOG}"
		;;
	"ubifs"|"ubi")
		echo "Extracting UBI/UBIFS image..."
		mkdir -p "${ROOTFS}"
		if command -v ubireader_extract_files >/dev/null 2>&1; then
			${SUDO} ubireader_extract_files -o "${DIR}/_ubifs" "${FSIMG}" >/dev/null 2>&1 || true
			# copy extracted contents if found
			if [ -d "${DIR}/_ubifs" ]; then
				${SUDO} cp -a "${DIR}/_ubifs/." "${ROOTFS}/" 2>/dev/null || true
			fi
		elif command -v ubidump >/dev/null 2>&1; then
			${SUDO} ubidump "${FSIMG}" --savedir "${ROOTFS}" >/dev/null 2>&1 || true
		else
			echo "UBIFS extractor not found (install ubi_reader: pip install ubi_reader)."
		fi
		echo "MKFS='mkfs.ubifs'" >> "${CONFLOG}"
		;;
	"erofs")
		echo "Extracting EROFS file system..."
		mkdir -p "${ROOTFS}"
		if command -v fsck.erofs >/dev/null 2>&1; then
			${SUDO} fsck.erofs --extract="${ROOTFS}" "${FSIMG}" >/dev/null 2>&1 || true
		elif command -v dump.erofs >/dev/null 2>&1; then
			${SUDO} dump.erofs --ls --path=/ "${FSIMG}" >/dev/null 2>&1 || true
			echo "dump.erofs found but auto-extract not performed; use fsck.erofs --extract."
		else
			echo "EROFS extractor not found (install erofs-utils)."
		fi
		echo "MKFS='mkfs.erofs'" >> "${CONFLOG}"
		;;
	"tar")
		echo "Extracting TAR archive..."
		mkdir -p "${ROOTFS}"
		${SUDO} tar -xf "${FSIMG}" -C "${ROOTFS}" 2>/dev/null || tar -xf "${FSIMG}" -C "${ROOTFS}" 2>/dev/null || true
		# If archive contains a single rootfs-like dir, keep as-is; user can inspect
		echo "MKFS='tar'" >> "${CONFLOG}"
		;;
	*)
		echo "Unsupported file system '${FS_TYPE}'! Attempting generic extraction..."
		mkdir -p "${ROOTFS}"
		if command -v 7z >/dev/null 2>&1; then
			7z x -o"${ROOTFS}" "${FSIMG}" >/dev/null 2>&1 || true
		fi
		if [ "$(ls -A "${ROOTFS}" 2>/dev/null)" = "" ] && command -v binwalk >/dev/null 2>&1; then
			# last-resort: let binwalk extract nested contents beside image
			(cd "${DIR}" && binwalk -e "${FSIMG}" >/dev/null 2>&1) || true
		fi
		echo "MKFS='unknown'" >> "${CONFLOG}"
		;;
esac

# Check if file system extraction was successful
if [ -d "${ROOTFS}" ] && [ "$(ls -A "${ROOTFS}" 2>/dev/null)" != "" ]; then
	echo "Firmware extraction successful!"
	echo "Firmware parts can be found in '${DIR}/*'"
else
	echo "Warning: filesystem image extracted but rootfs content may be empty or unsupported for auto-unpack."
	echo "Firmware parts can be found in '${DIR}/*' (including raw ${FSIMG})"
fi

exit 0
