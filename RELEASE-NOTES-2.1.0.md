# M53 Camera Unlocker v2.1.0

## What's New in v2.1.0 (over v2.0.0)

- **Native 108 MP (`12000×9000`, `id=0`) & 32 MP (`6528×4896`, `id=1`) Hardware Remosaic:**
  - Exposed directly in standard `StreamConfigurationMap.getOutputSizes(ImageFormat.JPEG)` (`minFrameDuration = 50 ms`) so 3rd-party Camera2 apps see `108 MP` and `32 MP` out of the box.
  - Added surgical 20-byte patch in `libmtkcam_3rdparty.mtk.so` (`checkRemosaicSize` fallback for `maxW > 4000` + default ISO threshold raised from `125` to `16000` at `0x7863c`): triggers full native sensor switch (`BAYER10_UNPAK` `216 MB` / `63.9 MB`) automatically on `108 MP` / `32 MP` with zero debug props, while keeping normal `12 MP` / `8 MP` captures fast binned.
- **Extended Long Exposure:**
  - Rear `id=0` (`S5KHM6`): up to **`10 s`** real physical exposure (`maxFrameDuration = 10 s`).
  - Front (`id=1`, `id=2`, `IMX616`) and Ultrawide (`id=50`, `IMX355`): up to **`500 ms`** real physical exposure (`maxFrameDuration = 500 ms`).
- **Extended ISO on Ultrawide (`id=50`):** sensitivity range raised from `[50, 2400]` to **`[50, 6400]`**.
- **Fast `RAW10` (`format=37 / 0x25`) ZSL on all 3 main sensors:**
  - Rear `id=0` (`4000×3000`): `20.6 fps` vs `13.8 fps` RAW16 (`-37%` buffer).
  - Front `id=1` (`3264×2448`): `15.0 fps` vs `7.6 fps` RAW16 (`1.98×` faster).
  - Ultrawide `id=50` (`3264×2448`): `9.8 fps` (`-37.5%` buffer).
- **Digital Zoom `10×`:** `zoomRatioRange = [1.0, 10.0]` and `maxDigitalZoom = 10.0` across all lenses.
- **Front `4K @ 30fps` video (`3840×2160`):** exposed on `id=1` (`IMX616`, verified via hardware H.264 encoder at `30.01 fps`).
- **Samsung Portrait (`ID 23`) stability fix:** global debug property `vendor.debug.camera.hal3.eis30=1` is intentionally not enabled at boot because it triggers a `SIGSEGV` in `P2::StreamingProcessor::prepareEISVar` on Dual Bokeh Portrait (`ID 23`).
- **All v2.0.0 capabilities preserved:** genuine `LEVEL_3` (`FULL + RAW + YUV_REPROCESSING`) on all 6 physical lenses (`0, 1, 2, 50, 52, 54`), logical Portrait (`23`) RAW map, `SELinux Enforcing`, and `UniHAL`.
- **Hardware validation (`SM-M536B`, `ZTO`, `M536BXXSFGZE2`):** full Camera2 feature matrix + Samsung Camera Portrait (`ID 23`) regression validated with zero crashes and zero tombstones.

## Upgrading from v1.0.0 or v2.0.0

Flash `M53-Camera-Unlocker-2.1.0.zip` directly over `1.0.0` or `2.0.0` in **KernelSU Manager** and reboot.
