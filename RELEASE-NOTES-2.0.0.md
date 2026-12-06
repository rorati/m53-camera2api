# M53 Camera Unlocker v2.0.0

## What Changed in v2.0.0

- **Genuine Camera2 API `LEVEL_3` (`FULL + RAW + YUV_REPROCESSING`) on all 6 physical lenses:**
  - `0` — Main rear camera (`S5KHM6`, `4000×3000`)
  - `1` — Front full (`IMX616`, `3264×2448`)
  - `2` — Front crop (`IMX616`, `2880×1980`)
  - `50` — Ultrawide (`IMX355`, `3264×2448`)
  - `52` — Depth (`GC02M1B`, `1600×1200`)
  - `54` — Macro (`GC02M1`, `1600×1200`)
- **Fixed native `YUV_REPROCESSING` crash (`libmtkcam_hwnode.so`):** added a 16-byte in-place fix in `P1NodeImp::releaseAction` (`0x11a724`) preventing premature `P1Node` uninit during reprocessing sessions across all lenses.
- **Updated `libmtkcam_metastore.so`:** enables `MANUAL_SENSOR`, `MANUAL_POST_PROCESSING`, `RAW`, `YUV_REPROCESSING`, manual keys, shading modes, and sets `maxFrameDuration` before `updateHardwareLevel` (fixing ID `52` `GC02M1B` classification prior to `PRO_OVERWRITE`) so the stock classifier natively promotes all 6 physical lenses to `LEVEL_3`.
- **Preserved stock Samsung Camera & safety:** Logical Bokeh ID `23` remains `LIMITED` with the `1.0.0` RAW stream map for Samsung Portrait compatibility; Secure ID `3` (`SECURE_IMAGE_DATA`), `SELinux Enforcing`, and `UniHAL` remain intact.
- **Updated KernelSU runtime scripts (`common.sh`, `service.sh`, `customize.sh`, `uninstall.sh`):**
  - Mounts, verifies, and rolls back all 3 vendor libraries (`libcam.hal3a.v3.so`, `libmtkcam_metastore.so`, `libmtkcam_hwnode.so`).
  - Verifies `LEVEL_3 + RAW + YUV_REPROCESSING` on IDs `0, 1, 2, 50, 52, 54` after boot.
  - Supports direct in-place upgrade from `1.0.0` (`versionCode=10` → `20`) in KernelSU Manager.
- **Hardware validation (`SM-M536B`, `ZTO`, `M536BXXSFGZE2`):** 6/6 physical lenses passed `static`, `PRIV+PRIV+YUV+RAW`, `PRIV+PRIV+JPEG+RAW`, and live `YUV_REPROCESSING` (`YUV → JPEG + YUV`) with zero crashes and zero tombstones.

## Upgrading from v1.0.0

Flash `M53-Camera-Unlocker-2.0.0.zip` directly over `1.0.0` in **KernelSU Manager** and reboot.

## Checksums (SHA-256)

```text
e5492cc733e62fc9c122e95276c7ba802007bb111253af32833c436b96cfbd27  M53-Camera-Unlocker-2.0.0.zip
71eefe64b3fd67d93d9eadf0032b65c653eca135b7e59f0630249b13ba86482b  files/libcam.hal3a.v3.so
3fb7a2a47ddf2ed3351cc8aa5e211aa8445299ac2e145924c38fb1a6571ef3ce  files/libmtkcam_metastore.so
4db95c5ba3fca264555c9a38f25ebe52b11e954542eeaace069572c3905a0aea  files/libmtkcam_hwnode.so
1c131117638f6b17d23e30f094188bca1e3e9881aa969f875ecc2678d5ce8942  files/aux-policy.jar
```
