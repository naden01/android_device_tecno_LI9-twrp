#!/system/bin/sh
# Universal dynamic ROM prop loader for OrangeFox decryption.
# Works on any Android version (14/15/16/17+, HiOS, LineageOS, AOSP, GSI)
# without mounting over recovery's own /system or /vendor.

TB=/system/bin/toybox
LOG=/tmp/prepdecrypt.log
PROPS=/tmp/prepdecrypt.props
SYS_MNT=/tmp/prep_sys
VEN_MNT=/tmp/prep_ven

: > "$LOG"
: > "$PROPS"

suffix="$(/system/bin/getprop ro.boot.slot_suffix 2>/dev/null)"
case "$suffix" in
    _*) ;;
    a|b) suffix="_${suffix}" ;;
    *) suffix="" ;;
esac
echo "slot_suffix=$suffix" >> "$LOG"

system_dev=""
vendor_dev=""
i=0
while [ -z "$system_dev" ] && [ "$i" -lt 30 ]; do
    if [ -n "$suffix" ] && [ -e "/dev/block/mapper/system${suffix}" ]; then
        system_dev="/dev/block/mapper/system${suffix}"
    elif [ -e /dev/block/mapper/system_a ]; then
        system_dev=/dev/block/mapper/system_a
    elif [ -e /dev/block/mapper/system_b ]; then
        system_dev=/dev/block/mapper/system_b
    else
        "$TB" sleep 0.5
    fi
    i=$((i + 1))
done

if [ -n "$suffix" ] && [ -e "/dev/block/mapper/vendor${suffix}" ]; then
    vendor_dev="/dev/block/mapper/vendor${suffix}"
elif [ -e /dev/block/mapper/vendor_a ]; then
    vendor_dev=/dev/block/mapper/vendor_a
elif [ -e /dev/block/mapper/vendor_b ]; then
    vendor_dev=/dev/block/mapper/vendor_b
fi

echo "system_dev=$system_dev vendor_dev=$vendor_dev wait_iters=$i" >> "$LOG"

read_prop() {
    _name="$1"
    _file="$2"
    [ -r "$_file" ] || return 1
    while IFS= read -r _line; do
        case "$_line" in
            "$_name="*) printf "%s\n" "${_line#*=}"; return 0 ;;
        esac
    done < "$_file"
    return 1
}

if [ -n "$system_dev" ]; then
    "$TB" mkdir -p "$SYS_MNT" "$VEN_MNT" 2>/dev/null
    "$TB" mount -r -t erofs "$system_dev" "$SYS_MNT" 2>/dev/null || \
    "$TB" mount -r -t ext4 "$system_dev" "$SYS_MNT" 2>/dev/null || \
    "$TB" mount -r "$system_dev" "$SYS_MNT" 2>/dev/null

    if "$TB" mountpoint -q "$SYS_MNT" 2>/dev/null; then
        sys_prop=""
        for _cand in "$SYS_MNT/system/build.prop" "$SYS_MNT/build.prop" "$SYS_MNT/system/etc/build.prop"; do
            if [ -r "$_cand" ]; then
                sys_prop="$_cand"
                break
            fi
        done
        echo "sys_prop=$sys_prop" >> "$LOG"

        if [ -n "$sys_prop" ]; then
            rel="$(read_prop ro.build.version.release "$sys_prop")"
            codename="$(read_prop ro.build.version.release_or_codename "$sys_prop")"
            [ -z "$codename" ] && codename="$rel"
            sdk="$(read_prop ro.build.version.sdk "$sys_prop")"
            sec="$(read_prop ro.build.version.security_patch "$sys_prop")"
            [ -n "$rel" ] && echo "ro.build.version.release=$rel" >> "$PROPS"
            [ -n "$codename" ] && echo "ro.build.version.release_or_codename=$codename" >> "$PROPS"
            [ -n "$sdk" ] && echo "ro.build.version.sdk=$sdk" >> "$PROPS"
            [ -n "$sec" ] && echo "ro.build.version.security_patch=$sec" >> "$PROPS"
        fi
        "$TB" umount "$SYS_MNT" 2>/dev/null
    fi

    if [ -n "$vendor_dev" ]; then
        "$TB" mount -r -t erofs "$vendor_dev" "$VEN_MNT" 2>/dev/null || \
        "$TB" mount -r -t ext4 "$vendor_dev" "$VEN_MNT" 2>/dev/null || \
        "$TB" mount -r "$vendor_dev" "$VEN_MNT" 2>/dev/null
        if "$TB" mountpoint -q "$VEN_MNT" 2>/dev/null; then
            ven_prop=""
            for _cand in "$VEN_MNT/build.prop" "$VEN_MNT/etc/build.prop"; do
                if [ -r "$_cand" ]; then
                    ven_prop="$_cand"
                    break
                fi
            done
            echo "ven_prop=$ven_prop" >> "$LOG"
            if [ -n "$ven_prop" ]; then
                vsec="$(read_prop ro.vendor.build.security_patch "$ven_prop")"
                [ -n "$vsec" ] && echo "ro.vendor.build.security_patch=$vsec" >> "$PROPS"
            fi
            "$TB" umount "$VEN_MNT" 2>/dev/null
        fi
    fi

    "$TB" rmdir "$VEN_MNT" "$SYS_MNT" 2>/dev/null
fi

if [ -s "$PROPS" ]; then
    cat "$PROPS" >> "$LOG"
    /system/bin/resetprop --file "$PROPS" 2>>"$LOG"
    echo "resetprop_rc=$?" >> "$LOG"
else
    echo "no_props_detected" >> "$LOG"
fi
"$TB" rm -f "$PROPS" 2>/dev/null
/system/bin/setprop prepdecrypt.done 1
