#
# Copyright (C) 2026 The Android Open Source Project
#
# SPDX-License-Identifier: Apache-2.0
#

LOCAL_PATH := device/samsung/a14

# Dynamic partitions (super)
PRODUCT_USE_DYNAMIC_PARTITIONS := true

# Exynos watchdog (s3c2410_wdt) is armed once its module loads;
# recovery must keep feeding it or the device reboots.
PRODUCT_PACKAGES += \
    watchdogd.recovery

# /data decryption through the firmware's KeyMint/TEEGRIS stack.
# crash_dump installs as crash_dump64; without it an abort in the recovery
# binary leaves nothing but "Fatal signal 6" in the log.
PRODUCT_PACKAGES += \
    langsdorff_decrypt \
    crash_dump \
    gk_verify

# Properties matching the stock ROM, useful for updater-script asserts and
# for the KeyMint HAL that checks the reported OS version.
PRODUCT_PROPERTY_OVERRIDES += \
    ro.product.board=exynos3830 \
    ro.board.platform=erd3830 \
    ro.soc.manufacturer=Samsung \
    ro.soc.model=Exynos 850 \
    ro.hardware.keystore=mdfpp \
    ro.hardware.keystore_desede=true
