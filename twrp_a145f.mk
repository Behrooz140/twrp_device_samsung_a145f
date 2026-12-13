#
# Copyright (C) 2026 The Android Open Source Project
#
# SPDX-License-Identifier: Apache-2.0
#

# Inherit from common AOSP config
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)

# Inherit some common TWRP stuff
$(call inherit-product, vendor/twrp/config/common.mk)

# Inherit from device
$(call inherit-product, device/samsung/a14/device.mk)

PRODUCT_DEVICE := a14
PRODUCT_NAME := twrp_a145f
PRODUCT_BRAND := samsung
PRODUCT_MODEL := SM-A145F
PRODUCT_MANUFACTURER := samsung

PRODUCT_GMS_CLIENTID_BASE := android-samsung

PRODUCT_BUILD_PROP_OVERRIDES += \
    PRIVATE_BUILD_DESC="a14nsxx-user 15 AP3A.240905.015.A2 A145FXXSGDZK1 release-keys"

BUILD_FINGERPRINT := samsung/a14nsxx/a14:15/AP3A.240905.015.A2/A145FXXSGDZK1:user/release-keys
