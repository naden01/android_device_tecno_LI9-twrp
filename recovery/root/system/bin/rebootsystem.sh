#!/system/bin/sh
# LI9: clear the bootloader control block before rebooting to Android.
# This prevents a stale "boot-recovery" message from sending the device
# back into the recovery ramdisk inside vendor_boot.

for misc in /dev/block/by-name/misc /dev/block/by-name/para; do
    if [ -e "$misc" ]; then
        dd if=/dev/zero of="$misc" bs=2048 count=1 conv=notrunc 2>/dev/null
        sync
        echo "LI9: cleared bootloader message on $misc" >> /tmp/recovery.log
        break
    fi
done

exit 0
