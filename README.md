# M53 Camera Unlocker v2.1.1

A KernelSU module for the **Samsung Galaxy M53 5G (`SM-M536B`)** that unlocks **Camera2 API `LEVEL_3` (`FULL + RAW + YUV_REPROCESSING`)**, **native 108 MP / 32 MP Remosaic**, **`RAW10` fast ZSL**, **Long Exposure**, **Extended ISO**, **10× Digital Zoom**, and **Front 4K video** while keeping SELinux `Enforcing`, UniHAL, and the stock Samsung Camera (including Portrait `ID 23`) fully functional.

> **Warning:** This module was **tested exclusively on KernelSU** (`SM-M536B`, CSC `ZTO`, firmware `M536BXXSFGZE2`, Android 16 / One UI 8). **Use at your own risk.**

## Features

- **Camera2 API `LEVEL_3` (`FULL + RAW + YUV_REPROCESSING`)** on all 6 physical lenses (`0`, `1`, `2`, `50`, `52`, `54`) + logical Portrait (`23`) RAW map preserved.
- **Native 108 MP (`12000×9000`, `id=0`) & 32 MP (`6528×4896`, `id=1`) Remosaic:** exposed directly in standard `getOutputSizes(JPEG)` and auto-triggered by resolution (`> 4000 px`) with zero debug properties while normal `12 MP` / `8 MP` captures stay fast binned.
- **Long Exposure:** `10 s` on rear `id=0` (`S5KHM6`) and `500 ms` on front (`id=1`, `id=2`) and ultrawide (`id=50`).
- **Extended ISO:** Ultrawide `id=50` raised to `[50, 6400]`.
- **Fast `RAW10` (`0x25`) ZSL + 16:9 Sensor-Mode Fix:** enabled on `id=0` (`4000×3000`), `id=1` (`3264×2448`), and `id=50` (`3264×2448`), paired with a surgical patch in `libmtkcam_pipelinepolicy.so` so 16:9 GCam sessions using `RAW10` select the full 4:3 sensor mode (`4000×3000` / `3264×2448`) with zero black side bar.
- **Digital Zoom `10×`:** `zoomRatioRange = [1.0, 10.0]` and `maxDigitalZoom = 10.0` on all lenses.
- **Front `4K @ 30fps` video (`3840×2160`):** exposed on `id=1` (`IMX616`).

## Installation

1. Download `M53-Camera-Unlocker-2.1.1.zip`.
2. Flash it directly in **KernelSU Manager** (supports in-place upgrade over `1.0.0`, `2.0.0`, or `2.1.0`) and reboot your device.
3. To use the auxiliary lenses (`50` and `54`) in GCam, use a build with a Samsung package name (`scan3d`, `ruler`, `hcstrike`, `com.samsung.agc.*`).

## Uninstallation / Recovery

Remove the module through **KernelSU Manager** and reboot your device. If you encounter any issues, use KernelSU Safe Mode or create `/data/adb/modules/m53-camera-unlocker/disable` and reboot.
