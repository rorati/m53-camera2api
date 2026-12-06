"""Aplica os ganchos 3A a uma cópia verificada do firmware M536BXXSFGZE2."""
import argparse
from hashlib import sha256
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryDirectory

STOCK_SHA = "d35bafb8c6fcf61ddb10554e91694b7cfcbc42adac6a9e88a1afe6c9843494af"
CODE = 0x39B10
CODE_LIMIT = 0x3A000
HOOKS = {
    0x175F0: (0xD10403FF, "reset_session", 0x14000000),
    0x23EB8: (0x52800069, "use_requested_duration", 0x14000000),
    0x266AC: (0x94004AB9, "align_capture_result", 0x94000000),
}
SYMBOLS = {
    "continue_config": 0x175F4,
    "continue_parse": 0x23EBC,
    "entry_for": 0x39150,
    "destroy_entry": 0x39180,
    "assign_metadata": 0x39190,
    "entry_count": 0x394A0,
    "update_metadata": 0x39590,
    "update_got": 0x3ADE8,
    "phase_state": 0x3D148,
}


def patch(stock, source, output, tools):
    original = stock.read_bytes()
    if sha256(original).hexdigest() != STOCK_SHA:
        raise ValueError("A biblioteca 3A não corresponde ao firmware.")
    with TemporaryDirectory() as name:
        temp = Path(name)
        obj, elf, raw = (temp / name for name in ("frame.o", "frame.elf", "frame.bin"))
        definitions = [f"--defsym={key}=0x{value:x}" for key, value in SYMBOLS.items()]
        subprocess.run([tools + "as", "-I", Path(__file__).resolve().parent,
                        "-o", obj, source], check=True)
        subprocess.run([tools + "ld", "-Ttext", hex(CODE), "-e", "use_requested_duration",
                        *definitions, "-o", elf, obj], check=True)
        subprocess.run([tools + "objcopy", "-O", "binary", "-j", ".text", elf, raw], check=True)
        code = raw.read_bytes()
        labels = {}
        for line in subprocess.check_output([tools + "nm", "-n", elf], text=True).splitlines():
            addr, _, name = line.split()
            labels[name] = int(addr, 16)

    end = CODE + len(code)
    assert code and end <= CODE_LIMIT and original[CODE:end] == bytes(len(code))
    payload = bytearray(original)
    assert struct.unpack_from("<QQ", original, 0xD0) == (CODE - 0x12000,) * 2
    assert struct.unpack_from("<Q", original, 0x148)[0] == 0x1144
    struct.pack_into("<QQ", payload, 0xD0, *((end - 0x12000,) * 2))
    struct.pack_into("<Q", payload, 0x148, 0x1958)
    payload[CODE:end] = code
    for pc, (expected, label, opcode) in HOOKS.items():
        assert struct.unpack_from("<I", original, pc)[0] == expected
        target = labels[label]
        assert CODE <= target < end and (target - pc) % 4 == 0
        struct.pack_into("<I", payload, pc, opcode | (((target - pc) // 4) & 0x03FFFFFF))
    output.write_bytes(payload)
    print(sha256(payload).hexdigest(), output)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stock", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--source", type=Path, default=Path(__file__).with_name("frame-duration.S"))
    parser.add_argument("--toolchain-prefix", default="aarch64-linux-gnu-")
    args = parser.parse_args()
    patch(args.stock, args.source, args.output, args.toolchain_prefix)
