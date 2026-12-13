# TWRP device tree — Samsung Galaxy A14 4G (SM-A145F)

TWRP 12.1 device tree for the Samsung Galaxy A14 4G (Exynos 850 / s5e3830,
codename `a14` / `a14nsxx`, model SM-A145F).

Everything here is derived from the stock Android 15 firmware
**A145FXXSGDZK1** (`AP3A.240905.015.A2`, security patch 2026-11) and from the
public A14 TWRP tree by clangsdorff (see *Credits*).

```
BoardConfig.mk              board, kernel, partition and TWRP flags
device.mk                   packages (watchdogd, decrypt helpers, crash_dump)
twrp_a145f.mk               product definition (twrp_a145f-eng)
AndroidProducts.mk          lunch choices
recovery.fstab              TWRP fstab (erofs logical partitions + Samsung ones)
mkboot/bootimg.mk           recovery.img rule with the SEANDROIDENFORCE marker
prebuilt/kernel             stock kernel Image (39,143,936 bytes)
prebuilt/dtb.img            stock dtb section of recovery.img (142,500 bytes)
prebuilt/recovery_dtbo.img  stock recovery_dtbo section (910,508 bytes)
prebuilt/dtbo.img           stock dtbo partition image (8 MiB partition dump)
prebuilt/bootimg_version.mk stock os_version / os_patch_level (15.0.0 / 2026-11)
recovery/root/              ramdisk overlay: init rc, modules, firmware,
                            decrypt/rom-mount helpers, twrp.flags
recovery/root/system/bin/   helper scripts incl. twrp-diag.sh (boot diagnostics)
decrypt/                    langsdorff_decrypt + gk_verify (Soong modules)
patches/                    TWRP source patches (applied to bootable/recovery)
scripts/extract_stock.py    regenerate all of the above from a stock dump
.github/workflows/build.yml CI build (TWRP 12.1, twrp_a145f-eng)
```

## Why the stock kernel and not a custom one?

Samsung's recovery partition is a self-contained **boot header v2** image: the
bootloader does not load `vendor_boot` when booting recovery. The stock
`recovery.img` therefore contains the kernel, the recovery ramdisk, the
recovery DTBO **and** all 254 kernel modules (37 MB) plus the touch firmware in
its ramdisk. `boot.img` and `recovery.img` carry the same 39,143,936-byte
kernel, which this tree uses verbatim (`TARGET_FORCE_PREBUILT_KERNEL`).

The stock kernel has `CONFIG_SECURITY_SELINUX_BOOTPARAM` disabled, so SELinux
is *not* switched by `androidboot.selinux` by itself. This tree is built as
`twrp_a145f-eng`, which compiles init with `ALLOW_PERMISSIVE_SELINUX=1`; the
boot cmdline additionally passes `androidboot.selinux=permissive`. Recovery
runs permissively, exactly like the reference A14 tree.

## Building

Requirements: Linux x86_64, ~200 GB free disk, 16 GB RAM (swap helps).

```bash
mkdir -p ~/twrp && cd ~/twrp
repo init --depth=1 -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-12.1
repo sync -c -j8 --force-sync --no-clone-bundle --no-tags

# put this tree at device/samsung/a14
mkdir -p device/samsung
git clone <this-repo> device/samsung/a14   # or rsync/cp -a

# the TWRP patches are required (decrypt flow, fbdev, MTP, logical flashing)
cd bootable/recovery
for p in ../../device/samsung/a14/patches/*.patch; do git apply "$p"; done
cd ../..

source build/envsetup.sh
lunch twrp_a145f-eng
mka recoveryimage
```

The output is `out/target/product/a14/recovery.img`. The CI workflow does the
same and packages an Odin tarball containing only the recovery image. The tree
does not ship a `vbmeta.img`; flash your own disabled-verity vbmeta separately.

### Regenerating the prebuilts

```bash
scripts/extract_stock.py --stock-dir /path/to/stock --device-dir .
```

`/path/to/stock` must contain `recovery.img` (or `recovery.img.lz4`) and
`dtbo.img` form the stock AP file. The script extracts the kernel, dtb,
recovery_dtbo and dtbo, regenerates `prebuilt/bootimg_version.mk`, and copies
`lib/modules` + `vendor/firmware` from the stock ramdisk.

## Flashing

1. Unlock the bootloader (`OEM unlocking` in developer options, then
   `fastboot oem unlock`), which wipes the device.
2. Boot to download mode and flash the recovery image with Odin (AP slot). The
   tree deliberately does **not** contain a `vbmeta.img`; on a firmware with
   verified boot enabled, also flash your own vbmeta with AVB flags=3 (verity
   and verification disabled) — otherwise the bootloader rejects the custom
   recovery:

   ```
   tar -H ustar -cf twrp.tar recovery.img
   md5sum -t twrp.tar >> twrp.tar && mv twrp.tar twrp.tar.md5
   ```

   You can add your own `vbmeta.img` to the same tar if you prefer a single
   flash.
3. After flashing, boot directly to recovery (`Vol Up + Power`, cable
   unplugged). Letting the ROM boot first may restore the stock recovery.

The recovery image also carries the Samsung `SEANDROIDENFORCE` marker (written
by `mkboot/bootimg.mk` after the last boot-image section, before the AVB hash
footer), matching the layout of the stock image.

## /data decryption (FBE)

TWRP 12.1's own fscrypt path expects Keymaster 4 HIDL, while this firmware only
ships **KeyMint AIDL** (TEEGRIS). The tree therefore keeps `TW_INCLUDE_CRYPTO`
on but does the unwrap through the firmware's own TEE stack:

