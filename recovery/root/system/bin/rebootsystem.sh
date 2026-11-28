#!/system/bin/sh
# LI9: clear stale Android/TWRP boot commands before rebooting to Android.
# MTK can keep the bootloader control block in either misc or para.

for misc in /dev/block/by-name/misc /dev/block/by-name/para; do
    [ -e "$misc" ] || continue
    dd if=/dev/zero of="$misc" bs=2048 count=1 conv=notrunc 2>/dev/null
    sync
    echo "LI9: cleared bootloader message on $misc" >> /tmp/recovery.log
done

exit 0
