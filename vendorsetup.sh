#!/bin/bash
#
# OrangeFox build configuration for TECNO LI9
#

export ALLOW_MISSING_DEPENDENCIES=true

# Device identity
export FOX_BUILD_DEVICE=LI9
export OF_MAINTAINER=Nazephyrus

# A/B Virtual A/B vendor_boot recovery
export FOX_AB_DEVICE=1
export FOX_VIRTUAL_AB_DEVICE=1
export FOX_VENDOR_BOOT_RECOVERY=1
export FOX_VANILLA_BUILD=1
export FOX_INSTALLER_VENDOR_BOOT_RAMDISK_INSTALL=0

# Keep the stock vendor_boot resources so Reboot System leaves recovery
DEVICE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
export FOX_REFERENCE_VENDOR_BOOT_IMAGE="$DEVICE_DIR/data/stock-vendor_boot.img"

# Decryption and tools
export OF_DEFAULT_KEYMASTER_VERSION=4.1
export OF_FBE_METADATA_MOUNT_IGNORE=1
export FOX_USE_DMSETUP=1
export FOX_USE_ZSTD_BINARY=1
