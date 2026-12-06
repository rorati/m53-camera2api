#!/usr/bin/env python3
"""Patch cirurgico em libmtkcam_3rdparty.mtk.so para Remosaic automatico (>4000px) + ISO threshold 16000."""
import hashlib
import struct
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[1]
NDK_BIN = Path("/home/rorati/Android/Sdk/ndk/27.2.12479018/toolchains/llvm/prebuilt/linux-x86_64/bin")

STOCK_SHA = "08928f3cb54261d850f3dd814c71d2ad05d4143c379847464a6b46b9907596fe"
EXEC_START = 0x33000
CAVE = 0xAED00
CAVE_LIMIT = 0xAF000

STUB_ASM = """
.text
.p2align 2
.global check_highres_fallback
check_highres_fallback:
    cbnz w8, ret_cropzoom
    mov w9, #4000
    cmp w20, w9
    b.hi ret_true
    b ret_false
"""


def encode_b(src: int, dst: int) -> int:
    off = dst - src
    assert off % 4 == 0 and -(1 << 27) <= off < (1 << 27)
    return 0x14000000 | ((off >> 2) & 0x03FFFFFF)


def main() -> None:
    stock = REPO / "diagnostico-camera" / "level3-phase1" / "libmtkcam_3rdparty.mtk.so"
    output = ROOT / "libmtkcam_3rdparty_remosaic.so"
    orig = stock.read_bytes()
    assert hashlib.sha256(orig).hexdigest() == STOCK_SHA, "Stock libmtkcam_3rdparty.mtk.so hash mismatch!"
    assert orig[CAVE:CAVE_LIMIT] == bytes(CAVE_LIMIT - CAVE), "Cave not zeroed!"

    with TemporaryDirectory() as tmp:
        td = Path(tmp)
        src_s = td / "stub.S"
        src_s.write_text(STUB_ASM)
        obj = td / "stub.o"
        elf = td / "stub.elf"
        binf = td / "stub.bin"
        subprocess.run(
            [str(NDK_BIN / "clang"), "--target=aarch64-linux-android35", "-c", "-o", str(obj), str(src_s)],
            check=True,
        )
        subprocess.run(
            [
                str(NDK_BIN / "ld.lld"),
                "-Ttext", hex(CAVE),
                "-e", "check_highres_fallback",
                "--defsym=ret_cropzoom=0x77c3c",
                "--defsym=ret_true=0x77d28",
                "--defsym=ret_false=0x77d58",
                "-o", str(elf),
                str(obj),
            ],
            check=True,
        )
        subprocess.run(
            [str(NDK_BIN / "llvm-objcopy"), "-O", "binary", "-j", ".text", str(elf), str(binf)],
            check=True,
        )
        code = binf.read_bytes()
        assert len(code) == 20 and CAVE + len(code) <= CAVE_LIMIT

    patched = bytearray(orig)
    # Patch 1: 0x77c38 (cbz w8, 0x77d58 -> b 0xAED00)
    assert patched[0x77c38:0x77c3c] == bytes.fromhex("08090034"), "Unexpected insn at 0x77c38"
    struct.pack_into("<I", patched, 0x77c38, encode_b(0x77c38, CAVE))

    # Patch 2: 0x7863c (mov w9, #0x7d -> mov w9, #0x3e80 [16000])
    assert patched[0x7863c:0x78640] == bytes.fromhex("a90f8052"), "Unexpected insn at 0x7863c"
    patched[0x7863c:0x78640] = bytes.fromhex("09d08752")

    # Place stub in cave and extend PT_LOAD R E segment
    cave_end = CAVE + len(code)
    patched[CAVE:cave_end] = code

    phoff = struct.unpack_from("<Q", orig, 32)[0]
    phentsz, phnum = struct.unpack_from("<HH", orig, 54)
    assert phentsz == 56
    found = 0
    for i in range(phnum):
        at = phoff + i * phentsz
        kind, flags, off, vaddr, _, filesz, memsz, align = struct.unpack_from("<IIQQQQQQ", orig, at)
        if kind == 1 and (flags & 1):
            assert (off, vaddr, filesz, memsz) == (EXEC_START, EXEC_START, CAVE - EXEC_START, CAVE - EXEC_START)
            new_sz = cave_end - EXEC_START
            struct.pack_into("<QQ", patched, at + 32, new_sz, new_sz)
            found += 1
    assert found == 1

    output.write_bytes(patched)
    sha = hashlib.sha256(patched).hexdigest()
    print(f"[3rdparty_remosaic] STUB={len(code)}B CAVE_END={hex(cave_end)} FINAL_SHA256={sha}")

    # Verify disassembly of all 3 patched sites
    for label, start, stop in [
        ("hook@0x77c34", "0x77c34", "0x77c40"),
        ("iso@0x78638", "0x78638", "0x78644"),
        ("cave@0xaed00", "0xaed00", "0xaed14"),
    ]:
        out = subprocess.check_output(
            [str(NDK_BIN / "llvm-objdump"), "-d", f"--start-address={start}", f"--stop-address={stop}", str(output)],
            text=True,
        )
        print(f"--- {label} ---")
        for ln in out.splitlines():
            if ln.strip().startswith(("77c", "786", "aed")):
                print(ln)


if __name__ == "__main__":
    main()
