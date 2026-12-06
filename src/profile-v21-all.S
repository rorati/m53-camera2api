.include "frame-timing.inc"

.ifdef m53_regular_raw
.equ M53_LARGE_RAW_MIN_NS, 50000000
.else
.equ M53_LARGE_RAW_MIN_NS, 66666666
.endif

.text
.p2align 2

.macro set_metadata low_tag, section, begin, end, push, width, append
    mov x0, x20
    mov w1, #\low_tag
    movk w1, #\section, lsl #16
    adr x2, \begin
    adr x3, \end
    adr x4, \push
    mov w5, #\width
    mov w6, #\append
    bl write_values
.endm

.global prepare_full
prepare_full:
    ldr w8, [x0, #16]
    .ifdef m53_ultrawide_raw
    cmp w8, #2
    b.eq imx355_raw
    .endif
    .ifdef m53_gc02m1_id
    cmp w8, #m53_gc02m1_id
    b.eq gc02m1_raw
    .endif
    .ifdef m53_both_gc02m1
    cmp w8, #3
    b.eq gc02m1_raw
    .endif
    // Metastore device IDs 0, 1 and 6 map to public Camera2 IDs 0, 2 and 1.
    cmp w8, #1
    b.ls public_camera
    cmp w8, #6
    .ifdef m53_logical_raw
    b.ne match_bokeh
    .else
    b.ne unchanged
    .endif
public_camera:
    stp x19, x20, [sp, #-32]!
    str x30, [sp, #16]
    mov x19, x0
    mov x20, x1

    bl apply_manual_l3
    ldr w8, [x19, #16]
    cbnz w8, check_front_raw
    // ID 0 (S5KHM6): 10s long exposure + maxFrameDuration, EIS [0,1], RAW10, 108MP JPEG
    set_metadata 3, 15, s5khm6_exposure, s5khm6_exposure_end, push_i64, 8, 0
    set_metadata 4, 15, s5khm6_max_dur, s5khm6_exposure_end, push_i64, 8, 0
    set_metadata 26, 1, eis_modes, eis_modes_end, push_u8, 1, 0
    adr x2, desc_s5khm6_raw10
    bl write_stream_desc
    adr x2, desc_s5khm6_108mp
    bl write_stream_desc
    b classify

check_front_raw:
    // ID 1 (w8==6) & ID 2 (w8==1): 500ms long exposure + maxFrameDuration
    set_metadata 3, 15, imx616_exposure, imx616_exposure_end, push_i64, 8, 0
    set_metadata 4, 15, imx616_max_dur, imx616_exposure_end, push_i64, 8, 0
    ldr w8, [x19, #16]
    cmp w8, #1
    b.eq imx616_crop
    cmp w8, #6
    b.ne classify
    adr x2, desc_imx616_full_raw16
    bl write_stream_desc
    adr x2, desc_3264_raw10
    bl write_stream_desc
    adr x2, desc_front_4k
    bl write_stream_desc
    adr x2, desc_imx616_32mp
    b front_raw_cap
imx616_crop:
    adr x2, desc_imx616_crop_raw16
front_raw_cap:
    bl write_stream_desc
    set_metadata 12, 12, front_raw_capability, front_raw_capability_end, push_u8, 1, 1
classify:
    mov x0, x19
    mov x1, x20
    ldr x30, [sp, #16]
    ldp x19, x20, [sp], #32
unchanged:
    b classify_hardware_level

.p2align 2
apply_manual_l3:
    str x30, [sp, #-16]!
    set_metadata 12, 12, manual_caps, manual_caps_end, push_u8, 1, 1
    set_metadata 13, 12, manual_keys, manual_keys_end, push_i32, 4, 1
    set_metadata 14, 12, manual_keys, manual_keys_end, push_i32, 4, 1
    set_metadata 7, 18, shading_modes, shading_modes_end, push_u8, 1, 0
    set_metadata 4, 15, longest_frame, longest_frame_end, push_i64, 8, 0
    // Zoom 10x: CONTROL_ZOOM_RATIO_RANGE (0x01002e) & SCALER_AVAILABLE_MAX_DIGITAL_ZOOM (0x0d0004)
    set_metadata 46, 1, zoom_range, zoom_range_end, push_f32, 4, 0
    set_metadata 4, 13, zoom_max, zoom_range_end, push_f32, 4, 0
    mov x0, x20
    mov w1, #0x150000
    bl remove_metadata
    ldr x30, [sp], #16
    ret

.p2align 2
write_values:
    stp x29, x30, [sp, #-128]!
    stp x19, x20, [sp, #16]
    stp x21, x22, [sp, #32]
    stp x23, x24, [sp, #48]
    mov x29, sp
    mov x19, x0
    mov w20, w1
    mov x21, x2
    mov x22, x3
    mov x23, x4
    mov w24, w5

    movi v0.2d, #0
    stp q0, q0, [sp, #64]
    stp q0, q0, [sp, #96]
    cbz w6, new_entry
    add x8, sp, #64
    mov w2, #0
    bl find_entry
    b values_loop
new_entry:
    add x0, sp, #64
    bl create_entry
values_loop:
    add x0, sp, #64
    mov x1, x21
    blr x23
    add x21, x21, x24
    cmp x21, x22
    b.lo values_loop

    mov x0, x19
    mov w1, w20
    add x2, sp, #64
    bl update_entry
    add x0, sp, #64
    bl destroy_entry
    ldp x23, x24, [sp, #48]
    ldp x21, x22, [sp, #32]
    ldp x19, x20, [sp, #16]
    ldp x29, x30, [sp], #128
    ret

.macro write_aux_tag low_tag, start, end, push, width
    mov x0, x20
    mov w1, #\low_tag
    movk w1, #13, lsl #16
    add x2, x21, #\start
    add x3, x21, #\end
    adr x4, \push
    mov w5, #\width
    mov w6, #1
    bl write_values
.endm

// Compact 20-byte stream descriptor { uint32_t fmt, w, h, min_ns, stall_ns } -> 4 tags on stack.
.p2align 2
write_stream_desc:
    stp x21, x30, [sp, #-144]!
    ldr w8, [x2, #0]
    ldr w9, [x2, #4]
    ldr w10, [x2, #8]
    ldr w11, [x2, #12]
    ldr w12, [x2, #16]
    add x21, sp, #16
    // +0..47: 0x0d001c (.quad fmt, w, h, 0, min_ns, stall_ns)
    stp x8, x9, [x21, #0]
    stp x10, xzr, [x21, #16]
    stp x11, x12, [x21, #32]
    // +48..63: 0x0d000a (.word fmt, w, h, 0)
    stp w8, w9, [x21, #48]
    stp w10, wzr, [x21, #56]
    // +64..95: 0x0d000b (.quad fmt, w, h, min_ns)
    stp x8, x9, [x21, #64]
    stp x10, x11, [x21, #80]
    // +96..127: 0x0d000c (.quad fmt, w, h, stall_ns)
    stp x8, x9, [x21, #96]
    stp x10, x12, [x21, #112]

    write_aux_tag 28, 0, 48, push_i64, 8
    write_aux_tag 10, 48, 64, push_i32, 4
    write_aux_tag 11, 64, 96, push_i64, 8
    write_aux_tag 12, 96, 128, push_i64, 8
    ldp x21, x30, [sp], #144
    ret

manual_caps:
    .byte 1, 2, 7
manual_caps_end:
shading_modes:
    .byte 0, 1
shading_modes_end:
eis_modes:
    .byte 0, 1
eis_modes_end:
front_raw_capability:
    .byte 3
front_raw_capability_end:

.p2align 2
manual_keys:
    .word 0x0e0001, 0x130000, 0x130001, 0x130002, 0x130003
manual_keys_end:
zoom_range:
    .float 1.0
zoom_max:
    .float 10.0
zoom_range_end:
imx355_iso:
    .word 50, 6400
imx355_iso_end:

// Compact 20-byte descriptors: fmt, width, height, min_ns, stall_ns
.p2align 2
desc_imx616_full_raw16:
    .word 32, 3264, 2448, M53_LARGE_RAW_MIN_NS, 33333333
desc_imx616_crop_raw16:
    .word 32, 2880, 1980, M53_LARGE_RAW_MIN_NS, 33333333
desc_gc02m1_raw16:
    .word 32, 1600, 1200, 33333333, 33333333
desc_bokeh_raw16:
    .word 32, 4000, 3000, M53_LARGE_RAW_MIN_NS, 33333333
desc_s5khm6_raw10:
    .word 37, 4000, 3000, 33333333, 0
desc_3264_raw10:
    .word 37, 3264, 2448, 33333333, 0
desc_front_4k:
    .word 34, 3840, 2160, 33333333, 0
desc_s5khm6_108mp:
    .word 33, 12000, 9000, 50000000, 200000000
desc_imx616_32mp:
    .word 33, 6528, 4896, 50000000, 100000000

.p2align 3
s5khm6_exposure:
    .quad 41660
s5khm6_max_dur:
    .quad 10000000000
s5khm6_exposure_end:
imx616_exposure:
    .quad 99900
imx616_max_dur:
    .quad 500000000
imx616_exposure_end:
imx355_exposure:
    .quad 15000
imx355_max_dur:
    .quad 500000000
imx355_exposure_end:
gc02m1_exposure:
    .quad 103763, 100000001
gc02m1_exposure_end:
longest_frame:
    .quad M53_MAX_FRAME_DURATION_NS
longest_frame_end:

.text
.p2align 2
.global front_raw_geometry
front_raw_geometry:
    str x30, [sp, #-16]!
    bl item_rect
    ldr w8, [x20, #16]
    cmp w8, #1
    b.ne 1f
    mov x1, #2880
    movk x1, #1980, lsl #32
1:
    ldr x30, [sp], #16
    ret

.ifdef m53_ultrawide_raw
imx355_raw:
    adr x2, desc_imx616_full_raw16
    mov w3, #1
    b write_aux_raw
.endif

.ifdef m53_gc02m1_id
gc02m1_raw:
    adr x2, desc_gc02m1_raw16
    mov w3, #1
    b write_aux_raw
.endif

.ifdef m53_regular_raw
.p2align 2
.global jpeg_min_duration
jpeg_min_duration:
    mov w8, #0xa055
    movk w8, #0x1fc, lsl #16
    str x8, [x1]
    b push_i64
.endif

.ifdef m53_logical_raw
.p2align 2
match_bokeh:
    cmp w8, #5
    b.ne unchanged
    stp x19, x20, [sp, #-96]!
    stp x21, x30, [sp, #16]
    mov x19, x0
    mov x20, x1
    movi v0.2d, #0
    stp q0, q0, [sp, #32]
    stp q0, q0, [sp, #64]
    mov x0, x20
    mov w1, #0x1a0000
    mov w2, wzr
    add x8, sp, #32
    bl find_entry
    add x0, sp, #32
    bl entry_count
    cmp w0, #5
    b.ne bokeh_no_match
    mov w21, wzr
bokeh_match_byte:
    add x0, sp, #32
    mov w1, w21
    bl item_u8
    adr x8, bokeh_physical_ids
    ldrb w8, [x8, w21, uxtw]
    cmp w0, w8
    b.ne bokeh_no_match
    add w21, w21, #1
    cmp w21, #5
    b.lo bokeh_match_byte
    mov w21, #1
    b bokeh_finish_match
bokeh_no_match:
    mov w21, wzr
bokeh_finish_match:
    add x0, sp, #32
    bl destroy_entry
    mov x0, x19
    mov x1, x20
    mov w8, w21
    ldp x21, x30, [sp, #16]
    ldp x19, x20, [sp], #96
    cbz w8, unchanged
    adr x2, desc_bokeh_raw16
    mov w3, #0
    b write_aux_raw

bokeh_physical_ids:
    .byte 48, 0, 53, 50, 0

.p2align 2
write_aux_raw:
    stp x19, x20, [sp, #-48]!
    stp x21, x22, [sp, #16]
    str x30, [sp, #32]
    mov x19, x0
    mov x20, x1
    mov w22, w3
    bl write_stream_desc
    cbz w22, aux_raw_done
    set_metadata 12, 12, front_raw_capability, front_raw_capability_end, push_u8, 1, 1
    bl apply_manual_l3
    ldr w8, [x19, #16]
    cmp w8, #2
    b.ne aux_gc02m1_exp
    // ID 50 (IMX355): RAW10 + 500ms exposure/maxDur + ISO 6400
    adr x2, desc_3264_raw10
    bl write_stream_desc
    set_metadata 3, 15, imx355_exposure, imx355_exposure_end, push_i64, 8, 0
    set_metadata 4, 15, imx355_max_dur, imx355_exposure_end, push_i64, 8, 0
    set_metadata 1, 15, imx355_iso, imx355_iso_end, push_i32, 4, 0
    b aux_raw_done
aux_gc02m1_exp:
    set_metadata 3, 15, gc02m1_exposure, gc02m1_exposure_end, push_i64, 8, 0
aux_raw_done:
    mov x0, x19
    mov x1, x20
    ldr x30, [sp, #32]
    ldp x21, x22, [sp, #16]
    ldp x19, x20, [sp], #48
    b classify_hardware_level
.endif
