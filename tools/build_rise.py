#!/usr/bin/env python3
"""Build rise-bedwars.lua (repo root) from src/rise/sections/*.lua.

Sections are fragments of one Luau chunk: they share locals from section 01
and only become runnable once concatenated (section 09 calls Rise.Init()).
Run from anywhere:  python3 tools/build_rise.py
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SECTIONS = ROOT / "src" / "rise" / "sections"
OUT = ROOT / "rise-bedwars.lua"

HEADER = """-- Rise for Roblox BedWars (standalone build)
-- Built by tools/build_rise.py from src/rise/sections/*.lua - do not edit
-- this file directly. Press RightShift to open, .help in chat for commands.
"""

def main() -> None:
    files = sorted(SECTIONS.glob("*.lua"))
    if not files:
        raise SystemExit(f"no sections found in {SECTIONS}")
    parts = [HEADER]
    for path in files:
        body = path.read_text(encoding="utf-8")
        if "--!nocheck" in body:
            body = body.replace("--!nocheck\n", "", 1)
        parts.append(f"\n-- ===== {path.name} =====\n")
        parts.append(body.rstrip() + "\n")
    OUT.write_text("".join(parts), encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)} from {len(files)} sections ({OUT.stat().st_size} bytes)")

if __name__ == "__main__":
    main()
