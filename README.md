# M53 Camera Unlocker

A module for the **Samsung Galaxy M53 5G (`SM-M536B`)** that unlocks **Camera2 API `FULL` and `RAW16` support** while keeping SELinux `Enforcing`, UniHAL, and the stock Samsung Camera fully functional.

> **Warning:** This module was **entirely developed through vibe coding** and **tested exclusively on KernelSU** (SM-M536B ZTO, firmware `M536BXXSFGZE2`, Android 16 / One UI 8). **Use at your own risk.**

## Features

- Unlocks **Camera2 API `LEVEL_3`** on camera IDs `0`, `1`, and `2`.
- Enables **RAW16 / DNG** capture for GCam builds using Samsung package names (`com.samsung.*`), without requiring Zygisk.
- **Camera IDs:**
  - `0` — Main rear camera
  - `1` and `2` — Front camera
  - `50` — Ultrawide
  - `54` — Macro
  - `52` — Depth sensor
  - `23` — Logical / Portrait camera

## Installation

### Requirements

- You can use [DFRoot](https://github.com/diabl0w/DFRoot) to install and use this module.

1. Download `M53-Camera-Unlocker-2.0.0.zip`.
2. Install it through **KernelSU Manager** and reboot your device.
3. To use the auxiliary lenses (`50` and `54`), use a GCam build with a native Samsung package name (`scan3d`, `ruler`, `hcstrike`, `com.samsung.agc.*`).

## Uninstallation / Recovery

Remove the module through **KernelSU Manager** and reboot your device. If you encounter any issues, use KernelSU Safe Mode or create the `/data/adb/modules/m53-camera-unlocker/disable` file and reboot.
