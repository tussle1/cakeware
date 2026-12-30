# src/rise — standalone Rise-for-BedWars sources

`rise-bedwars.lua` at the repo root is the runnable single file. It is built
from the numbered fragments in `sections/` (one Luau/Lua chunk when joined):

- `01_header_utils.lua` — services, helpers, config storage, 38 themes
- `02_registry.lua` — 54 module definitions + settings specs
- `03_features_core.lua` — targeting, swinging, combat/movement features
- `04_features_render_utility.lua` — ESP/visuals, world scan, lighting, cameras
- `05_features_utility.lua` — Scaffold (BedWars placer), tools, utility modules
- `06_gui_window.lua` — ClickGUI cards, sliders, switches, setting rows
- `07_gui_pages.lua` — window/sidebar, themes/configs/friends/settings pages
- `08_hud.lua` — arraylist, watermark, counters, keystrokes, TabGUI, notifications
- `09_main.lua` — bootstrap, config save/load, `.` commands, binds, loops, script API

Edit a section, then rebuild: `python3 tools/build_rise.py`.
Verify: `python3 tests/test_rise.py` (needs `pip install lupa`).

The cakeware bridge lives at `src/guis/rise.lua` (gui.txt = "rise").
