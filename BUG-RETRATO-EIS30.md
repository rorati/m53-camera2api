# Bug crítico no modo Retrato — `M53 Camera Unlocker v2.1.0` (`vendor.debug.camera.hal3.eis30=1`)

## Sintoma
Ao abrir o modo **Retrato** (câmera lógica `ID 23` = `0 + 52`) na **Câmera Samsung** com o `m53-camera-unlocker v2.1.0` ativo, o `sec-camera-provider` sofre crash nativo (`SIGSEGV`) e a Câmera Samsung exibe **"Erro na câmera"** (todos os devices `0, 1, 2, 23, 50, 52, 54` resetam para `CAMERA_STATE_CLOSED`).

## Evidência real no aparelho (`RXCW202KS3D`, 2026-12-06 17:42–17:43)
3 tombstones consecutivos idênticos (`/data/tombstones/tombstone_26`, `tombstone_27`, `tombstone_28`):

```text
Cmdline: /vendor/bin/hw/vendor.samsung.hardware.camera.provider-service_64
tid: p2_streaming
signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0x0000000000000000
Cause: null pointer dereference (x0 = 0x0)
backtrace:
  #00 pc 0000000000271d4c /vendor/lib64/libmtkcam_hwnode.so (P2::StreamingProcessor::prepareEISVar(P2::P2Util::SimpleIn&, NSCam::NSCamFeature::NSFeaturePipe::FeaturePipeParam&, android::sp<P2::P2Request> const&, android::sp<NSCam::Feature::P2Util::Cropper> const&, NSCam::MRectF const&) const+876)
  #01 pc 00000000002731f8 /vendor/lib64/libmtkcam_hwnode.so (P2::StreamingProcessor::prepareEIS(P2::P2Util::SimpleIn&, NSCam::Feature::ILog const&) const+264)
  #02 pc 000000000024b938 /vendor/lib64/libmtkcam_hwnode.so (P2::StreamingProcessor::prepareFeatureParam(...) +200)
```

## Causa raiz
- Em `m53-camera-unlocker-2.1.0/service.sh` (linha 74), o módulo executa:
  ```sh
  /system/bin/setprop vendor.debug.camera.hal3.eis30 1
  ```
- Essa propriedade de debug global força o `P2::StreamingProcessor` a entrar em `prepareEIS()` -> `prepareEISVar()` também no modo Retrato lógico (`ID 23`), onde o ponteiro de EIS (`x0`) não é inicializado e provoca dereferência nula imediata.

## Validação ao vivo da mitigação (`RXCW202KS3D`)
- Antes: `tombstone_28`, `sec-camera-provider` PID `7224`, `vendor.debug.camera.hal3.eis30=1`.
- Após `setprop vendor.debug.camera.hal3.eis30 0` (sem reiniciar o provider) e abrir **RETRATO** na Câmera Samsung:
  - Mesmo PID do provider (`7224`), **zero** novo tombstone em `/data/tombstones/`.
  - Modo **Retrato** abriu e permaneceu ativo normalmente (`Retrato, Modo`, `Retrato Efeitos`, `Tirar foto`).

## Ação recomendada para o `m53-camera-unlocker`
1. Remover `/system/bin/setprop vendor.debug.camera.hal3.eis30 1` de `service.sh` (ou restringir EIS 3.0 internamente apenas a sessões de vídeo, nunca via propriedade global de debug que afeta o Dual Bokeh `ID 23`).
2. Incluir o modo **Retrato** da Câmera Samsung na bateria de regressão antes do próximo release.

## Resolução e Validação QA (2026-12-06)
- **Corrigido:** `/system/bin/setprop vendor.debug.camera.hal3.eis30 1` removido de `service.sh`, referências atualizadas em `module.prop`, `customize.sh`, `README.md` e `RELEASE-NOTES-2.1.0.md`, ZIP `release/M53-Camera-Unlocker-2.1.0.zip` reconstruído e sincronizado em `/data/adb/modules/m53-camera-unlocker/` e `/sdcard/Download/`.
- **QA ao vivo (`RXCW202KS3D`, coexistindo com `m53-rehidden-mods v2.0.1`):**
  - **Retrato (`ID 23`):** PASS (preview ativo + disparo real `4.70 MB`).
  - **Câmera Samsung (11/11 cenários):** Foto `1×`/`0.5×`, Retrato, Vídeo `UHD 4K 1×`, Vídeo `FHD 30 0.5×`/`1×`, Vídeo `FHD 60 1×`, Pro, Vídeo Pro, Câmera Lenta (`1280×720@240`), Super Câmera Lenta, Noturno, Macro e Frontal (Foto + Vídeo) — **100% PASS**.
  - **Camera2 v2.1:** 4 `.so` ativos, `LEVEL_3` nas 6 lentes, 108 MP (`id=0`), 32 MP + 4K (`id=1`), `RAW10` (`0/1/50`), 10s (`id=0`), ISO 6400 (`id=50`).
  - **Estabilidade:** `sec-camera-provider` PID `7224` inalterado, **0** novos tombstones, **0** `FATAL EXCEPTION`, `SELinux = Enforcing`, `vendor.camera.unihal.enable = true`, `vendor.debug.camera.hal3.eis30 = 0`.
