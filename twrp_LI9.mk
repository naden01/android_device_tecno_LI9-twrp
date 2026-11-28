#
# Alias product so the common OrangeFox build command still works:
# lunch twrp_LI9-ap2a-eng
#

$(call inherit-product, device/tecno/LI9/fox_LI9.mk)

PRODUCT_NAME := twrp_LI9
PRODUCT_DEVICE := LI9
PRODUCT_BRAND := TECNO
PRODUCT_MODEL := TECNO LI9
PRODUCT_MANUFACTURER := tecno

PRODUCT_GMS_CLIENTID_BASE := android-tecno
