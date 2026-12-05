# device_tecno_TECNO-LI9
 TWRP device tree for TECNO POVA 6 PRO LI9 
FULLY FUNCTIONAL

## Android flashlight fix

Android loads both the `leds_mt6360` and `ocp81375_mos` flash drivers, and the
MT6360 LED driver also registers a flashlight device that wins the torch. The
board DTB in `prebuilt/dtb.img` now marks the `mediatek,mt6360-led` node as
`disabled`, so only OCP81375 registers. The same DTB is embedded in
`data/stock-vendor_boot.img`, so rebuilding/flashing the OrangeFox vendor_boot
carries the fix into Android. No KernelSU module is needed.

Regenerate both files after replacing the DTB from stock:

```
python tools/disable_mt6360_led.py --apply
```

The script is idempotent and prints the new DTB size; keep `BOARD_DTB_SIZE` in
`BoardConfig.mk` in sync if the stock DTB changes.

The KernelSU module below is kept only as a fallback for devices still running
a stock vendor_boot:

- [Download the KernelSU module](android/LI9-flashlight-fix/LI9-flashlight-fix.zip)
- [Module source and install/rollback notes](android/LI9-flashlight-fix/README.md)

Install the ZIP with KernelSU Manager, not OrangeFox. Disable or uninstall the
module and reboot to revert. This is a device-specific workaround and should be
verified on the target phone.
