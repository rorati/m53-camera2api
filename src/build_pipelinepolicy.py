#!/usr/bin/env python3
"""Constroi libmtkcam_pipelinepolicy.so com fix 16:9 RAW10/Physical 4:3 em SensorSettingPolicy4cell e Default."""
import argparse
import hashlib
import struct
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent
REPO = ROOT.parents[1]
DEFAULT_STOCK = REPO / "diagnostico-camera" / "level3-phase1" / "libmtkcam_pipelinepolicy.so"
DEFAULT_OUTPUT = REPO / "diagnostico-camera" / "v21-research" / "libmtkcam_pipelinepolicy_raw10fix.so"
SRC = ROOT / "pipelinepolicy-raw10-4by3.S"
NDK_BIN = Path("/home/rorati/Android/Sdk/ndk/27.2.12479018/toolchains/llvm/prebuilt/linux-x86_64/bin")

STOCK_HASH = "ac99be2f9660c79e359e94ec29f63caf7317ecb39a0f5402ee9d5a52d0d0ad20"
EXEC_START = 0x2E000
CAVE = 0xC75C0
CAVE_LIMIT = 0xC8000

HOOK_4CELL = 0x65630
EXPECTED_4CELL = 0x2A1F03E2  # mov w2, wzr
RET_4CELL = 0x65998

HOOK_DEFAULT = 0x4C170
EXPECTED_DEFAULT = 0x2A1F03F9  # mov w25, wzr
RET_DEFAULT = 0x4C174


def branch_uncond(addr: int, target: int) -> int:
    offset = target - addr
    assert offset % 4 == 0 and -(1 << 27) <= offset < (1 << 27), f"Branch out of range: {hex(addr)} -> {hex(target)}"
    return 0x14000000 | ((offset >> 2) & 0x03FFFFFF)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--stock", type=Path, default=DEFAULT_STOCK)
    parser.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    args = parser.parse_args()

    original = args.stock.read_bytes()
    actual_sha = hashlib.sha256(original).hexdigest()
    assert actual_sha == STOCK_HASH, f"Stock pipelinepolicy hash mismatch: {actual_sha}"
    assert original[CAVE:CAVE_LIMIT] == bytes(CAVE_LIMIT - CAVE), "Code cave 0xC75C0..0xC8000 is not zero"
    assert struct.unpack_from("<I", original, HOOK_4CELL)[0] == EXPECTED_4CELL, "Unexpected insn at 0x65630"
    assert struct.unpack_from("<I", original, HOOK_DEFAULT)[0] == EXPECTED_DEFAULT, "Unexpected insn at 0x4c170"

    with TemporaryDirectory() as temp:
        td = Path(temp)
        obj = td / "raw10-4by3.o"
        elf = td / "raw10-4by3.elf"
        payload = td / "raw10-4by3.bin"

        subprocess.run(
            [
                str(NDK_BIN / "clang"),
                "--target=aarch64-linux-android35",
                "-c",
                "-o",
                str(obj),
                str(SRC),
            ],
            check=True,
        )
        subprocess.run(
            [
                str(NDK_BIN / "ld.lld"),
                "-Ttext",
                hex(CAVE),
                "-e",
                "stub_4cell",
                f"--defsym=ret_4cell=0x{RET_4CELL:x}",
                f"--defsym=ret_default=0x{RET_DEFAULT:x}",
                "-o",
                str(elf),
                str(obj),
            ],
            check=True,
        )
        subprocess.run(
            [str(NDK_BIN / "llvm-objcopy"), "-O", "binary", "-j", ".text", str(elf), str(payload)],
            check=True,
        )

        code = payload.read_bytes()
        cave_end = CAVE + len(code)
        assert code and len(code) % 4 == 0 and cave_end <= CAVE_LIMIT

        symbols: dict[str, int] = {}
        for line in subprocess.check_output([str(NDK_BIN / "llvm-nm"), "-n", str(elf)], text=True).splitlines():
            parts = line.split()
            if len(parts) == 3:
                symbols[parts[2]] = int(parts[0], 16)

        target_4cell = symbols["stub_4cell"]
        target_default = symbols["stub_default"]
        assert CAVE <= target_4cell < cave_end
        assert CAVE <= target_default < cave_end

        patched = bytearray(original)
        struct.pack_into("<I", patched, HOOK_4CELL, branch_uncond(HOOK_4CELL, target_4cell))
        struct.pack_into("<I", patched, HOOK_DEFAULT, branch_uncond(HOOK_DEFAULT, target_default))
        patched[CAVE:cave_end] = code

        phoff = struct.unpack_from("<Q", original, 32)[0]
        phentsize, phnum = struct.unpack_from("<HH", original, 54)
        exec_phs = []
        for i in range(phnum):
            at = phoff + i * phentsize
            p_type, p_flags, p_offset, p_vaddr, _, p_filesz, p_memsz, _ = struct.unpack_from(
                "<IIQQQQQQ", original, at
            )
            if p_type == 1 and (p_flags & 1):
                assert (p_offset, p_vaddr, p_filesz, p_memsz) == (
                    EXEC_START,
                    EXEC_START,
                    CAVE - EXEC_START,
                    CAVE - EXEC_START,
                )
                exec_phs.append(at)
        assert len(exec_phs) == 1
        ph = exec_phs[0]
        new_size = cave_end - EXEC_START
        struct.pack_into("<QQ", patched, ph + 32, new_size, new_size)

        permitted = (
            set(range(CAVE, cave_end))
            | set(range(ph + 32, ph + 48))
            | set(range(HOOK_4CELL, HOOK_4CELL + 4))
            | set(range(HOOK_DEFAULT, HOOK_DEFAULT + 4))
        )
        assert len(patched) == len(original)
        assert all(i in permitted for i, (a, b) in enumerate(zip(original, patched)) if a != b)

        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_bytes(patched)
        sha = hashlib.sha256(patched).hexdigest()
        print(f"PP_PAYLOAD_SIZE={len(code)} CAVE_END={hex(cave_end)} FREE_BYTES={CAVE_LIMIT - cave_end}")
        print(f"STUB_4CELL={hex(target_4cell)} STUB_DEFAULT={hex(target_default)}")
        print(f"PP_FINAL_SHA256={sha}")


if __name__ == "__main__":
    main()
