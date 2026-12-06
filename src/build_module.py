#!/usr/bin/env python3
"""Empacota o modulo KernelSU M53 Camera Unlocker 2.0.0 (LEVEL_3 em todas as 6 lentes fisicas)."""
import argparse
from hashlib import sha256
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
RUNTIME = (
    "module.prop",
    "common.sh",
    "customize.sh",
    "service.sh",
    "uninstall.sh",
    "README.md",
    "skip_mount",
    "aux-packages.conf",
)
PAYLOADS = (
    (
        "libcam.hal3a.v3.so",
        "frame-hal.so",
        "71eefe64b3fd67d93d9eadf0032b65c653eca135b7e59f0630249b13ba86482b",
    ),
    (
        "libmtkcam_metastore.so",
        "metastore.so",
        "3fb7a2a47ddf2ed3351cc8aa5e211aa8445299ac2e145924c38fb1a6571ef3ce",
    ),
    (
        "libmtkcam_hwnode.so",
        "hwnode.so",
        "4db95c5ba3fca264555c9a38f25ebe52b11e954542eeaace069572c3905a0aea",
    ),
    (
        "aux-policy.jar",
        "aux-policy.jar",
        "1c131117638f6b17d23e30f094188bca1e3e9881aa969f875ecc2678d5ce8942",
    ),
)


def add_file(bundle: ZipFile, name: str, data: bytes) -> None:
    entry = ZipInfo(name)
    entry.create_system = 3
    entry.compress_type = ZIP_DEFLATED
    mode = 0o100755 if name in {"service.sh", "uninstall.sh"} else 0o100644
    entry.external_attr = mode << 16
    bundle.writestr(entry, data)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("payload_dir", type=Path, help="Diretorio com frame-hal.so, metastore.so, hwnode.so e aux-policy.jar")
    parser.add_argument("destination", type=Path, help="ZIP de saida (ex.: release/M53-Camera-Unlocker-2.0.0.zip)")
    parser.add_argument("--force", action="store_true", help="Sobrescreve o ZIP se ja existir")
    args = parser.parse_args()

    contents = {name: (ROOT / name).read_bytes() for name in RUNTIME}
    for name, original_name, expected in PAYLOADS:
        data = (args.payload_dir / original_name).read_bytes()
        actual = sha256(data).hexdigest()
        if actual != expected:
            parser.error(f"{original_name} difere do hash esperado ({actual} != {expected})")
        contents[f"files/{name}"] = data

    args.destination.parent.mkdir(parents=True, exist_ok=True)
    mode = "w" if args.force else "x"
    with ZipFile(args.destination, mode) as bundle:
        for name, data in contents.items():
            add_file(bundle, name, data)

    with ZipFile(args.destination) as bundle:
        if bundle.testzip() or any(bundle.read(name) != data for name, data in contents.items()):
            raise ValueError("O ZIP falhou na verificacao de conteudo.")

    zip_sha = sha256(args.destination.read_bytes()).hexdigest()
    print(f"ZIP_SHA256={zip_sha}")
    print(args.destination)


if __name__ == "__main__":
    main()
