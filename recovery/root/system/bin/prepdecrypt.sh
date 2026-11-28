#!/system/bin/sh
# Read Android version/patch props from the installed ROM before KeyMint starts.
# This keeps decryption working when a GSI or newer HiOS build reports values
# that differ from the props baked into the recovery ramdisk.

TB=/dev/prepdecrypt_toybox
/system/bin/cp /system/bin/toybox "$TB" 2>/dev/null
/system/bin/chmod 0755 "$TB" 2>/dev/null
if [ ! -x "$TB" ]; then
    TB=/system/bin/toybox
fi

suffix="$(/system/bin/getprop ro.boot.slot_suffix 2>/dev/null)"
case "$suffix" in
    _*) ;;
    a|b) suffix="_${suffix}" ;;
    *) suffix="" ;;
esac

system_dev=""
if [ -n "$suffix" ] && [ -e "/dev/block/mapper/system${suffix}" ]; then
    system_dev="/dev/block/mapper/system${suffix}"
elif [ -e /dev/block/mapper/system_a ]; then
    system_dev=/dev/block/mapper/system_a
elif [ -e /dev/block/mapper/system_b ]; then
    system_dev=/dev/block/mapper/system_b
fi

if [ -n "$system_dev" ]; then
    i=0
    while [ ! -e "$system_dev" ] && [ "$i" -lt 30 ]; do
        "$TB" sleep 1
        i=$((i + 1))
    done

    if [ -e "$system_dev" ]; then
        "$TB" mkdir -p /system /vendor 2>/dev/null
        "$TB" mount -r -t erofs "$system_dev" /system 2>/dev/null || \
        "$TB" mount -r -t ext4 "$system_dev" /system 2>/dev/null || \
        "$TB" mount -r "$system_dev" /system 2>/dev/null

        if "$TB" mountpoint -q /system 2>/dev/null; then
            vendor_dev=""
            if [ -n "$suffix" ] && [ -e "/dev/block/mapper/vendor${suffix}" ]; then
                vendor_dev="/dev/block/mapper/vendor${suffix}"
            elif [ -e /dev/block/mapper/vendor_a ]; then
                vendor_dev=/dev/block/mapper/vendor_a
            elif [ -e /dev/block/mapper/vendor_b ]; then
                vendor_dev=/dev/block/mapper/vendor_b
            fi
            if [ -n "$vendor_dev" ]; then
                "$TB" mount -r -t erofs "$vendor_dev" /vendor 2>/dev/null || \
                "$TB" mount -r -t ext4 "$vendor_dev" /vendor 2>/dev/null || \
                "$TB" mount -r "$vendor_dev" /vendor 2>/dev/null
            fi

            : > /dev/prepdecrypt.props
            read_prop() {
                _name="$1"
                _file="$2"
                [ -r "$_file" ] || return 0
                while IFS= read -r _line; do
                    case "$_line" in
                        "$_name="*) printf '%s=%s\n' "$_name" "${_line#*=}" >> /dev/prepdecrypt.props ;;
                    esac
                done < "$_file"
            }
            read_prop ro.build.version.release /system/build.prop
            read_prop ro.build.version.security_patch /system/build.prop
            if "$TB" mountpoint -q /vendor 2>/dev/null; then
                read_prop ro.vendor.build.security_patch /vendor/build.prop
            fi

            "$TB" umount /vendor 2>/dev/null
            "$TB" umount /system 2>/dev/null
        fi
    fi
fi

if [ -s /dev/prepdecrypt.props ]; then
    /system/bin/resetprop --file /dev/prepdecrypt.props 2>/dev/null
fi
"$TB" rm -f /dev/prepdecrypt.props /dev/prepdecrypt_toybox 2>/dev/null
/system/bin/setprop prepdecrypt.done 1
