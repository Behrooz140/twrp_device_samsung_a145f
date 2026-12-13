#
# Samsung boot image packing for the Galaxy A14 4G (SM-A145F).
#
# The stock recovery.img is a header v2 image whose layout is
#
#   boot header (4096)
#   kernel          (page aligned)
#   ramdisk         (page aligned, lz4 legacy)
#   recovery_dtbo   (page aligned)
#   dtb             (page aligned)
#   "SEANDROIDENFORCE"
#   zero padding
#   AVB hash footer (last 64 KiB of the partition)
#
# AOSP mkbootimg does not write the SEANDROIDENFORCE marker, so this file
# replaces the default recovery image rule.  The marker tells the Samsung
# bootloader that this is a custom image and must sit directly behind the last
# page-aligned section, before the AVB hash footer.
#
# TWRP's build/make includes this file after its own recovery rule has been
# skipped (BOARD_CUSTOM_BOOTIMG_MK), and INTERNAL_RECOVERYIMAGE_ARGS already
# contains --kernel $recovery_kernel in that case.
#

SEANDROIDENFORCE_MARKER := SEANDROIDENFORCE

define build-a145f-recoveryimage
	$(hide) $(MKBOOTIMG) $(INTERNAL_RECOVERYIMAGE_ARGS) \
		$(INTERNAL_MKBOOTIMG_VERSION_ARGS) $(INTERNAL_MKBOOTIMG_GKI_SINGING_ARGS) \
		$(BOARD_RECOVERY_MKBOOTIMG_ARGS) --output $(1)
	$(hide) printf '$(SEANDROIDENFORCE_MARKER)' >> $(1)
	$(hide) $(call assert-max-image-size,$(1),$(call get-hash-image-max-size,$(BOARD_RECOVERYIMAGE_PARTITION_SIZE)))
	$(if $(filter true,$(BOARD_AVB_ENABLE)), \
		$(AVBTOOL) add_hash_footer --image $(1) \
			--partition_size $(BOARD_RECOVERYIMAGE_PARTITION_SIZE) \
			--partition_name recovery \
			$(INTERNAL_AVB_RECOVERY_SIGNING_ARGS) \
			$(BOARD_AVB_RECOVERY_ADD_HASH_FOOTER_ARGS))
endef

$(INSTALLED_RECOVERYIMAGE_TARGET): $(recoveryimage-deps) $(AVBTOOL) $(BOARD_AVB_RECOVERY_KEY_PATH)
	$(call pretty,"Target recovery image (SEANDROIDENFORCE): $@")
	$(call build-a145f-recoveryimage,$@)
	@echo "Made recovery image: $@"

# build/make keeps providing recoveryimage-nodeps; it uses the stock rule
# without the marker, which is only used for manual, dependency-less rebuilds.
