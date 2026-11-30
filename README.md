# M53 Camera Unlocker

Módulo para **Samsung Galaxy M53 5G (`SM-M536B`)** que desbloqueia suporte à **Camera2 API `FULL` e `RAW16`** (mantendo SELinux `Enforcing`, UniHAL e a Câmera Samsung funcionando).

> **Aviso:** este módulo foi **totalmente desenvolvido via vibecoding** e **testado exclusivamente no KernelSU** (SM-M536B ZTO, firmware `M536BXXSFGZE2`, Android 16 / One UI 8). **Use por sua conta e risco.**

## O que ele faz

- Libera **Camera2 API `FULL`** nos IDs `0`, `1` e `2`.
- Libera captura **RAW16 / DNG** para uso em GCams (em pacote Samsung `com.samsung.*`, sem necessidade de Zygisk).
- **IDs das câmeras:**
  - `0` — Principal traseira
  - `1` e `2` — Frontal
  - `50` — Ultrawide
  - `54` — Macro
  - `52` — Profundidade
  - `23` — Lógica / Retrato

## Instalação

**Requisito:** ter o **DFRoot instalado e ativo** no aparelho antes de instalar o módulo.

1. Baixe `M53-Camera-Unlocker-1.0.0.zip`.
2. Instale pelo **KernelSU Manager** e reinicie o aparelho.
3. Para usar as lentes auxiliares (`50` e `54`), utilize uma GCam com pacote nativo Samsung (`scan3d`, `ruler`, `hcstrike`, `com.samsung.agc.*`).

**SHA-256 (`M53-Camera-Unlocker-1.0.0.zip`):**  
`b20e85f300d3f69e470f75ad968386977743351b0d7cf019399d315936cb94cc`

## Remoção / Recuperação

Remova o módulo pelo **KernelSU Manager** e reinicie. Em caso de problema, use o modo seguro do KernelSU ou crie `/data/adb/modules/m53-camera-unlocker/disable` e reinicie.
