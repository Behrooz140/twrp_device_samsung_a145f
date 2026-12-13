#
# Copyright (C) 2026 The Android Open Source Project
#
# SPDX-License-Identifier: Apache-2.0
#
# TWRP device tree for the Samsung Galaxy A14 4G (SM-A145F, Exynos 850 / s5e3830).
#
# Generated from the stock Android 15 images of A145FXXSGDZK1
# (boot.img / recovery.img / dtbo.img / vbmeta.img / vendor.img).
#
# The prebuilts in prebuilt/ and the modules/firmware in recovery/root/ can be
# regenerated from the stock dumps with scripts/extract_stock.py.
#

DEVICE_PATH := device/samsung/a14

# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
ALLOW_MISSING_DEPENDENCIES := true

# ---------------------------------------------------------------------------
# Architecture (Exynos 850: 8x Cortex-A55)
# ---------------------------------------------------------------------------
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := generic
TARGET_CPU_VARIANT_RUNTIME := cortex-a55

TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv8-2a
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := generic
TARGET_2ND_CPU_VARIANT_RUNTIME := cortex-a55

# ---------------------------------------------------------------------------
# Platform / bootloader
# ---------------------------------------------------------------------------
TARGET_BOARD_PLATFORM := erd3830
TARGET_BOOTLOADER_BOARD_NAME := exynos3830
TARGET_NO_BOOTLOADER := true
TARGET_NO_RADIOIMAGE := true
TARGET_USES_UEFI := false

# The stock firmware calls this device "a14" (ro.product.device / a14nsxx)
TARGET_OTA_ASSERT_DEVICE := a14,a14nsxx,a145f

# ---------------------------------------------------------------------------
# Kernel / boot image
#
# Stock recovery.img is a self-contained boot header v2 image:
#   kernel            39,143,936 bytes (also identical to boot.img's kernel)
#   kernel_addr       0x10008000  (base 0x10000000 + offset 0x00008000)
#   ramdisk_addr      0x10000000  (base + 0)
#   tags_addr         0x10000000  (base + 0)
#   page size         4096
#   os_version/patch  15.0.0 / 2026-11
#   recovery_dtbo     910,508 bytes
#   dtb               142,500 bytes
#
# The bootloader does NOT load vendor_boot when booting recovery, so the kernel
# modules and touch firmware are carried inside the recovery ramdisk, exactly
# like stock recovery does.
# ---------------------------------------------------------------------------
TARGET_PREBUILT_KERNEL := $(DEVICE_PATH)/prebuilt/kernel
TARGET_FORCE_PREBUILT_KERNEL := true
BOARD_KERNEL_IMAGE_NAME := Image
TARGET_KERNEL_ARCH := arm64
TARGET_KERNEL_HEADER_ARCH := arm64

BOARD_BOOT_HEADER_VERSION := 2
BOARD_KERNEL_BASE := 0x10000000
BOARD_KERNEL_PAGESIZE := 4096
BOARD_KERNEL_OFFSET := 0x00008000
BOARD_RAMDISK_OFFSET := 0x00000000
BOARD_KERNEL_TAGS_OFFSET := 0x00000000
BOARD_DTB_OFFSET := 0x00000000

# androidboot.selinux=permissive is honoured by the eng/userdebug recovery init
# (ALLOW_PERMISSIVE_SELINUX). androidboot.hardware selects init.recovery.s5e3830.rc.
BOARD_KERNEL_CMDLINE := bootconfig buildtime_bootconfig=enable loop.max_part=7 androidboot.hardware=s5e3830 androidboot.selinux=permissive

BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_MKBOOTIMG_ARGS += --kernel_offset $(BOARD_KERNEL_OFFSET)
BOARD_MKBOOTIMG_ARGS += --ramdisk_offset $(BOARD_RAMDISK_OFFSET)
BOARD_MKBOOTIMG_ARGS += --tags_offset $(BOARD_KERNEL_TAGS_OFFSET)
BOARD_MKBOOTIMG_ARGS += --dtb_offset $(BOARD_DTB_OFFSET)
BOARD_MKBOOTIMG_ARGS += --dtb $(DEVICE_PATH)/prebuilt/dtb.img

# Stock dtbo table, both as the recovery_dtbo embedded in recovery.img and as
# the standalone dtbo partition dump.
BOARD_INCLUDE_RECOVERY_DTBO := true
BOARD_PREBUILT_RECOVERY_DTBOIMAGE := $(DEVICE_PATH)/prebuilt/recovery_dtbo.img
BOARD_PREBUILT_DTBOIMAGE := $(DEVICE_PATH)/prebuilt/dtbo.img

# Exact os_version / os_patch_level of the stock images (KeyMint binds keys to
# the reported security patch level, so this must match the firmware).
include $(DEVICE_PATH)/prebuilt/bootimg_version.mk

# The stock ramdisk uses an LZ4 legacy frame; the stock kernel supports it.
BOARD_RAMDISK_USE_LZ4 := true

# Append the Samsung "SEANDROIDENFORCE" marker before the AVB hash footer,
# exactly like the stock recovery.img (see mkboot/bootimg.mk).
BOARD_CUSTOM_BOOTIMG_MK := $(DEVICE_PATH)/mkboot/bootimg.mk