* `fstab_crypto.sh` adds the metadata-encryption flags to `/data` before TWRP
  parses the fstab (only when `/metadata/vold/metadata_encryption` exists).
* `decrypt.sh` + `decrypt_stack.sh` mount `system`/`vendor` from
  `/dev/block/mapper`, start `tzdaemon`, `tzts_daemon`, the KeyMint and
  Gatekeeper services, and call `langsdorff_decrypt` to unwrap the
  metadata key. `rom_mount.sh`/`hal_run.sh` do the mounts and the linker
  bootstrap.
* `init.recovery.s5e3830.rc` starts all of the above and keeps the Exynos
  watchdog fed (`watchdogd 10 20`).

The `patches/` directory contains the TWRP-side changes this flow depends on
(early decrypt wait, fscrypt policies through the decrypt ref, data remount,
logical partition flashing, MTP reopen, fbdev RGBA, ...). See
`patches/README.md`.

## Diagnostics (`diag.txt`)

About 45 seconds after boot, a oneshot init service
(`twrpdiag` in `init.recovery.s5e3830.rc`) runs
`recovery/root/system/bin/twrp-diag.sh`. It writes a `twrp-diag/` folder to the
first writable location — internal storage, the microSD card, `/cache` or
`/metadata` — so the files survive a reboot; a volatile copy stays in
`/tmp/twrp-diag`.

The file to send when reporting a problem is `diag.txt`. It contains: kernel
cmdline/version and dmesg, loaded modules and the `s3c2410_wdt` parameters,
input/touch devices and touch-firmware files, display/fb0 and backlight state,
thermal zones, power supplies, CPU/memory, block devices, raw `misc`/boot
headers, super logical partitions, mounts, fstab and twrp.flags, USB/OTG state,
regulator summary, TWRP settings and the TEE/KeyMint decryption flow
(`/tmp/decrypt.log`, service states, EFS and metadata key). `recovery.log`,
`logcat.txt`, the previous boot's `last_kmsg`/pstore and the decrypt logs are
copied next to it.

The helper is read-only apart from its own output folder; delete the `twrpdiag`
service block and the script for a production build.

## Notes / limitations

* The recovery kernel is the stock Samsung kernel; no custom kernel features
  (overclock, extra filesystems) are available.
* Super partition values (`BOARD_SUPER_PARTITION_SIZE 7717519360`,
  `group_basic 7713325056`) come from the stock super metadata. The logical
  partition list is `system vendor product odm system_dlkm vendor_dlkm` (this
  firmware has no separate `system_ext` image, and the stock vbmeta has no
  descriptor for it); logical image flashing is enabled through patch 0008.
  Android 12's build system does not know `system_dlkm`, so it is absent from
  `BOARD_GROUP_BASIC_PARTITION_LIST`; TWRP still mounts it at runtime from the
  device's super metadata via `recovery.fstab`.
* EROFS is used for the read-only logical partitions (kernel + TWRP support
  both). `/data` is f2fs, `/metadata`/EFS/CACHE are ext4.
* `prebuilt/vbmeta.img` is not part of this tree. `recovery.img` is signed with
  the AOSP test key; on a verification-enabled firmware flash your own
  flags=3 vbmeta, and the bootloader must be unlocked.

## Credits

* [clangsdorff/twrp_device_samsung_a14](https://github.com/clangsdorff/twrp_device_samsung_a14)
  — the reference TWRP 12.1 tree for the same SM-A145F; BoardConfig, fstab,
  TWRP flags, init rc, decrypt stack, patches and CI workflow are adapted from
  it.
* TeamWin Recovery Project.
* [physwizz/a145f-a14-TWRP-11-dt](https://github.com/physwizz/a145f-a14-TWRP-11-dt)
  — earlier A145F tree used to cross-check partition names.

---

## ساخت سریع (فارسی)

```bash
repo init --depth=1 -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-12.1
repo sync -c -j8
mkdir -p device/samsung && cp -a /root/twrp_device_samsung_a145f device/samsung/a14
cd bootable/recovery && for p in ../../device/samsung/a14/patches/*.patch; do git apply "$p"; done && cd ../..
source build/envsetup.sh && lunch twrp_a145f-eng && mka recoveryimage
```

خروجی: `out/target/product/a14/recovery.img`. برای Odin، همان فایل را داخل یک
tar بگذارید (دستور در بخش Flashing). این درخت `vbmeta.img` ندارد؛ اگر
verification روشن است، vbmeta خودتان را با `flags=3` جداگانه فلش کنید. بوت‌لودر
باید آنلاک باشد و بعد از فلش، مستقیم وارد ریکاوری شوید.

### فایل تشخیصی `diag.txt`

حدود ۴۵ ثانیه بعد از بوت، سرویس `twrpdiag` اسکریپت
`recovery/root/system/bin/twrp-diag.sh` را اجرا می‌کند و پوشه‌ی `twrp-diag/` را
روی اولین مقصد قابل‌نوشتن (حافظه داخلی، کارت microSD، `/cache` یا `/metadata`)
می‌سازد. فایل مهم آن `diag.txt` است و شامل dmesg، ماژول‌ها، تاچ/نمایشگر،
USB/OTG، رگولاتورها، پارتیشن‌ها و وضعیت رمزگشایی TEE است؛ `recovery.log`,
`logcat.txt` و لاگ‌های رمزگشایی هم کنارش کپی می‌شوند. برای گزارش باگ، همان
`diag.txt` کافی است.
