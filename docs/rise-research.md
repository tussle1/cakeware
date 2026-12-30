# Rise Client research notes (for the Roblox BedWars port)

Sources pulled 2026-12-29. Everything marked [VERIFIED] was actually fetched/read
this session; [LIKELY] is inference from screenshots/code; nothing here is guessed
as fact.

## What Rise is [VERIFIED]

- Rise is a Minecraft hacked client (1.8.9 to 26.2). Features page:
  <https://riseclient.com/features> — "181 modules".
- Official breakdown on that page: Combat 48, Movement 42, Render 48,
  Utility 43, plus a Ghost (legit) set (Aim Assist, Trigger Bot, clickers,
  Hit Select, W-Tap, Reach...) and ClickGUI/Interface modules.
- Signature features used as the port spec:
  - Kill Aura: Switch/Single/Multiple targeting, FOV, reaction time, rotation
    speed, silent rotations, ray tracing, Hit Select.
  - Velocity: knockback reduction with multiple modes.
  - Scaffold: bridges under you, presets (Legit Telly, Grim, Watchdog...).
  - Bedwars-specific: Breaker (breaks beds around you), Bed Plates (weakest
    block covering a bed), Bedwars Utils, Auto GG. [VERIFIED on features page]
  - ESP family: 2D ESP, 3D ESP, Shader ESP, Block ESP, Item ESP, Pearl ESP,
    Tracers, Indicators, Name Tags, Target Info.
  - Interface: arraylist of enabled modules, Scoreboard, Hotbar, Key Strokes,
    FPS / CPS / BPS counters, Session Stats, Tab GUI.
  - ClickGUI: search everything (type `.` in chat), 38 themes, configs per
    server, friends list, units on settings (degrees, ms, blocks, ticks...).
  - Every module/setting one search away; modules toggle on click, settings
    expand from the same card. [VERIFIED homepage text]
  - Self Destruct + Streamer Mode are real Rise modules. [VERIFIED features page]

## What it looks like [VERIFIED via screenshots viewed this session]

Modern Rise ClickGUI (3 screenshots viewed, saved under `docs/rise-images/` as
`rise-old-column-clickgui.jpg`, `rise-modern-killaura.png`,
`rise-modern-render.webp`; two more search hits kept alongside):

1. Centered dark window (~720x460) over a blurred game view. Left sidebar:
   big "Rise" wordmark + version, nav list (Combat, Movement, Player, Render,
   Exploit, Ghost, Calls, Themes, Language, gear/Configs, Statistics).
   Selected nav item gets a solid accent block behind it (bright blue in the
   "Deep Blue Rise" theme screenshot).
2. Content: category title at top ("Render"), a pill search box at top-right
   ("kill" typed in one shot). Module rows are dark rounded cards, one per
   module: name on the left in theme-accent blue when enabled (grey when off),
   a pill toggle switch on the right edge. Expanding a module shows its
   settings inline under the name (sliders with a small round knob on a thin
   track + numeric value with unit, dropdowns showing current value like
   "Mode: Dropdown", "Theme: Deep Blue Rise", "Scale: 0.85", color circles).
3. Kill Aura shot: settings like Attack Mode, Switch Delay, Range, CPS
   (10-19), Rotation speed, with small blue slider knobs; Target HUD floats
   beside the GUI; arraylist runs down the top-right edge; chat box is a
   dark blurred rounded panel bottom-left.
4. Old-school Rise (9minecraft screenshot) is column panels per category with
   blue highlight rows — the modern centered window is the target look, since
   every current riseclient.com asset uses it.

Official feature images (from riseclient.com/features, [VERIFIED URLs]):
- <https://riseclient.com/assets/features/rise-client-kill-aura.webp>
- <https://riseclient.com/assets/features/rise-client-speed.webp>
- <https://riseclient.com/assets/features/rise-client-esp.webp>
- <https://riseclient.com/assets/features/rise-client-inventory-manager.webp>
- <https://riseclient.com/assets/features/rise-client-aim-assist.webp>
- <https://riseclient.com/assets/features/rise-client-clickgui.webp>

Videos found [search-verified, third-party showcases, not official]:
- <https://www.youtube.com/watch?v=0fqN1OoXAtk> "[NEW] Rise Client - The Best
  Free Minecraft Hacked Client for Java in 2026!"
- <https://www.youtube.com/watch?v=6j0GsB2SCIg> "Rise Client ... V2"
- riseclient.com homepage mentions a YouTube tour; the direct URL did not
  extract from the page fetch, so it is not linked as fact here. [GUESS-free gap]

