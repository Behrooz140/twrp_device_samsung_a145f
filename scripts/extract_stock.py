#!/usr/bin/env python3
#
# Regenerate the prebuilts and the recovery ramdisk overlays of this device
# tree from a stock Samsung firmware dump (SM-A145F / a14nsxx).
#
# The tree ships with everything already extracted, so this script is only
# needed when moving to a newer firmware or to document where the files came
# from.  It reads the stock images from --stock-dir (the folder that contains
# boot.img / recovery.img / dtbo.img from the AP file) and writes:
#
#   prebuilt/kernel              kernel inside recovery.img (== boot.img kernel)
#   prebuilt/dtb.img             dtb section of recovery.img (header v2)
#   prebuilt/recovery_dtbo.img   recovery_dtbo section of recovery.img
#   prebuilt/dtbo.img            copy of the stock dtbo partition image
#   prebuilt/bootimg_version.mk  os_version / os_patch_level of recovery.img
#   recovery/root/lib/modules/   all *.ko + modules.{load.recovery,dep,alias,softdep}
#   recovery/root/vendor/firmware/  touch / sensor firmware from the ramdisk
#   recovery/root/init.recovery.samsung.rc
#
# Usage:
#   scripts/extract_stock.py --stock-dir /path/to/stock --device-dir .
#

import argparse
import os
import shutil
import struct
import subprocess
import sys
import tempfile

BOOT_MAGIC = b"ANDROID!"
PAGE = 4096


def die(msg):
    print(f"error: {msg}", file=sys.stderr)
    sys.exit(1)


def align(value, page=PAGE):
    return (value + page - 1) // page * page


def maybe_unlz4(path):
    """Return a readable path, decompressing a .lz4 file to a temp file."""
    if not path.endswith(".lz4"):
        return path, None
    raw = tempfile.NamedTemporaryFile(prefix="stock-", suffix=".img", delete=False)
    raw.close()
    subprocess.check_call(["lz4", "-d", "-f", "-q", path, raw.name])
    return raw.name, raw.name


def read_image(path):
    path, tmp = maybe_unlz4(path)
    with open(path, "rb") as f:
        data = f.read()
    if tmp:
        os.unlink(tmp)
    return data


def decompress_ramdisk(blob):
    """Decompress the recovery ramdisk (lz4 legacy/gzip) and return cpio bytes."""
    if blob[:4] == b"\x02\x21\x4c\x18":  # lz4 legacy frame
        src = tempfile.NamedTemporaryFile(prefix="ramdisk-", delete=False)
        src.write(blob)
        src.close()
        dst = src.name + ".cpio"
        try:
            subprocess.check_call(["lz4", "-d", "-f", "-q", src.name, dst])
            with open(dst, "rb") as f:
                return f.read()
        finally:
            os.unlink(src.name)
            if os.path.exists(dst):
                os.unlink(dst)
    if blob[:2] == b"\x1f\x8b":
        import gzip
        return gzip.decompress(blob)
    if blob[:1] == b"\x28":  # zstd? not used by this firmware
        die("zstd ramdisk is not supported; install zstd and extend this script")
    die(f"unknown ramdisk compression, first bytes: {blob[:8].hex()}")


def cpio_entries(data):
    """Yield (name, mode, content) for a newc cpio archive."""
    off = 0
    while off + 110 <= len(data):
        if data[off:off + 6] not in (b"070701", b"070702"):
            die(f"cpio: bad magic at {off}")
        fields = [int(data[off + 6 + i * 8:off + 14 + i * 8], 16) for i in range(13)]
        mode, filesize, namesize = fields[1], fields[6], fields[11]
        name_off = off + 110
        name = data[name_off:name_off + namesize - 1].decode(errors="replace")
        file_off = align(name_off + namesize, 4)
        if name == "TRAILER!!!":
            return
        yield name, mode, data[file_off:file_off + filesize]
        off = align(file_off + filesize, 4)


def write_entry(root, name, mode, content):
    name = name.lstrip("./")
    if not name:
        return
    dst = os.path.join(root, name)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    kind = mode & 0o170000
    if kind == 0o120000:  # symlink
        if os.path.lexists(dst):
            os.unlink(dst)
        os.symlink(content.decode(errors="replace"), dst)
    elif kind == 0o040000:  # directory
        os.makedirs(dst, exist_ok=True)
    else:
        with open(dst, "wb") as f:
            f.write(content)
        # Keep the result stable across extractions: git only stores the
        # executable bit, so a stock 0750 init rc would otherwise show up as a
        # mode change every time this script runs.
        os.chmod(dst, 0o644)


def parse_recovery(data):
    if data[:8] != BOOT_MAGIC:
        die("recovery.img is not an Android boot image")
    magic, ksize, kaddr, rsize, raddr, ssize, saddr, tags, pagesize, hver, osver = \
        struct.unpack_from("<8s10I", data, 0)
    if hver != 2:
        die(f"expected boot header v2, got v{hver}")
    if pagesize != PAGE:
        die(f"unexpected page size {pagesize}")

    koff = align(pagesize)
    roff = koff + align(ksize)
    rec_size, rec_off, header_size, dtb_size, dtb_addr = \
        struct.unpack_from("<IQIIQ", data, 1632)

    dtb_off = rec_off + align(rec_size)
    marker = data.find(b"SEANDROIDENFORCE", dtb_off)
    if marker != -1 and marker < dtb_off + align(dtb_size):
        die("unexpected section order in recovery.img")

    kernel = data[koff:koff + ksize]
    ramdisk = data[roff:roff + rsize]
    recovery_dtbo = data[rec_off:rec_off + rec_size]
    dtb = data[dtb_off:dtb_off + dtb_size]

    if len(kernel) != ksize or len(ramdisk) != rsize:
        die("truncated recovery.img")
    if len(recovery_dtbo) != rec_size or len(dtb) != dtb_size:
        die("truncated recovery_dtbo / dtb section")

    return {
        "kernel": kernel,
        "ramdisk": ramdisk,
        "recovery_dtbo": recovery_dtbo,
        "dtb": dtb,
        "os_version": osver,
        "marker": marker,
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--stock-dir", required=True,
                    help="folder with the stock recovery.img (and dtbo.img)")
    ap.add_argument("--device-dir", default=".",
                    help="root of this device tree (default: current directory)")
    args = ap.parse_args()

    stock = args.stock_dir
    dev = os.path.abspath(args.device_dir)

    recovery_path = os.path.join(stock, "recovery.img")
    if not os.path.exists(recovery_path) and os.path.exists(recovery_path + ".lz4"):
        recovery_path += ".lz4"
    if not os.path.exists(recovery_path):
        die(f"{recovery_path} not found")

    parsed = parse_recovery(read_image(recovery_path))

    prebuilt = os.path.join(dev, "prebuilt")
    os.makedirs(prebuilt, exist_ok=True)
    for name, key in (("kernel", "kernel"),
                      ("dtb.img", "dtb"),
                      ("recovery_dtbo.img", "recovery_dtbo")):
        with open(os.path.join(prebuilt, name), "wb") as f:
            f.write(parsed[key])
        print(f"wrote prebuilt/{name} ({len(parsed[key])} bytes)")

    dtbo_src = os.path.join(stock, "dtbo.img")
    if os.path.exists(dtbo_src):
        shutil.copyfile(dtbo_src, os.path.join(prebuilt, "dtbo.img"))
        print("wrote prebuilt/dtbo.img")

    osver = parsed["os_version"]
    major = (osver >> 25) & 0x7F
    minor = (osver >> 18) & 0x7F
    patch_y = 2000 + ((osver >> 4) & 0x7F)
    patch_m = osver & 0xF
    with open(os.path.join(prebuilt, "bootimg_version.mk"), "w") as f:
        f.write("# Generated by scripts/extract_stock.py from the stock recovery.img.\n")
        f.write("BOARD_MKBOOTIMG_ARGS += "
                f"--os_version {major}.{minor}.0 --os_patch_level {patch_y}-{patch_m:02d}\n")
    print(f"wrote prebuilt/bootimg_version.mk ({major}.{minor}.0, {patch_y}-{patch_m:02d})")

    root = os.path.join(dev, "recovery", "root")
    cpio = decompress_ramdisk(parsed["ramdisk"])
    n_modules = 0
    n_firmware = 0
    for name, mode, content in cpio_entries(cpio):
        clean = name.lstrip("./")
        if clean.startswith("lib/modules/"):
            write_entry(root, clean, mode, content)
            n_modules += 1
        elif clean.startswith("vendor/firmware/"):
            write_entry(root, clean, mode, content)
            n_firmware += 1
        elif clean == "init.recovery.samsung.rc":
            write_entry(root, clean, mode, content)
    print(f"extracted {n_modules} module files and {n_firmware} firmware files")

    if parsed["marker"] != -1:
        print(f"stock SEANDROIDENFORCE marker at 0x{parsed['marker']:x} "
              "(mkboot/bootimg.mk reproduces it)")
    print("\ndone.")


if __name__ == "__main__":
    main()
