// Patch ARM64 para libmtkcam_pipelinepolicy.so (SM-M536B / M536BXXSFGZE2)
// Corrige selecao de sensorMode 16:9 (4000x2252 / 3264x1836) quando ha stream App RAW10
// ou RAW Physical 4:3 configurado (ex: GCams em 16:9 usando RAW10), que deixava 748 linhas
// pretas no buffer RAW 4000x3000 (faixa preta ~356-371 px na lateral de fotos 16:9 verticais).
//
// Preserva 100% dos registradores vivos; usa apenas scratch registers (x8, x9, x10, NZCV).
// Sem impacto em sessoes sem App RAW (Camera Samsung Foto/Video 16:9, 4K, 60fps, Retrato, SMVR).

.text
.p2align 2
.global stub_4cell
stub_4cell:
    ldr  x8,  [x25, #0x10]     // pParsedAppImageStreamInfo.get()
    mov  w2,  wzr              // default 0 (16:9 stock)
    cbz  x8,  1f
    ldr  x9,  [x8, #0x58]      // vAppImage_Output_RAW16.size()
    ldr  x10, [x8, #0x80]      // vAppImage_Output_RAW10.size()
    orr  x9,  x9, x10
    ldr  x10, [x8, #0xf8]      // vAppImage_Output_RAW16_Physical.size()
    orr  x9,  x9, x10
    ldr  x10, [x8, #0x120]     // vAppImage_Output_RAW10_Physical.size()
    orr  x9,  x9, x10
    cmp  x9,  #0
    cset w2,  ne               // 1 (4:3) se houver App RAW; 0 (16:9) caso contrario
1:
    b    ret_4cell             // 0x65998

.p2align 2
.global stub_default
stub_default:
    ldr  x8,  [x20]            // pParsedAppImageStreamInfo.get()
    mov  w25, wzr              // default 0 (16:9 stock)
    cbz  x8,  2f
    ldr  x9,  [x8, #0x58]      // vAppImage_Output_RAW16.size()
    ldr  x10, [x8, #0x80]      // vAppImage_Output_RAW10.size()
    orr  x9,  x9, x10
    ldr  x10, [x8, #0xf8]      // vAppImage_Output_RAW16_Physical.size()
    orr  x9,  x9, x10
    ldr  x10, [x8, #0x120]     // vAppImage_Output_RAW10_Physical.size()
    orr  x9,  x9, x10
    cmp  x9,  #0
    cset w25, ne               // 1 (4:3) se houver App RAW; 0 (16:9) caso contrario
2:
    b    ret_default           // 0x4c174
