# cakeware

<img src="src/assets/new/cakeware.png" width="88" alt="cakeware logo">

this is my fork of a roblox script for bedwars and a few other games

if u wanna change something start in [src](src)

- [scripts for each game](src/games)
- [the main menu](src/guis/new.lua)
- [icons and fonts](src/assets/new)
- [saved settings](src/profiles)

[game select](GameSelect) is where u pick what to play

[default-cakeware](default-cakeware) is another copy with its own settings

`cakeware-full.lua` has the code and icons in one file

the old download links are gone so `cakeware-cracked-loader.lua` is off

## Rise for Roblox BedWars

A Rise-client remake for BedWars, two ways to run it:

- **Standalone:** run `rise-bedwars.lua` (repo root) in your executor in
  BedWars. Self-contained: Rise ClickGUI (RightShift), 54 native modules,
  HUD (arraylist, target HUD, keystrokes, counters, TabGUI), 38 themes,
  configs in `rise/config-<name>.json`, friends, and `.` chat commands
  (`.help`, `.toggle`, `.bind`, `.theme`, `.config`, `.friend`).
  Build it from `src/rise/sections/*.lua` with `python3 tools/build_rise.py`
  after editing a section; `tests/test_rise.py` verifies the built file
  matches the sections and drives it under a mocked Roblox runtime.
- **Cakeware bridge:** set `cakeware/profiles/gui.txt` to `rise` and the
  normal cakeware loader opens the Rise window instead of the cakeware
  windows, driving every real cakeware BedWars module (`src/guis/rise.lua`).
  The bridge Settings page switches back to the legacy GUI any time.

Research behind the port (Rise's module list, ClickGUI layout, themes,
screenshots and videos): [docs/rise-research.md](docs/rise-research.md),
images in [docs/rise-images](docs/rise-images).