# ---------------------------------------------------------------------------
# Partitions (SM-A145F)
# ---------------------------------------------------------------------------
BOARD_FLASH_BLOCK_SIZE := 262144 # (BOARD_KERNEL_PAGESIZE * 64)
BOARD_BOOTIMAGE_PARTITION_SIZE := 67108864       # 64 MiB
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 109051904   # 104 MiB
BOARD_DTBOIMG_PARTITION_SIZE := 8388608          # 8 MiB
BOARD_HAS_LARGE_FILESYSTEM := true
BOARD_USES_METADATA_PARTITION := true
BOARD_SUPPRESS_SECURE_ERASE := true
AB_OTA_UPDATER := false

# Only declared to satisfy the build system; the real filesystem types (erofs)
# come from recovery.fstab.
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_ODMIMAGE_FILE_SYSTEM_TYPE := ext4
BOARD_USERDATAIMAGE_FILE_SYSTEM_TYPE := f2fs
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true
TARGET_USES_MKE2FS := true

TARGET_COPY_OUT_SYSTEM_EXT := system_ext
TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_PRODUCT := product
TARGET_COPY_OUT_ODM := odm

# ---------------------------------------------------------------------------
# Dynamic partitions (stock super of this firmware)
#
# Android 12's build/make has no notion of system_dlkm (it appeared in 13), so
# it cannot be listed here; the runtime still finds it in the stock super
# metadata and recovery.fstab mounts it like the other logical partitions.
# ---------------------------------------------------------------------------
BOARD_SUPER_PARTITION_SIZE := 7717519360
BOARD_SUPER_PARTITION_GROUPS := group_basic
BOARD_GROUP_BASIC_SIZE := 7713325056
BOARD_GROUP_BASIC_PARTITION_LIST := system vendor product odm vendor_dlkm

# ---------------------------------------------------------------------------
# AVB
#
# This tree does NOT ship a vbmeta.img: the recovery image is signed with the
# AOSP test key only. On a firmware with verified boot enabled, flash your own
# vbmeta with flags=3 (verity + verification disabled) alongside recovery.img;
# that disables verification of this recovery hash footer as well.
# ---------------------------------------------------------------------------
BOARD_AVB_ENABLE := true
BOARD_AVB_MAKE_VBMETA_IMAGE_ARGS += --flags 3
BOARD_AVB_RECOVERY_KEY_PATH := external/avb/test/data/testkey_rsa4096.pem
BOARD_AVB_RECOVERY_ALGORITHM := SHA256_RSA4096
BOARD_AVB_RECOVERY_ROLLBACK_INDEX := 1
BOARD_AVB_RECOVERY_ROLLBACK_INDEX_LOCATION := 1

# ---------------------------------------------------------------------------
# Recovery / fstab
# ---------------------------------------------------------------------------
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery.fstab
TARGET_RECOVERY_DEVICE_DIRS += $(DEVICE_PATH)
BOARD_HAS_NO_SELECT_BUTTON := true
RECOVERY_SDCARD_ON_DATA := true

# ---------------------------------------------------------------------------
# Display (1080x2408, DECON fbdev)
# ---------------------------------------------------------------------------
TARGET_SCREEN_WIDTH := 1080
TARGET_SCREEN_HEIGHT := 2408
TARGET_SCREEN_DENSITY := 450

# ---------------------------------------------------------------------------
# TWRP
# ---------------------------------------------------------------------------
TW_THEME := portrait_hdpi
TW_DEVICE_VERSION := A145F-1.0
TW_EXTRA_LANGUAGES := true
TW_DEFAULT_LANGUAGE := en
TW_BRIGHTNESS_PATH := "/sys/class/backlight/panel/brightness"
TW_MAX_BRIGHTNESS := 255
TW_DEFAULT_BRIGHTNESS := 128
# The centered clock sits under the waterdrop notch; the corners clip the outer items
TW_CUSTOM_CPU_POS := 70
TW_CUSTOM_CLOCK_POS := 320
TW_CUSTOM_BATTERY_POS := 770
TW_HAS_DOWNLOAD_MODE := true
TW_NO_REBOOT_BOOTLOADER := true
TW_USE_TOOLBOX := true
TW_EXCLUDE_TWRPAPP := true
TW_EXCLUDE_APEX := true
TW_INCLUDE_NTFS_3G := true
TW_NO_EXFAT_FUSE := true
TW_INCLUDE_FB2PNG := true
TW_INCLUDE_RESETPROP := true
TW_INCLUDE_LIBRESETPROP := true
TW_INCLUDE_REPACKTOOLS := true
TW_INCLUDE_LPTOOLS := true
# configfs + FunctionFS MTP, see recovery/root/init.recovery.usb.rc
TW_EXCLUDE_DEFAULT_USB_INIT := true
# ignore the fingerprint sensor input node
TW_INPUT_BLACKLIST := "hbtp_vm"

# Crypto: the 12.1 fscrypt code wants keymaster 4 HIDL, this device only has
# KeyMint AIDL. The firmware's own TEE stack does the work instead, see
# recovery/root/system/bin/decrypt*.sh.
TW_INCLUDE_CRYPTO := true
TW_INCLUDE_CRYPTO_FBE := true
TW_INCLUDE_FBE_METADATA_DECRYPT := false
TW_RECOVERY_ADDITIONAL_RELINK_BINARY_FILES += $(TARGET_OUT_EXECUTABLES)/langsdorff_decrypt
TW_RECOVERY_ADDITIONAL_RELINK_BINARY_FILES += $(TARGET_OUT_EXECUTABLES)/gk_verify
TW_RECOVERY_ADDITIONAL_RELINK_BINARY_FILES += $(TARGET_OUT_EXECUTABLES)/crash_dump64

# Debug
TARGET_USES_LOGD := true
TWRP_INCLUDE_LOGCAT := true
