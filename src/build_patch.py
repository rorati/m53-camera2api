"""Patch experimental do metastore M536BXXSFGZE2, sem alterar o nível Camera2."""
import hashlib
import struct
import subprocess
import sys
from pathlib import Path

STOCK_HASH = "52913e8ba9e59449f374fa19c042bd044a1f22fbaa7dcb98a54f3766f94678f1"
EXEC_START = 0x29000
CAVE = 0xB47B0
CAVE_LIMIT = 0xB5000
UPDATE_PLT = 0xB3E50
HOOKS = {
    0x6A964: "add_raw_capability",  # update(availableCapabilities)
    0x6B3D0: "add_raw_stream",      # update(stream configuration candidates)
}


def branch_link(address, target):
    offset = target - address
    assert offset % 4 == 0 and -(1 << 27) <= offset < (1 << 27)
    return 0x94000000 | ((offset >> 2) & 0x03FFFFFF)


def main(stock, payload, payload_elf, nm, output, hooks=None):
    original = stock.read_bytes()
    assert hashlib.sha256(original).hexdigest() == STOCK_HASH, "Biblioteca original diferente"
    patched = bytearray(original)
    code = payload.read_bytes()
    assert code and not len(code) % 4 and CAVE + len(code) <= CAVE_LIMIT
    assert original[CAVE:CAVE_LIMIT] == bytes(CAVE_LIMIT - CAVE)
    assert original[:7] == b"\x7fELF\x02\x01\x01" and struct.unpack_from("<H", original, 18)[0] == 183

    symbols = {}
    for line in subprocess.check_output([nm, "-n", str(payload_elf)], text=True).splitlines():
        addr, _, label = line.split()
        symbols[label] = int(addr, 16)
    cave_end = CAVE + len(code)
    if hooks is None:
        hooks = {call: (name, UPDATE_PLT) for call, name in HOOKS.items()}
    for call, (name, original_target) in hooks.items():
        expected = branch_link(call, original_target)
        assert struct.unpack_from("<I", original, call)[0] == expected
        assert CAVE <= symbols[name] < cave_end
        struct.pack_into("<I", patched, call, branch_link(call, symbols[name]))

    phbase = struct.unpack_from("<Q", original, 32)[0]
    phsize, count = struct.unpack_from("<HH", original, 54)
    assert phsize == 56
    executable = []
    for index in range(count):
        at = phbase + phsize * index
        kind, flags, offset, vaddr, _, filesz, memsz, align = struct.unpack_from("<IIQQQQQQ", original, at)
        if kind == 1 and flags & 1:
            assert (offset, vaddr, filesz, memsz, align) == (
                EXEC_START, EXEC_START, CAVE - EXEC_START, CAVE - EXEC_START, 0x1000
            )
            executable.append(at)
        elif kind == 1:
            assert offset + filesz <= EXEC_START or offset >= CAVE_LIMIT
    assert len(executable) == 1
    ph = executable[0]
    size = cave_end - EXEC_START
    struct.pack_into("<QQ", patched, ph + 32, size, size)
    patched[CAVE:cave_end] = code

    permitted = set(range(CAVE, cave_end)) | set(range(ph + 32, ph + 48))
    for call in hooks:
        permitted.update(range(call, call + 4))
    assert len(patched) == len(original)
    assert all(i in permitted for i, (a, b) in enumerate(zip(original, patched)) if a != b)
    output.write_bytes(patched)
    print(hashlib.sha256(patched).hexdigest(), output)


if __name__ == "__main__":
    stock, payload, payload_elf, nm, output = sys.argv[1:]
    main(Path(stock), Path(payload), Path(payload_elf), nm, Path(output))
