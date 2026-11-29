#!/system/bin/sh
/system/bin/rmmod leds_mt6360 2>/dev/null
/system/bin/insmod /lib/modules/ocp81375-mos.ko 2>/dev/null
prev=""
while true; do
    val=$(cat /of_flashlight/brightness 2>/dev/null)
    if [ "$val" != "$prev" ]; then
        prev="$val"
        case "$val" in
            ""|0)
                echo "0 0 0 0" > /sys/devices/virtual/flashlight_core/flashlight/flashlight_torch
                ;;
            *)
                echo "0 0 0 1" > /sys/devices/virtual/flashlight_core/flashlight/flashlight_torch
                ;;
        esac
    fi
    sleep 0.2
done
