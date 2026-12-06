.include "frame-timing.inc"

.text
.p2align 2
.global use_requested_duration
use_requested_duration:
    stp x8, x10, [sp, #-32]!
    stp x11, x12, [sp, #16]
    mrs x12, nzcv

    // The primary and front sensors use different request pipelines.
    cbnz w0, restore
    ldr w8, [x19, #36]
    cmp w8, #1
    b.hi restore

    // Apply if CONTROL_MODE or CONTROL_AE_MODE is OFF.
    ldrb w8, [x19, #248]
    cbz w8, manual_duration
    ldr w8, [x19, #260]
    cbnz w8, clear_previous

manual_duration:
    ldr x10, [x19, #376]
    ldr x11, [sp, #184]      // Original parse stack slot +152 for the stream minimum.
    cmp x10, x11
    csel x10, x10, x11, hs
    ldr x11, =8000000
    cmp x10, x11
    b.lo clear_previous
    ldr x11, =M53_MAX_FRAME_DURATION_NS
    cmp x10, x11
    b.hi clear_previous

    // Existing HAL fields use thousandths of a frame per second.
    ldr x11, =1000000000000
    udiv x8, x11, x10
    ldr w10, [x19, #256]
    cbz w10, limit_fps
    cmp w8, w10
    csel w8, w8, w10, lo
limit_fps:
    // An FPS limit from the HAL must not select a step slower than the advertised maximum.
    mov w10, #(M53_MIN_FPS_TENTHS * 100)
    cmp w8, w10
    csel w8, w8, w10, hs

    adr x11, phase_state
    ldr w10, [x19, #36]
    cbnz w10, first_frame
    ldr x10, [x11]
    cmp x10, x19
    b.ne first_frame
    ldr w10, [x11, #8]
    cbz w10, first_frame
    stp w10, w10, [x19, #252]
    b save_current
first_frame:
    str x19, [x11]
    stp w8, w8, [x19, #252]
save_current:
    str w8, [x11, #8]

    // Convert planned millifps to the driver's tenths of a frame per second.
    mov w10, #100
    udiv w8, w8, w10
    ldr x10, =M53_DURATION_SCALE
    udiv x8, x10, x8
    ldr w9, [x19, #236]
    bfi x8, x9, #32, #32
    and w10, w9, #0xff
    add x11, x11, #16
    add x11, x11, x10, lsl #3
    stlr x8, [x11]
    b restore
clear_previous:
    adr x11, phase_state
    stp xzr, xzr, [x11]
    ldr w8, [x19, #236]
    and w10, w8, #0xff
    add x11, x11, #16
    add x11, x11, x10, lsl #3
    stlr xzr, [x11]

restore:
    msr nzcv, x12
    ldp x11, x12, [sp, #16]
    ldp x8, x10, [sp], #32
    mov w9, #3
    b continue_parse
    .ltorg

.p2align 2
.global reset_session
reset_session:
    stp x8, x9, [sp, #-16]!
    ldr w8, [x0, #36]
    cmp w8, #1
    b.hi config_continue
    adr x8, phase_state
    mov w9, #129
reset_slot:
    stp xzr, xzr, [x8], #16
    sub w9, w9, #1
    cbnz w9, reset_slot
config_continue:
    ldp x8, x9, [sp], #16
    sub sp, sp, #0x100
    b continue_config

.p2align 2
.global align_capture_result
align_capture_result:
    stp x29, x30, [sp, #-112]!
    str x20, [sp, #16]
    mov x29, sp
    bl assign_metadata
    mov x20, x0
    ldr w8, [x19, #36]
    cmp w8, #1
    b.hi end_result

    adr x8, phase_state
    ldr x10, [x8]
    cmp x10, x19
    b.ne end_result
    and w9, w23, #0xff
    add x8, x8, #16
    add x8, x8, x9, lsl #3
    ldar x9, [x8]
    lsr x10, x9, #32
    cmp w10, w23
    b.ne end_result
    cbz w9, end_result
    uxtw x9, w9
    str x9, [sp, #96]

    // Preserve other tags and update only an existing int64 frame duration.
    movi v0.2d, #0
    stp q0, q0, [sp, #32]
    stp q0, q0, [sp, #64]
    add x8, sp, #32
    add x0, x21, #0x38
    mov w1, #1
    movk w1, #0xe, lsl #16
    mov w2, #0
    bl entry_for
    add x0, sp, #32
    bl entry_count
    cmp w0, #1
    b.ne delete_entry

    // These two symbol addresses are from the verified copy of libmtkcam_metadata.so.
    adr x8, update_got
    ldr x8, [x8]
    ldr x9, [x8]
    ldr x10, =0xa9015ffca9bc7bfd
    cmp x9, x10
    b.ne delete_entry
    sub x8, x8, #0x7, lsl #12
    sub x8, x8, #0x3e0
    ldr x9, [x8]
    ldr x10, =0xf9000bfca9bc7bfd
    cmp x9, x10
    b.ne delete_entry
    add x0, sp, #32
    mov w1, #0
    add x2, sp, #96
    blr x8
    add x0, x21, #0x38
    mov w1, #1
    movk w1, #0xe, lsl #16
    add x2, sp, #32
    bl update_metadata
delete_entry:
    add x0, sp, #32
    bl destroy_entry
end_result:
    mov x0, x20
    ldr x20, [sp, #16]
    ldp x29, x30, [sp], #112
    ret
    .ltorg
