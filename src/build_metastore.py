#!/usr/bin/env python3
"""Constroi libmtkcam_metastore.so do M53 Camera Unlocker 2.1.0."""
import argparse
import hashlib
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))
import build_patch

NDK_BIN = Path("/home/rorati/Android/Sdk/ndk/27.2.12479018/toolchains/llvm/prebuilt/linux-x86_64/bin")

SYMBOLS = {
    "update_entry": 0xB3E50,
    "push_i32": 0xB3E30,
    "remove_metadata": 0xB42D0,
    "push_u8": 0xB3EE0,
    "push_f32": 0xB3EF0,
    "create_entry": 0xB3E20,
    "push_i64": 0xB3F10,
    "find_entry": 0xB3EB0,
    "classify_hardware_level": 0xB4280,
    "destroy_entry": 0xB3E80,
    "item_rect": 0xB4310,
    "entry_count": 0xB4120,
    "item_u8": 0xB4160,
}

HOOKS = {
    0x7EA30: ("prepare_full", SYMBOLS["classify_hardware_level"]),
    0x83694: ("front_raw_geometry", SYMBOLS["item_rect"]),
    0x3DC50: ("jpeg_min_duration", SYMBOLS["push_i64"]),
    0x4ADFC: ("jpeg_min_duration", SYMBOLS["push_i64"]),
    0x4EEEC: ("jpeg_min_duration", SYMBOLS["push_i64"]),
    0x6ACF8: ("jpeg_min_duration", SYMBOLS["push_i64"]),
    0x6A964: ("add_raw_capability", SYMBOLS["update_entry"]),
    0x6B3D0: ("add_raw_stream", SYMBOLS["update_entry"]),
}

DURATION_PATCHES = {
    0x6B08C: ("f60b00f9", "f40b00f9"),
    0x4B184: ("f70b00f9", "f40b00f9"),
    0x4F210: ("f70b00f9", "f40b00f9"),
    0x3DF74: ("f70b00f9", "f40b00f9"),
}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stock", type=Path, help="Biblioteca stock libmtkcam_metastore.so")
    parser.add_argument("output", type=Path, help="Caminho de saida para metastore.so")
    args = parser.parse_args()

    profile_src = ROOT / "profile-v21-all.S"
    raw_src = ROOT / "metastore-raw.S"

    with TemporaryDirectory() as temp:
        staging = Path(temp)
        sources = [
            (
                profile_src,
                [
                    ("m53_regular_raw", 1),
                    ("m53_ultrawide_raw", 1),
                    ("m53_gc02m1_id", 4),
                    ("m53_both_gc02m1", 1),
                    ("m53_logical_raw", 1),
                ],
            ),
            (raw_src, [("m53_regular_raw", 1)]),
        ]
        objects = []
        for src, defs in sources:
            preamble = "".join(f".equ {k}, {v}\n" for k, v in defs)
            staged = staging / src.name
            staged.write_text(preamble + src.read_text())
            obj = staging / (src.stem + ".o")
            subprocess.run(
                [
                    str(NDK_BIN / "clang"),
                    "--target=aarch64-linux-android35",
                    "-I",
                    str(ROOT),
                    "-c",
                    "-o",
                    str(obj),
                    str(staged),
                ],
                check=True,
            )
            objects.append(obj)

        elf = staging / "v21_all.elf"
        defs = [f"--defsym={sym}=0x{addr:x}" for sym, addr in SYMBOLS.items()]
        subprocess.run(
            [
                str(NDK_BIN / "ld.lld"),
                "-Ttext",
                hex(build_patch.CAVE),
                "-e",
                "prepare_full",
                *defs,
                "-o",
                str(elf),
                *[str(o) for o in objects],
            ],
            check=True,
        )
        payload = staging / "v21_all.bin"
        subprocess.run(
            [str(NDK_BIN / "llvm-objcopy"), "-O", "binary", "-j", ".text", str(elf), str(payload)],
            check=True,
        )
        cave_end = build_patch.CAVE + payload.stat().st_size
        assert cave_end <= build_patch.CAVE_LIMIT, f"Cave overflow: {hex(cave_end)}"

        build_patch.main(args.stock, payload, elf, str(NDK_BIN / "llvm-nm"), args.output, HOOKS)

        data = bytearray(args.output.read_bytes())
        for offset, (before, after) in DURATION_PATCHES.items():
            expected, replacement = bytes.fromhex(before), bytes.fromhex(after)
            if data[offset : offset + 4] != expected:
                raise ValueError(f"Divergent YUV duration insn at {hex(offset)}")
            data[offset : offset + 4] = replacement
        args.output.write_bytes(data)
        print(f"FINAL_SHA256={hashlib.sha256(data).hexdigest()}")


if __name__ == "__main__":
    main()
