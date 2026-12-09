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

## الإضافات في هذه النسخة (وصف مختصر)

- إصلاح سكربتات FMK الأساسية عبر إضافة ملفات الإعداد المفقودة: `shared-ng.inc` وملفات التوافق `common.inc` و`shared.inc`.
- دعم **binwalk v2 و v3** تلقائيًا (اختيار النسخة المتاحة + تطبيع المخرجات لتعمل سكربتات الاستخراج).
- تحسين استخراج الفيرموير (`extract-firmware.sh`):
  - كشف أكثر أمانًا للهيدر/الفوتر.
  - دعم صور يبدأ فيها نظام الملفات من الإزاحة `0` (مثل صور OpenWrt sysupgrade بصيغة TAR).
  - دعم/كشف أوسع لصيغ: SquashFS, CramFS, JFFS2, YAFFS/YAFFS2, ROMFS, EXT2/3/4, UBI/UBIFS, CPIO, EROFS, TAR.
  - محاولات استخراج بديلة تلقائية عند توفر أدوات النظام (مثل `unsquatch`/`sasquatch`/`jefferson`/`7z`/`debugfs`/`ubireader_extract_files`).
- تحسين بناء الفيرموير (`build-firmware.sh`) مع دعم أوسع لبعض الأنظمة ومسارات fallback عند غياب أدوات معينة.
- تحسين سكربتات DD-WRT GUI:
  - كشف تلقائي لمسارات `httpd` و`www` الشائعة.
  - إصلاح متغير خاطئ في إعادة البناء.
- إضافة أداة تعديل لوجو DD-WRT (`ddwrt-logo.sh`) لعرض ملفات اللوجو واستبدالها مع نسخ احتياطي `.bak`.
- إضافة واجهة أوامر موحدة `./fmk` لتسهيل الاستخدام.
- إضافة سكربتات مساعدة: معلومات الفيرموير، فحص binwalk، استخراج بايتات خام، البحث عن نصوص، عرض محتوى rootfs، ومحاولة تحميل `cvimg.c`.

## كل الأوامر المتاحة

### الأوامر الأساسية (FMK)

```bash
./fmk help
./fmk info <firmware.bin>
./fmk scan <firmware.bin> [binwalk args...]
./fmk extract <firmware.bin> [output_dir]
./fmk build [fmk_dir] [-nopad|-min]
./fmk extract-multi <firmware.bin> [output_dir] [--AppendSize=NN]
./fmk build-multi [fmk_dir]
./fmk list [fmk_dir]
./fmk cleanup [fmk_dir]
```

### أوامر DD-WRT (واجهة الويب/اللوجو)

```bash
./fmk ddwrt-extract [www_out_dir] [rootfs_dir]
./fmk ddwrt-rebuild [www_dir] [rootfs_dir]
./fmk ddwrt-logo list [www_dir]
./fmk ddwrt-logo replace <new_logo> [www_dir] [match_glob]
```

أمثلة:

```bash
./fmk ddwrt-extract www fmk/rootfs
./fmk ddwrt-logo list www
./fmk ddwrt-logo replace ./mylogo.png www
./fmk ddwrt-logo replace ./mylogo.gif www '*logo*.gif'
./fmk ddwrt-rebuild www fmk/rootfs
```

### أوامر أدوات مساعدة

```bash
./fmk cvimg-get [output_dir]
./fmk cvimg-build
./fmk unsquash <image.squashfs> [out_dir]
./fmk uncramfs <image.cramfs> [out_dir]
./fmk uncpio <archive.cpio> [out_dir]
./fmk raw-extract <image> <offset> <size> <out_file>
./fmk strings <firmware.bin> [pattern]
```

### السكربتات المباشرة (بدون `fmk`)

```bash
./extract-firmware.sh <firmware.bin> [output_dir]
./build-firmware.sh [fmk_dir] [-nopad|-min]
./extract-multisquashfs-firmware.sh <firmware.bin> [output_dir] [--AppendSize=NN]
./build-multisquashfs-firmware.sh [fmk_dir]

./ddwrt-gui-extract.sh [www_out_dir] [rootfs_dir]
./ddwrt-gui-rebuild.sh [www_dir] [rootfs_dir]
./ddwrt-logo.sh list [www_dir]
./ddwrt-logo.sh replace <new_logo_file> [www_dir] [match_glob]

./firmware-info.sh <firmware.bin>
./binwalk-scan.sh <firmware.bin> [binwalk args...]
./raw-extract.sh <image> <offset_bytes> <size_bytes> <out_file>
./find-strings.sh <firmware.bin> [egrep-pattern]
./list-contents.sh [fmk_dir]

./unsquashfs_all.sh <squashfs_image> [output_dir]
./uncramfs_all.sh <cramfs_image> [output_dir] [-be|-le]
./uncpio.sh <cpio_archive> [output_dir]

./get-cvimg.sh [output_dir]
./build-cvimg.sh
./cleanup.sh
```

## أوامر مفيدة أثناء التطوير/الاختبار

```bash
# فحص سريع لصياغة السكربتات
bash -n shared-ng.inc common.inc extract-firmware.sh build-firmware.sh fmk

# تخطي بناء أدوات src أثناء الاختبار السريع للاستخراج
FMK_SKIP_BUILD=1 ./fmk extract <firmware.bin> /tmp/fmk-test
```

## ملاحظات سريعة

- أمر `./fmk ddwrt-*` مخصص لصور DD-WRT التي تحتوي Web UI مضغوط داخل `httpd/www`.
- بعض الصيغ (خصوصًا UBI/UBIFS) قد تحتاج أدوات/بارامترات خاصة بالجهاز.
- تمت إضافة `cvimg.c` + `apmib.h` (Realtek) تحت `src/cvimg/` مع أوامر `cvimg-get` / `cvimg-build` لبناء الأداة (`src/bin/cvimg`).
