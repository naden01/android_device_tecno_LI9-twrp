#
# OrangeFox product configuration for TECNO LI9
#

# Base products
$(call inherit-product, $(SRC_TARGET_DIR)/product/base.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit_only.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/emulated_storage.mk)

# Device and recovery configuration
$(call inherit-product, device/tecno/LI9/device.mk)
$(call inherit-product, vendor/twrp/config/common.mk)
$(call inherit-product, device/tecno/LI9/twrp.mk)
$(call inherit-product, device/tecno/LI9/fox.mk)

PRODUCT_NAME := fox_LI9
PRODUCT_DEVICE := LI9
PRODUCT_BRAND := TECNO
PRODUCT_MODEL := TECNO LI9
PRODUCT_MANUFACTURER := tecno

PRODUCT_GMS_CLIENTID_BASE := android-tecno

# Recovery lives in vendor_boot
PRODUCT_PROPERTY_OVERRIDES += \
    ro.twrp.vendor_boot=true \
    persist.sys.fuse.passthrough.enable=true
