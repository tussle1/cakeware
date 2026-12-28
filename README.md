# cakeware

<img src="src/assets/new/cakeware.png" width="88" alt="cakeware logo">

this is my fork of a roblox script for bedwars and a few other games

if u wanna change something start in [src](src)

- [scripts for each game](src/games)
- [the main menu](src/guis/based.lua)
- [icons and fonts](src/assets/new)
- [saved settings](src/profiles)

[game select](GameSelect) is where u pick what to play

[default-cakeware](default-cakeware) is another copy with its own settings

`cakeware-full.lua` has the code and icons in one file

the old download links are gone so `cakeware-cracked-loader.lua` is off

## the menu

[src/guis/based.lua](src/guis/based.lua) holds the whole menu: palette, chrome,
components and the module pages, in that order.

- `UIPallet` (and `CakewareColors`) carry the window, text and accent colours plus
  the tween info everything animates with.
- `Components.GUI` builds the window, `Components.GUIButton` a tab,
  `Components.Category` a page and `Components.Module` one module row.
- elements are `Components.Toggle`, `Slider`, `Dropdown`, `TextBox`, `Button`,
  `Divider` and `Bind`.
- module rows are painted by `Interface.CardText` / `Interface.FitCard` /
  `Interface.PaintCard`.

the API games call (`CreateModule`, `CreateToggle`, `CreateSlider`,
`CreateDropdown`, `CreateColorSlider`, `CreateTextBox`, `CreateTextList`,
`CreateTargets`, `CreateNotification`, `LoadGUI`, `Uninject`) is unchanged.

## the based shell (in progress)

`src/based/hub.lua` is the UI core vendored from
[BasedHub](https://github.com/mrzaytoon/based-hub): kernel and signals, motion, theme
tokens, the asset registry, the instance factory (`UI`), flags and profiles
(`Config`), the row controls, and the window shell with its pages, sections, cards,
toasts and palette. Sections 00-07 of their build, nothing else — no cheats, films,
packs or sounds.

It loads and builds UI headless:

```sh
python3 tools/based/load.py      # loads the core, then a page, a section and every control kind
```

The menu still runs on the stock cakeware GUI. `src/guis/based.lua` (next) is the
adapter: `CreateCategory` becomes `Window.page`, a page's `CreateModule` becomes
`Page:section` + `Controls.toggle`, and `CreateToggle` / `CreateSlider` /
`CreateDropdown` / `CreateColorSlider` / `CreateTextBox` / `CreateTextList` map onto
the matching control, so `src/games/*.lua` keeps calling the same API.

`cakeware-full.lua` is built from `src/`: every file goes in as a high-compression
lz4 block behind one base64 payload, so the single-file build stays ~4 MB instead
of ~11 MB, and a normal launch inflates nothing unless a file actually changed.
rebuild it after touching anything in `src/`:

```sh
pip install lz4          # build-time only
python3 tools/pack/bundle.py
python3 tools/pack/bundle.py --check   # fails if the committed bundle is stale
python3 tools/pack/verify.py           # runs the bundle, byte-checks every file it installs
```

### smoke test

the menu is built headless against a small Roblox stub, then every rail tab,
module, widget, notification and settings pane is driven once. any runtime error
fails the run.

```sh
python3 tools/gui-harness/run.py
```

needs a `luau` CLI on `PATH` (or `LUAU=/path/to/luau`):
`git clone https://github.com/luau-lang/luau && cd luau && make luau`.
