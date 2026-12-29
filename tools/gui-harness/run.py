#!/usr/bin/env python3
"""Headless smoke test for the cakeware menu.

Builds `src/guis/based.lua` against a Roblox stub (tools/gui-harness/roblox-stub.lua),
then drives it: every rail tab, module toggles, sliders, dropdowns, notifications,
settings panes. Any runtime error in the GUI fails the run.

    python3 tools/gui-harness/run.py            # needs a luau CLI on PATH or $LUAU
    LUAU=/tmp/luau-src/luau python3 tools/gui-harness/run.py

Get the CLI from https://github.com/luau-lang/luau/releases (`luau-ubuntu.zip`),
or build it: `git clone https://github.com/luau-lang/luau && cd luau && make luau`.
"""
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
HARNESS = ROOT / "tools" / "gui-harness"
GUI = ROOT / "src" / "guis" / "based.lua"
REQUIRED = "return cakeware, RunPremium"
HUB = ROOT / "src" / "based" / "hub.lua"
RUNTIME = ROOT / "src" / "libraries" / "runtime.lua"


def luau_binary() -> str:
    for candidate in (os.environ.get("LUAU"), shutil.which("luau"), "/tmp/luau-src/luau"):
        if candidate and pathlib.Path(candidate).exists():
            return candidate
    sys.exit(
        "no luau CLI found.\n"
        "  build one:  git clone https://github.com/luau-lang/luau && cd luau && make luau\n"
        "  then:       LUAU=$PWD/luau python3 tools/gui-harness/run.py"
    )


def main() -> int:
    failed = 0
    # twice: with getcustomasset, and without it (the real client has no font files
    # registered until the menu copies them, and executors on phones have none at all)
    for no_assets in (False, True):
        print(f"--- {'no custom assets' if no_assets else 'with custom assets'}")
        failed += run_once(no_assets)
    return failed


def run_once(no_assets: bool) -> int:
    source = GUI.read_text()
    if REQUIRED not in source:
        sys.exit(f"{GUI} no longer ends with `{REQUIRED}`; update run.py")

    # the stub + the gui + the checks share one chunk so they share one global env
    hub = HUB.read_text()
    runtime = RUNTIME.read_text()
    if "]==]" in hub or "]==]" in runtime or "]==]" in source:
        sys.exit("long-string delimiter clash; bump the [==[ level in run.py")
    prefix = "\nlocal GENV = {}\ngetgenv = function() return GENV end\n"
    if no_assets:
        prefix += "getcustomasset = nil\n"
    tail = (
        prefix
        + 'FS["cakeware/based/hub.lua"] = [==[\n' + hub + "\n]==]\n"
        + 'FS["cakeware/libraries/runtime.lua"] = [==[\n' + runtime + "\n]==]\n"
        "\n-- >>> gui source >>>\n"
        + source.replace(REQUIRED, "CAKEWARE_RESULT, CAKEWARE_PREMIUM = cakeware, RunPremium")
        + "\n-- <<< gui source <<<\n"
        + (HARNESS / "checks.lua").read_text()
    )
    bundle = (HARNESS / "roblox-stub.lua").read_text() + "\n" + tail

    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as handle:
        handle.write(bundle)
        path = handle.name

    print(f"harness: {os.path.getsize(path) // 1024} KB -> {path}")
    try:
        result = subprocess.run([luau_binary(), path], capture_output=True, text=True, timeout=600)
    finally:
        os.unlink(path)

    sys.stdout.write(result.stdout)
    sys.stderr.write(result.stderr)
    return result.returncode


if __name__ == "__main__":
    raise SystemExit(main())
