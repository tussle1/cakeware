#!/usr/bin/env python3
"""Refresh the GUI inside `cakeware-full.lua`.

`cakeware-full.lua` embeds every src file as a base64 string. This rewrites the
`["guis/new.lua"]` entry from `src/guis/new.lua` so the single-file build ships
the same menu as the folder build.

    python3 tools/bundle_gui.py
"""
import base64
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
BUNDLE = ROOT / "cakeware-full.lua"
ENTRY = re.compile(r'^\t\["guis/new\.lua"\] = "[^"]*",$', re.M)


def main() -> int:
    source = (ROOT / "src" / "guis" / "new.lua").read_bytes()
    payload = base64.b64encode(source).decode()
    text = BUNDLE.read_text()

    if len(ENTRY.findall(text)) != 1:
        sys.exit("expected exactly one `[\"guis/new.lua\"]` entry in cakeware-full.lua")

    text = ENTRY.sub(lambda _: '\t["guis/new.lua"] = "' + payload + '",', text, count=1)
    BUNDLE.write_text(text)

    # round-trip it, so a broken paste can't ship
    stored = re.search(r'^\t\["guis/new\.lua"\] = "([^"]*)",$', BUNDLE.read_text(), re.M).group(1)
    if base64.b64decode(stored) != source:
        sys.exit("round-trip check failed; cakeware-full.lua not updated")

    print(f"cakeware-full.lua: guis/new.lua refreshed ({len(source)} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
