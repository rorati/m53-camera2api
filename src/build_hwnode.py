#!/usr/bin/env python3
"""Aplica o patch in-place de 16 bytes em libmtkcam_hwnode.so (P1NodeImp::releaseAction) para YUV_REPROCESSING."""
import argparse
import hashlib
from pathlib import Path

EXPECTED_SRC_SHA = "c9c3446cbfd8afd80a56913aeb601a753723d86ecccfc26016ffe3fb50fa461f"
EXPECTED_DST_SHA = "4db95c5ba3fca264555c9a38f25ebe52b11e954542eeaace069572c3905a0aea"
PATCH_OFFSET = 0x11A724
ORIG_BYTES = bytes.fromhex("3f190071600000543f210071c1e1ff54")
PATCH_BYTES = bytes.fromhex("3f1d00716100005409414cb9c9e1ff34")


def patch(stock: Path, output: Path) -> str:
    data = bytearray(stock.read_bytes())
    src_sha = hashlib.sha256(data).hexdigest()
    if src_sha != EXPECTED_SRC_SHA:
        raise ValueError(f"Stock hwnode SHA-256 divergente: {src_sha} != {EXPECTED_SRC_SHA}")

    actual = bytes(data[PATCH_OFFSET : PATCH_OFFSET + len(ORIG_BYTES)])
    if actual != ORIG_BYTES:
        raise ValueError(f"Bytes inesperados em {hex(PATCH_OFFSET)}: {actual.hex()} != {ORIG_BYTES.hex()}")

    data[PATCH_OFFSET : PATCH_OFFSET + len(PATCH_BYTES)] = PATCH_BYTES
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_bytes(data)

    dst_sha = hashlib.sha256(data).hexdigest()
    if dst_sha != EXPECTED_DST_SHA:
        raise ValueError(f"Patched hwnode SHA-256 divergente: {dst_sha} != {EXPECTED_DST_SHA}")
    print(f"SRC_SHA={src_sha}")
    print(f"DST_SHA={dst_sha}")
    print(f"SIZE={len(data)}")
    return dst_sha


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stock", type=Path, help="libmtkcam_hwnode.so stock de M536BXXSFGZE2")
    parser.add_argument("output", type=Path, help="Caminho de saida para hwnode.so")
    args = parser.parse_args()
    patch(args.stock, args.output)


if __name__ == "__main__":
    main()
