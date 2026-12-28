#!/usr/bin/env python3
"""Prove `cakeware-full.lua` actually installs its files.

Runs the shipped bundle against the Roblox stub (`tools/gui-harness/roblox-stub.lua`)
and checks every file it writes back against `src/` — same bytes, same names. This
is the test that catches a bundle that silently returns before installing anything.

    python3 tools/pack/verify.py
    LUAU=/path/to/luau python3 tools/pack/verify.py
"""
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
BUNDLE = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "cakeware-full.lua"
SRC = ROOT / "src"
STUB = ROOT / "tools" / "gui-harness" / "roblox-stub.lua"
INSTALLED = 'print("[cakeware] " .. Installed .. " files ready")'

REPORTER = '''
local Report = {}
for Path, Content in FS do
    if Path:sub(1, 9) == "cakeware/" then
        local Sum = 0
        for Index = 1, #Content do
            Sum = (Sum + Content:byte(Index)) % 4294967296
        end
        table.insert(Report, string.format("FILE\\t%s\\t%d\\t%d", Path:sub(10), #Content, Sum))
    end
end
table.sort(Report)
print(table.concat(Report, "\\n"))
print("DONE")
'''


def luau_binary() -> str:
    for candidate in (os.environ.get("LUAU"), shutil.which("luau"), "/tmp/luau-src/luau"):
        if candidate and pathlib.Path(candidate).exists():
            return candidate
    sys.exit("no luau CLI found; build one: git clone https://github.com/luau-lang/luau && make -C luau luau")


def checksum(data: bytes) -> int:
    return sum(data) % 4294967296


def main() -> int:
    bundle = BUNDLE.read_text()
    if INSTALLED not in bundle:
        sys.exit("bundle no longer prints its installed count; update verify.py")

    # keep everything up to the postlude: prelude + helpers + payload + manifest + install
    head = bundle[: bundle.index(INSTALLED) + len(INSTALLED)]
    script = STUB.read_text() + "\n" + head + "\n" + REPORTER

    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as handle:
        handle.write(script)
        path = handle.name

    try:
        result = subprocess.run([luau_binary(), path], capture_output=True, text=True, timeout=900)
    finally:
        os.unlink(path)

    output = result.stdout + result.stderr
    ready = re.search(r"\[cakeware\] (\d+) files ready", output)
    if not ready:
        print(output.strip())
        sys.exit("FAIL: the bundle never reported its files ready — it bailed before installing")
    print(f"[pass] bundle installed {ready.group(1)} files")

    reported = {}
    for line in output.splitlines():
        if line.startswith("FILE\t"):
            _, rel, size, total = line.split("\t")
            reported[rel] = (int(size), int(total))

    expected = {
        path.relative_to(SRC).as_posix(): (len(path.read_bytes()), checksum(path.read_bytes()))
        for path in SRC.rglob("*")
        if path.is_file()
    }

    missing = sorted(set(expected) - set(reported))
    extra = sorted(set(reported) - set(expected))
    wrong = sorted(name for name in set(expected) & set(reported) if expected[name] != reported[name])

    for label, items in (("missing", missing), ("unexpected", extra), ("wrong bytes", wrong)):
        for name in items[:5]:
            print(f"[FAIL] {label}: {name}  src={expected.get(name)} bundle={reported.get(name)}")
    if missing or extra or wrong:
        sys.exit(f"FAIL: {len(missing)} missing, {len(extra)} extra, {len(wrong)} wrong")

    print(f"[pass] all {len(expected)} files byte-identical to src/")
    print("BUNDLE VERIFIED")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
