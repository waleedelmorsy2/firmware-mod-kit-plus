# Firmware Mod Kit (FMK)

A fork/working copy of Firmware Mod Kit with extra tooling and broader extraction support.

## What this version adds

- **Missing shared config restored**: `shared-ng.inc` + compatibility `common.inc` / `shared.inc`
- **Binwalk v2/v3 compatibility** (auto-detect + normalized scan parsing)
- **Improved extraction** (`extract-firmware.sh`):
  - safer footer/header handling
  - supports cases where filesystem starts at offset `0` (e.g. OpenWrt sysupgrade TAR images)
  - broader detection for: SquashFS, CramFS, JFFS2, YAFFS/YAFFS2, ROMFS, EXT2/3/4, UBI/UBIFS, CPIO, EROFS, TAR
  - fallback extract attempts when external tools are available (`unsquashfs`, `sasquatch`, `jefferson`, `7z`, `debugfs`, `ubireader_extract_files`, etc.)
- **Improved rebuild** (`build-firmware.sh`) with extra filesystem handlers/fallbacks
- **DD-WRT web UI/logo workflow helpers**:
  - `ddwrt-gui-extract.sh` / `ddwrt-gui-rebuild.sh` (auto-detect common `httpd/www` paths)
  - `ddwrt-logo.sh` to list/replace logo files in extracted DD-WRT web UI
- **Convenience CLI**: `./fmk ...`
- **Helper scripts**: firmware info/scan/raw extract/strings/list/get-cvimg helper

## Quick usage

```bash
./fmk help
./fmk info <firmware.bin>
./fmk scan <firmware.bin>
./fmk extract <firmware.bin> [out_dir]
./fmk build [fmk_dir] [-nopad|-min]
```

### DD-WRT logo modification

```bash
# 1) Extract firmware
./fmk extract firmware.bin fmk

# 2) Extract DD-WRT web UI
./fmk ddwrt-extract www fmk/rootfs

# 3) List/replace logo files
./fmk ddwrt-logo list www
./fmk ddwrt-logo replace /path/to/new_logo.png www
# or match a specific pattern
./fmk ddwrt-logo replace /path/to/new_logo.gif www '*logo*.gif'

# 4) Rebuild web UI and firmware
./fmk ddwrt-rebuild www fmk/rootfs
./fmk build fmk
```

## Optional tools (recommended)

Install as needed for better format coverage:

- `binwalk`
- `sasquatch`
- `jefferson`
- `ubi_reader` (`ubireader_extract_files`)
- `erofs-utils` (`fsck.erofs` / `mkfs.erofs`)
- `p7zip` (`7z`)
- `mtd-utils`

## Notes

- Some formats (especially UBI/UBIFS) are device/layout-specific and may require manual parameters.
- `get-cvimg.sh` is a helper for fetching `cvimg.c` from public sources when available; if it fails, place the file manually in `src/cvimg/cvimg.c`.

## Upstream / Credits

Firmware Mod Kit was originally created by Craig Heffner and Jeremy Collake (and contributors).  
This repository contains local modifications and helper scripts.
