# M53 Camera Unlocker v2.1.1

## Bugfixes in v2.1.1 (over v2.1.0)

- **Fixed 16:9 black side bar (~356–371 px) in GCams using `RAW10` (`libmtkcam_pipelinepolicy.so`):**
  - Root cause: `SensorSettingPolicy_4Cell` (`id=0/1/2`) and `SensorSettingPolicy_Default` (`id=50/52/54`) only checked `vAppImage_Output_RAW16` (`+0x58`) and ignored `vAppImage_Output_RAW10` (`+0x80`) and physical RAW maps (`+0xf8`/`+0x120`), causing 16:9 GCam sessions with `RAW10` to select `sensorMode: 2` (`4000×2252`) into a `4000×3000` RAW buffer.
  - Fix: 104-byte ARM64 cave patch (`0x65630` + `0x4c170`) checks all 4 App RAW maps and forces full 4:3 sensor mode (`4000×3000` / `3264×2448`) when App RAW is present, eliminating the black bar across AGC 9.2, HyperCam Strike 8.4, and other GCams with zero impact on Samsung Camera or non-RAW 16:9/4K video.
- **Fixed Samsung Camera Portrait (`ID 23`) `SIGSEGV`:**
  - Removed global `vendor.debug.camera.hal3.eis30=1` from `service.sh` (which caused a NULL pointer dereference in `libmtkcam_hwnode.so` `P2::StreamingProcessor::prepareEISVar+876` on Dual Bokeh `ID 23`).

## All v2.1 Features Included

- **Native 108 MP (`12000×9000`, `id=0`) & 32 MP (`6528×4896`, `id=1`) Hardware Remosaic:**
  - Exposed directly in standard `StreamConfigurationMap.getOutputSizes(ImageFormat.JPEG)` (`minFrameDuration = 50 ms`) so 3rd-party Camera2 apps see `108 MP` and `32 MP` out of the box.
  - Added surgical 20-byte patch in `libmtkcam_3rdparty.mtk.so` (`checkRemosaicSize` fallback for `maxW > 4000` + default ISO threshold raised from `125` to `16000` at `0x7863c`): triggers full native sensor switch (`BAYER10_UNPAK` `216 MB` / `63.9 MB`) automatically on `108 MP` / `32 MP` with zero debug props, while keeping normal `12 MP` / `8 MP` captures fast binned.
- **Extended Long Exposure:**
  - Rear `id=0` (`S5KHM6`): up to **`10 s`** real physical exposure (`maxFrameDuration = 10 s`).
  - Front (`id=1`, `id=2`, `IMX616`) and Ultrawide (`id=50`, `IMX355`): up to **`500 ms`** real physical exposure (`maxFrameDuration = 500 ms`).
- **Extended ISO on Ultrawide (`id=50`):** sensitivity range raised from `[50, 2400]` to **`[50, 6400]`**.
- **Fast `RAW10` (`format=37 / 0x25`) ZSL on all 3 main sensors + 16:9 sensor-mode fix:**
  - Rear `id=0` (`4000×3000`): `20.6 fps` vs `13.8 fps` RAW16 (`-37%` buffer).
  - Front `id=1` (`3264×2448`): `15.0 fps` vs `7.6 fps` RAW16 (`1.98×` faster).
  - Ultrawide `id=50` (`3264×2448`): `9.8 fps` (`-37.5%` buffer).
  - Surgical 104-byte patch in `libmtkcam_pipelinepolicy.so` (`SensorSettingPolicy_4Cell` `0x65630` + `SensorSettingPolicy_Default` `0x4c170`): checks `vAppImage_Output_RAW10` and physical RAW maps so 16:9 GCam sessions with RAW10 select the full 4:3 sensor mode (`4000×3000` / `3264×2448`) instead of 16:9 (`4000×2252` / `3264×1836`), eliminating the ~356–371 px black side bar in 16:9 vertical photos across all GCams with zero impact on Samsung Camera or non-RAW video.
- **Digital Zoom `10×`:** `zoomRatioRange = [1.0, 10.0]` and `maxDigitalZoom = 10.0` across all lenses.
- **Front `4K @ 30fps` video (`3840×2160`):** exposed on `id=1` (`IMX616`, verified via hardware H.264 encoder at `30.01 fps`).
- **All v2.0.0 capabilities preserved:** genuine `LEVEL_3` (`FULL + RAW + YUV_REPROCESSING`) on all 6 physical lenses (`0, 1, 2, 50, 52, 54`), logical Portrait (`23`) RAW map, `SELinux Enforcing`, and `UniHAL`.
- **Hardware validation (`SM-M536B`, `ZTO`, `M536BXXSFGZE2`):** full Camera2 feature matrix + Samsung Camera Portrait (`ID 23`) regression validated with zero crashes and zero tombstones.

## Upgrading from v1.0.0, v2.0.0, or v2.1.0

Flash `M53-Camera-Unlocker-2.1.1.zip` directly over any previous version in **KernelSU Manager** and reboot.
