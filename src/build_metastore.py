#!/usr/bin/env python3
"""Constroi libmtkcam_metastore.so v2.0.0 (LEVEL_3 nas 6 lentes fisicas) sobre M536BXXSFGZE2."""
import argparse
import hashlib
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory

SRC = Path(__file__).resolve().parent
sys.path.insert(0, str(SRC))
import build_patch

DEFAULT_NDK_BIN = Path("/home/rorati/Android/Sdk/ndk/27.2.12479018/toolchains/llvm/prebuilt/linux-x86_64/bin")
EXPECTED_STOCK_SHA = "52913e8ba9e59449f374fa19c042bd044a1f22fbaa7dcb98a54f3766f94678f1"
EXPECTED_FINAL_SHA = "3fb7a2a47ddf2ed3351cc8aa5e211aa8445299ac2e145924c38fb1a6571ef3ce"

SYMBOLS = {
    "update_entry": 0xB3E50,
    "push_i32": 0xB3E30,
    "remove_metadata": 0xB42D0,
    "push_u8": 0xB3EE0,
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
    0x6B08C: ("f60b00f9", "f40b00f9"),  # S5KHM6 YUV 4000x3000
    0x4B184: ("f70b00f9", "f40b00f9"),  # IMX616 cropped YUV 2880x1980
    0x4F210: ("f70b00f9", "f40b00f9"),  # IMX616 full YUV 3264x2448
    0x3DF74: ("f70b00f9", "f40b00f9"),  # IMX355 YUV 3264x2448
}


def build(stock: Path, output: Path, ndk_bin: Path | None, toolchain_prefix: str | None) -> str:
    stock_sha = hashlib.sha256(stock.read_bytes()).hexdigest()
    if stock_sha != EXPECTED_STOCK_SHA:
        raise ValueError(f"Stock metastore SHA-256 divergente: {stock_sha} != {EXPECTED_STOCK_SHA}")

    profile_src = SRC / "profile-level3-all.S"
    raw_src = SRC / "metastore-raw.S"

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
        (
            raw_src,
            [("m53_regular_raw", 1)],
        ),
    ]

    with TemporaryDirectory() as temp:
        staging = Path(temp)
        objects = []
        for src, defs in sources:
            preamble = "".join(f".equ {k}, {v}\n" for k, v in defs)
            staged = staging / src.name
            staged.write_text(preamble + src.read_text())
            obj = staging / (src.stem + ".o")
            if toolchain_prefix:
                subprocess.run([toolchain_prefix + "as", "-I", str(SRC), "-o", str(obj), str(staged)], check=True)
            else:
                assert ndk_bin is not None
                subprocess.run(
                    [
                        str(ndk_bin / "clang"),
                        "--target=aarch64-linux-android35",
                        "-I",
                        str(SRC),
                        "-c",
                        "-o",
                        str(obj),
                        str(staged),
                    ],
                    check=True,
                )
            objects.append(obj)

        elf = staging / "metastore-level3-all.elf"
        defs = [f"--defsym={name}=0x{addr:x}" for name, addr in SYMBOLS.items()]
        ld_bin = (toolchain_prefix + "ld") if toolchain_prefix else str(ndk_bin / "ld.lld")
        objcopy_bin = (toolchain_prefix + "objcopy") if toolchain_prefix else str(ndk_bin / "llvm-objcopy")
        nm_bin = (toolchain_prefix + "nm") if toolchain_prefix else str(ndk_bin / "llvm-nm")

        subprocess.run(
            [ld_bin, "-Ttext", hex(build_patch.CAVE), "-e", "prepare_full", *defs, "-o", str(elf), *[str(o) for o in objects]],
            check=True,
        )
        payload = staging / "metastore-level3-all.bin"
        subprocess.run([objcopy_bin, "-O", "binary", "-j", ".text", str(elf), str(payload)], check=True)

        payload_size = payload.stat().st_size
        cave_end = build_patch.CAVE + payload_size
        if cave_end > build_patch.CAVE_LIMIT:
            raise ValueError(f"Cave overflow: {hex(cave_end)} > {hex(build_patch.CAVE_LIMIT)}")

        output.parent.mkdir(parents=True, exist_ok=True)
        build_patch.main(stock, payload, elf, nm_bin, output, HOOKS)

        data = bytearray(output.read_bytes())
        for offset, (before, after) in DURATION_PATCHES.items():
            expected, replacement = bytes.fromhex(before), bytes.fromhex(after)
            if data[offset : offset + 4] != expected:
                raise ValueError(f"Instrucao de duracao YUV divergente em {hex(offset)}")
            data[offset : offset + 4] = replacement
        output.write_bytes(data)

        final_sha = hashlib.sha256(data).hexdigest()
        print(f"PAYLOAD_SIZE={payload_size} CAVE_END={hex(cave_end)} FREE_BYTES={build_patch.CAVE_LIMIT - cave_end}")
        print(f"FINAL_SHA256={final_sha}")
        return final_sha


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stock", type=Path, help="libmtkcam_metastore.so stock de M536BXXSFGZE2")
    parser.add_argument("output", type=Path, help="Caminho de saida para metastore.so")
    parser.add_argument("--ndk-bin", type=Path, default=DEFAULT_NDK_BIN, help="Diretorio bin do Android NDK LLVM")
    parser.add_argument("--toolchain-prefix", default=None, help="Opcional: prefixo GNU binutils (ex.: aarch64-linux-gnu-)")
    args = parser.parse_args()
    build(args.stock, args.output, None if args.toolchain_prefix else args.ndk_bin, args.toolchain_prefix)


if __name__ == "__main__":
    main()
