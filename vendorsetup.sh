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

# Source patches needed for this device.
workspace_root="$(cd -- "${DEVICE_DIR}/../../.." && pwd -P)"
patch_files=(
    "${DEVICE_DIR}/patches/0001-Change-haptics-activation-file-path.patch"
    "${DEVICE_DIR}/patches/04-patch-health-hal.patch"
    "${DEVICE_DIR}/patches/05-patch-cts-platform-release.patch"
)

if command -v patch >/dev/null 2>&1; then
    for patch_file in "${patch_files[@]}"; do
        patch_name="$(basename "${patch_file}")"
        if [ ! -f "${patch_file}" ]; then
            echo "[LI9] Missing patch: ${patch_name}"
        elif (cd "${workspace_root}" && patch -p1 -N --dry-run --silent < "${patch_file}" >/dev/null 2>&1); then
            (cd "${workspace_root}" && patch -p1 -N --silent < "${patch_file}") &&
                echo "[LI9] Applied patch: ${patch_name}"
        else
            echo "[LI9] Patch already applied or not applicable: ${patch_name}"
        fi
    done
fi

unset workspace_root patch_files patch_file patch_name
