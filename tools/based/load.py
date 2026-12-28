#!/usr/bin/env python3
"""Headless proof that the vendored BasedHub UI core loads and can build UI.

Runs `src/based/hub.lua` against the Roblox stub, then opens a page, a section and
a toggle through its public API. No Roblox client needed.

    python3 tools/based/load.py
"""
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
STUB = ROOT / "tools" / "gui-harness" / "roblox-stub.lua"
HUB = ROOT / "src" / "based" / "hub.lua"

PROBE = '''
local function report(label, ok)
    print(string.format("[%s] %s", ok and "pass" or "FAIL", label))
    return ok
end

local good = true
for _, name in ipairs({"Theme", "UI", "Motion", "Assets", "Config", "Controls", "Window"}) do
    good = report("namespace B." .. name, B[name] ~= nil) and good
end

local page = B.Window.page({ id = "probe", title = "Probe", icon = "circle" })
good = report("window page", page ~= nil and page.id == "probe") and good

local section = page:section({ title = "aim" })
good = report("page section", section ~= nil) and good

local toggle = section:toggle({ id = "probe_toggle", label = "aim assist", default = false })
good = report("section toggle", toggle ~= nil) and good

for _, kind in ipairs({"slider", "dropdown", "color", "keybind", "button", "input"}) do
    local ok = pcall(function() return section[kind](section, { id = "probe_" .. kind, label = kind, min = 0, max = 10, default = 1, options = {"a", "b"} }) end)
    good = report("section " .. kind, ok) and good
end

if not good then error("the vendored hub did not build the way it should", 0) end
print("BASED UI CORE OK")
'''


def luau_binary() -> str:
    for candidate in (os.environ.get("LUAU"), shutil.which("luau"), "/tmp/luau-src/luau"):
        if candidate and pathlib.Path(candidate).exists():
            return candidate
    sys.exit("no luau CLI found; build one: git clone https://github.com/luau-lang/luau && make -C luau luau")


def main() -> int:
    # the Luau CLI keeps _G readonly; executors do not, so hand the hub a real table
    shim = "\nlocal BASED_GENV = {}\ngetgenv = function() return BASED_GENV end\n"
    script = STUB.read_text() + shim + HUB.read_text() + PROBE

    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as handle:
        handle.write(script)
        path = handle.name
    try:
        result = subprocess.run([luau_binary(), path], capture_output=True, text=True, timeout=600)
    finally:
        os.unlink(path)

    sys.stdout.write(result.stdout)
    sys.stderr.write(result.stderr)
    return result.returncode


if __name__ == "__main__":
    raise SystemExit(main())
