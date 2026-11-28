#
# Copyright (C) 2025 The Android Open Source Project
# Copyright (C) 2025 SebaUbuntu's TWRP device tree generator
#
# SPDX-License-Identifier: Apache-2.0
#

PRODUCT_MAKEFILES := \
    $(LOCAL_DIR)/fox_LI9.mk \
    $(LOCAL_DIR)/twrp_LI9.mk

COMMON_LUNCH_CHOICES := \
    fox_LI9-eng \
    fox_LI9-userdebug \
    fox_LI9-user \
    twrp_LI9-eng \
    twrp_LI9-userdebug \
    twrp_LI9-user
