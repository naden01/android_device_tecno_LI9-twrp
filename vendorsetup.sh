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

# Keep the Health HAL manifest as a device fragment. OrangeFox installs it as a
# framework fragment by default, which breaks VINTF parsing in recovery.
device_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
workspace_root="$(cd -- "${device_dir}/../../.." && pwd -P)"
health_patch="${device_dir}/patches/04-patch-health-hal.patch"

if command -v patch >/dev/null 2>&1 && [ -f "${health_patch}" ]; then
    if (cd "${workspace_root}" && patch -p1 -N --dry-run --silent < "${health_patch}" >/dev/null 2>&1); then
        (cd "${workspace_root}" && patch -p1 -N --silent < "${health_patch}") &&
            echo "[LI9] Applied patch: 04-patch-health-hal.patch"
    else
        echo "[LI9] Patch already applied or not applicable: 04-patch-health-hal.patch"
    fi
fi

unset device_dir workspace_root health_patch