Themes named in sources [VERIFIED]: "Deep Blue Rise" (screenshot settings),
"Orchid Aqua" (old GUI screenshot), "Blend" (homepage theme page shot).
Rise claims 38 themes total; the port ships 38 palettes, those three by name
plus 35 generated accent variants.

## Port decisions (Roblox BedWars, PlaceId 6872274481)

Rise is Java/Minecraft. A literal port is impossible; the mapping used here:

| Rise (Minecraft) | This port | Status |
|---|---|---|
| ClickGUI window, sidebar, search, cards, toggles, inline settings, themes page, configs, friends | `rise-bedwars.lua` GUI + `src/guis/rise.lua` bridge | Native, near-identical layout |
| Kill Aura / Silent Aura / Aim Assist / Trigger Bot / Clickers / W-Tap / Hit Select / Back Track / Keep Range / Criticals / Reach / Velocity | Native modules in section 03, plus every cakeware equivalent in bridge mode | Native (Roblox camera/swing) + cakeware |
| Speed / Sprint / Fly / No Fall / Step / Long Jump / No Slow / Anti Void / Phase / Target Strafe / Timer | Native movement module set | Native (WalkSpeed/CFrame/HipHeight client-side) |
| Scaffold (Telly/Grim/Watchdog presets) | Native Scaffold only where BedWars BlockPlacer path resolves; cakeware Scaffold in bridge mode is the full one | Native best-effort + cakeware full |
| 2D ESP / Name Tags / Tracers / Indicators / Full Bright / Ambience / Zoom / Free Cam / Camera Clip / Item ESP / Bed ESP / Storage ESP / Chams / Crosshair / Bed Plates | Native render set (Highlight + BillboardGui + Beam + Gui arrows) | Native |
| Interface: Arraylist, Target HUD, Keystrokes, FPS/CPS/BPS/Ping, Session Stats, Watermark, Tab GUI | Native HUD | Native |
| Breaker / Bed Plates / Auto GG / Auto Tool / Inventory Manager / Anti AFK / Auto Eat / Auto Respawn / Staff Detector / Self Destruct | Native utility set | Native (best-effort where BedWars uses custom GUIs) |
| Crystal Aura, Elytra Flight, Auto Mace, Anchor Macro, boat/world MC-only modules | No Roblox equivalent | Documented N/A (listed here so the gap is visible, not hidden) |
| `.` chat commands, `.toggle/.bind/.config/.theme` | Native command parser + best-effort chat hook | Native |

Two runtimes, one look:
1. `rise-bedwars.lua` (root) — standalone, paste/loadstring in an executor in
   BedWars. No cakeware dependency. Built from `src/rise/sections/*.lua` by
   `tools/build_rise.py`.
2. Cakeware bridge (`src/guis/rise.lua`) — set `cakeware/profiles/gui.txt` to
   `rise`; the Rise window then drives the real cakeware module registry
   (`Module:Toggle()`, `Module.Options` sliders/dropdowns/colors/binds), so
   the full 52k-line BedWars module set (Scaffold, KillAura, ESP...) gets the
   Rise face instead of the cakeware windows.

## Cakeware seams used [VERIFIED in repo]

- `cakeware.Modules` / `cakeware.Legit.Modules`, `Module.Enabled`,
  `Module:Toggle()` (src/guis/new.lua, Module component).
- Option components expose `Enabled/Toggle`, `Min/Max/Value/SetValue`,
  `List`, `Hue/Sat/Value/Opacity/SetValue`, `Keys`, TwoSlider
  `ValueMin/ValueMax` (src/guis/new.lua Components.*).
- GUI toggle goes through `cakeware.GUIBind.Triggered` (RightShift default);
  bridge mode hooks that same signal by patching the one handler to consult
  `cakeware.RiseToggle` when `cakeware.RiseMode` is on.
- BedWars placement: `BlockPlacer.new(ClientBlockEngine, item)`,
  `placer.blockType = item`, `placer:placeBlock(BlockEngine:getBlockPosition(pos))`
  (src/games/6872274481.lua `bedwars.placeBlock`).
- BedWars knockback lives in `TS.damage.knockback-util` attributes
  `ConstantManager_kbDirectionStrength/kbUpwardStrength`; cakeware Velocity
  writes those. The standalone Velocity instead attenuates the character's
  AssemblyLinearVelocity, which needs no game internals.
