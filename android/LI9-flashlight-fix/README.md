# TECNO LI9 Android flashlight fix

The supplied Android kernel log shows `leds_mt6360` and `ocp81375_mos` loaded
together. OrangeFox's working flashlight setup removes `leds_mt6360` before
using the OCP81375 flashlight driver. This KernelSU module applies the same
driver selection during Android's `post-fs-data` init trigger.

## Install

1. Install `LI9-flashlight-fix.zip` from KernelSU Manager.
2. Reboot Android and test the Quick Settings flashlight.
3. Confirm the driver state with `cat /proc/modules`: `ocp81375_mos` should be
   loaded and `leds_mt6360` should not.

This is a KernelSU module ZIP, **not** a recovery-flashable ZIP. It requires
KernelSU's normal boot-time init injection; KernelSU late-load mode does not
support this module's init trigger.

## Roll back

Disable or uninstall the module in KernelSU Manager, then reboot. It does not
modify the recovery image or Android system/vendor partitions.

The logs do not show a flashlight-specific SELinux denial or a logged torch
request, so this change targets the driver conflict indicated by the loaded
module set and the working recovery setup. Verify the result on-device.
