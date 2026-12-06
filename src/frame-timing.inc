// Driver frame rates are integers in tenths of a frame per second.
.equ M53_MIN_FPS_TENTHS, 33
.equ M53_DURATION_SCALE, 10000000000
.equ M53_MAX_FRAME_DURATION_NS, M53_DURATION_SCALE / M53_MIN_FPS_TENTHS
