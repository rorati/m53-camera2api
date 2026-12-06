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
    set_metadata 3, 15, exposure_range, exposure_range_end, push_i64, 8, 0
check_front_raw:
    ldr w8, [x19, #16]
    cmp w8, #1
    b.eq imx616_crop
    cmp w8, #6
    b.ne classify
    adr x2, imx616_full_stream
    b front_raw_cap
imx616_crop:
    adr x2, imx616_crop_stream
front_raw_cap:
    bl write_raw_streams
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
    // Re-evaluate using the stock classifier and verified sensor limits.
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

manual_caps:
    .byte 1, 2, 7
manual_caps_end:
shading_modes:
    .byte 0, 1
shading_modes_end:

.p2align 2
manual_keys:
    .word 0x0e0001, 0x130000, 0x130001, 0x130002, 0x130003
manual_keys_end:

.p2align 3
exposure_range:
    .quad 41660, 150000000
exposure_range_end:
longest_frame:
    .quad M53_MAX_FRAME_DURATION_NS
longest_frame_end:
imx355_exposure:
    .quad 15000, 100000001
imx355_exposure_end:
gc02m1_exposure:
    .quad 103763, 100000001
gc02m1_exposure_end:

.p2align 3
imx616_full_stream:
    .quad 32, 3264, 2448, 0, M53_LARGE_RAW_MIN_NS, 33333333
imx616_full_stream_end:
full_map:
    .word 32, 3264, 2448, 0
full_map_end:
full_min:
    .quad 32, 3264, 2448, M53_LARGE_RAW_MIN_NS
full_min_end:
full_stall:
    .quad 32, 3264, 2448, 33333333
full_stall_end:

.p2align 3
imx616_crop_stream:
    .quad 32, 2880, 1980, 0, M53_LARGE_RAW_MIN_NS, 33333333
imx616_crop_end:
crop_map:
    .word 32, 2880, 1980, 0
crop_map_end:
crop_min:
    .quad 32, 2880, 1980, M53_LARGE_RAW_MIN_NS
crop_min_end:
crop_stall:
    .quad 32, 2880, 1980, 33333333
crop_stall_end:
front_raw_capability:
    .byte 3
front_raw_capability_end:

.text
.p2align 2
.global front_raw_geometry
front_raw_geometry:
    str x30, [sp, #-16]!
    bl item_rect
    ldr w8, [x20, #16]
    cmp w8, #1
    b.ne 1f
    // Use the cropped Camera2 geometry for the RAW stream.
    mov x1, #2880
    movk x1, #1980, lsl #32
1:
    ldr x30, [sp], #16
    ret

.macro auxiliary_raw_profile label, stream, map, min, stall, advertise=1
\label:
    .ifdef m53_logical_raw
    adr x2, \stream
    mov w3, #\advertise
    b write_aux_raw
    .else
    stp x19, x20, [sp, #-32]!
    str x30, [sp, #16]
    mov x19, x0
    mov x20, x1

    set_metadata 28, 13, \stream, \stream\()_end, push_i64, 8, 1
    set_metadata 10, 13, \map, \map\()_end, push_i32, 4, 1
    set_metadata 11, 13, \min, \min\()_end, push_i64, 8, 1
    set_metadata 12, 13, \stall, \stall\()_end, push_i64, 8, 1
    .if \advertise
    set_metadata 12, 12, front_raw_capability, front_raw_capability_end, push_u8, 1, 1
    .endif

    mov x0, x19
    mov x1, x20
    ldr x30, [sp, #16]
    ldp x19, x20, [sp], #32
    b classify_hardware_level
    .endif
.endm

.ifdef m53_ultrawide_raw
// Same geometry as the full IMX616 view. Timings are provisional.
auxiliary_raw_profile imx355_raw, imx616_full_stream, full_map, full_min, full_stall
.endif

.ifdef m53_gc02m1_id
auxiliary_raw_profile gc02m1_raw, gc02m1_stream, gc02m1_map, gc02m1_min, gc02m1_stall

// Both GC02M1 variants publish this geometry and JPEG timing. Their CFA stays sensor-specific.
.p2align 3
gc02m1_stream:
    .quad 32, 1600, 1200, 0, 33333333, 33333333
gc02m1_stream_end:
gc02m1_map:
    .word 32, 1600, 1200, 0
gc02m1_map_end:
gc02m1_min:
    .quad 32, 1600, 1200, 33333333
gc02m1_min_end:
gc02m1_stall:
    .quad 32, 1600, 1200, 33333333
gc02m1_stall_end:
.endif

.ifdef m53_regular_raw
.p2align 2
.global jpeg_min_duration
jpeg_min_duration:
    // The isolated JPEG streams sustain a 30 fps sensor interval.
    mov w8, #0xa055
    movk w8, #0x1fc, lsl #16
    str x8, [x1]
    b push_i64
.endif


.ifdef m53_logical_raw
.p2align 2
match_bokeh:
    // Five physical entries precede the first DEFAULT_STEREO_SETTING combination.
    cmp w8, #5
    b.ne unchanged
    // updateData has already produced the sorted, NUL-separated public physical IDs.
    // Match this device by its actual constituents on this firmware.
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
    b bokeh_raw

bokeh_physical_ids:
    .byte 48, 0, 53, 50, 0
.p2align 2
.ifdef m53_logical_raw_cap
auxiliary_raw_profile bokeh_raw, bokeh_stream, bokeh_map, bokeh_min, bokeh_stall
.else
auxiliary_raw_profile bokeh_raw, bokeh_stream, bokeh_map, bokeh_min, bokeh_stall, 0
.endif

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

write_raw_streams:
    stp x21, x30, [sp, #-16]!
    mov x21, x2
    // All four profiles have the same consecutive 128-byte layout.
    write_aux_tag 28, 0, 48, push_i64, 8
    write_aux_tag 10, 48, 64, push_i32, 4
    write_aux_tag 11, 64, 96, push_i64, 8
    write_aux_tag 12, 96, 128, push_i64, 8
    ldp x21, x30, [sp], #16
    ret

write_aux_raw:
    stp x19, x20, [sp, #-48]!
    stp x21, x22, [sp, #16]
    str x30, [sp, #32]
    mov x19, x0
    mov x20, x1
    mov w22, w3
    bl write_raw_streams
    cbz w22, aux_raw_done
    set_metadata 12, 12, front_raw_capability, front_raw_capability_end, push_u8, 1, 1
    ldr w8, [x19, #16]
    adr x2, imx355_exposure
    adr x9, gc02m1_exposure
    cmp w8, #2
    csel x2, x2, x9, eq
    add x3, x2, #16
    mov x0, x20
    mov w1, #3
    movk w1, #15, lsl #16
    adr x4, push_i64
    mov w5, #8
    mov w6, #0
    bl write_values
    bl apply_manual_l3
aux_raw_done:
    mov x0, x19
    mov x1, x20
    ldr x30, [sp, #32]
    ldp x21, x22, [sp, #16]
    ldp x19, x20, [sp], #48
    b classify_hardware_level

// Logical geometry from the S5KHM6 bokeh profile. Timings are provisional.
.p2align 3
bokeh_stream:
    .quad 32, 4000, 3000, 0, M53_LARGE_RAW_MIN_NS, 33333333
bokeh_stream_end:
bokeh_map:
    .word 32, 4000, 3000, 0
bokeh_map_end:
bokeh_min:
    .quad 32, 4000, 3000, M53_LARGE_RAW_MIN_NS
bokeh_min_end:
bokeh_stall:
    .quad 32, 4000, 3000, 33333333
bokeh_stall_end:
.endif
