.text
.p2align 2

// Entrada igual a IMetadata::update: x0=metadata, w1=tag, x2=IEntry.
.global add_raw_capability
add_raw_capability:
    stp x0, x1, [sp, #-48]!
    stp x2, x30, [sp, #16]
    mov x0, x2
    add x1, sp, #32
    mov w9, #3                // ANDROID_REQUEST_AVAILABLE_CAPABILITIES_RAW
    strb w9, [sp, #32]
    bl push_u8
    ldp x2, x30, [sp, #16]
    ldp x0, x1, [sp], #48
    b update_entry

.global add_raw_stream
add_raw_stream:
    stp x0, x1, [sp, #-64]!
    stp x2, x30, [sp, #16]
    stp x19, x20, [sp, #32]
    adr x19, raw_candidate
    adr x20, raw_candidate_end
1:
    ldr x0, [sp, #16]
    mov x1, x19
    bl push_i64
    add x19, x19, #8
    cmp x19, x20
    b.ne 1b
    ldp x19, x20, [sp, #32]
    ldp x2, x30, [sp, #16]
    ldp x0, x1, [sp], #64
    b update_entry

.p2align 3
raw_candidate:
    // Formato RAW16, matriz ativa do ID 0, direção OUTPUT.
    // Tempos iniciais emprestados da tupla original do mesmo tamanho.
    .ifdef m53_regular_raw
    .quad 32, 4000, 3000, 0, 50000000, 33333333
    .else
    .quad 32, 4000, 3000, 0, 66666666, 33333333
    .endif
raw_candidate_end:
