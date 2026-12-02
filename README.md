# device_tecno_TECNO-LI9
 TWRP device tree for TECNO POVA 6 PRO LI9 
FULLY FUNCTIONAL

## Android flashlight fix

Android loads both the `leds_mt6360` and `ocp81375_mos` flash drivers, while
the working recovery setup removes `leds_mt6360` and uses `ocp81375_mos`.
The optional KernelSU module below applies that same driver selection during
Android's `post-fs-data` stage, before Android apps start:

- [Download the KernelSU module](android/LI9-flashlight-fix/LI9-flashlight-fix.zip)
- [Module source and install/rollback notes](android/LI9-flashlight-fix/README.md)

Install the ZIP with KernelSU Manager, not OrangeFox. Disable or uninstall the
module and reboot to revert. This is a device-specific workaround and should be
verified on the target phone.
