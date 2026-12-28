#!/usr/bin/env python3
"""Rebuild `cakeware-full.lua` from `src/`.

Every file under `src/` is LZ4-compressed (high compression) and stored as one
base64 blob with a small manifest. The bundle inflates a file only when it has
to write it, so a normal launch reads no payload at all.

    python3 tools/pack/bundle.py            # rebuild
    python3 tools/pack/bundle.py --check    # verify the committed bundle is current

Needs `pip install lz4` (used at build time only — the shipped file has its own
decoder in `tools/pack/lz4.lua`, which is inlined below).
"""
import base64
import pathlib
import re
import sys

try:
    import lz4.block
except ImportError:
    sys.exit("build-time dependency missing: pip install lz4")

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / "src"
BUNDLE = ROOT / "cakeware-full.lua"
PACK = ROOT / "tools" / "pack"
DECODER = PACK / "lz4.lua"

PREFIX = 32  # bytes compared head/tail to skip re-writing unchanged files


def lua_string(data: bytes) -> str:
    """Escape bytes into a double-quoted Lua string literal."""
    out = []
    for byte in data:
        if 32 <= byte <= 126 and byte not in (34, 92):
            out.append(chr(byte))
        else:
            out.append("\\%03d" % byte)
    return '"' + "".join(out) + '"'


def collect():
    files = []
    for path in sorted(p for p in SRC.rglob("*") if p.is_file()):
        rel = path.relative_to(SRC).as_posix()
        raw = path.read_bytes()
        packed = lz4.block.compress(raw, mode="high_compression", compression=12, store_size=False)
        files.append((rel, raw, packed))
    return files


def build(files) -> str:
    head = (PACK / "prelude.lua").read_text()
    helpers = (PACK / "helpers.lua").read_text()
    tail = (PACK / "postlude.lua").read_text()

    offsets = []
    blob = b""
    for rel, raw, packed in files:
        offsets.append((rel, len(blob) + 1, len(packed), len(raw), raw[:PREFIX], raw[-PREFIX:]))
        blob += packed

    payload = base64.b64encode(blob).decode()
    # base64 folded onto short lines so no editor chokes on a single 4 MB line
    payload_lines = [payload[i:i + 4096] for i in range(0, len(payload), 4096)]
    payload_lua = ",\n\t".join(lua_string(line.encode()) for line in payload_lines)

    manifest = ["local Files = {"]
    for rel, offset, length, size, first, last in offsets:
        manifest.append(
            "\t{" + lua_string(rel.encode()) + f", {offset}, {length}, {size}, "
            + lua_string(first) + ", " + lua_string(last) + "},"
        )
    manifest.append("}")
    manifest = "\n".join(manifest)

    payload_block = "local Payload = table.concat({\n\t" + payload_lua + "\n})\n"
    manifest_block = manifest + "\n"
    install_block = (PACK / "install.lua").read_text()
    body = "\n" + payload_block + "\n" + manifest_block + "\n" + install_block + "\n"

    # every piece is counted, so a runaway bundle can never ship silently
    for name, piece in (
        ("prelude", head),
        ("helpers", helpers),
        ("decoder", DECODER.read_text()),
        ("payload", payload_block),
        ("manifest", manifest_block),
        ("install", install_block),
        ("postlude", tail),
    ):
        if len(piece) > 4_600_000:
            raise SystemExit(f"{name} section is {len(piece) / 1e6:.2f} MB, expected it to be small")

    return head + helpers + "\n" + DECODER.read_text() + body + tail


def main() -> int:
    files = collect()
    text = build(files)
    size = len(text.encode())
    if "--check" in sys.argv:
        current = BUNDLE.read_text()
        print(("up to date" if current == text else "STALE: run python3 tools/pack/bundle.py")
              + f" ({size / 1e6:.2f} MB)")
        return 0 if current == text else 1
    BUNDLE.write_text(text)
    raw = sum(len(f[1]) for f in files)
    packed = len(base64.b64encode(b"".join(f[2] for f in files)))
    print(f"{len(files)} files, {raw / 1e6:.2f} MB raw -> {packed / 1e6:.2f} MB payload")
    print(f"{BUNDLE.name}: {size / 1e6:.2f} MB ({'ok' if size <= 5_000_000 else 'OVER 5 MB'})")
    return 0 if size <= 5_000_000 else 1


if __name__ == "__main__":
    raise SystemExit(main())
