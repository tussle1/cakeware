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

## the menu

[src/guis/new.lua](src/guis/new.lua) is one flat window: 575x450, black, a 101px
text rail down the left and two bordered section boxes on the right. no cards, no
glow, no drop shadows. it is laid out like juju's menu.

- `Juju` (top of the file, also exported as `cakeware.Juju`) holds every color,
  the 4px radius, the 20px row height and the window size. restyle there first.
- `Components.GUI` builds the window and the rail, `Components.GUIButton` is one
  rail tab, `Components.Category` is the pair of section boxes on a page.
- module rows are `Interface.CardText` / `Interface.FitCard` / `Interface.PaintCard`
  (label left, 10px checkbox right, hover wash, accent check).
- elements are `Components.Toggle`, `Slider`, `Dropdown`, `TextBox`, `Button`,
  `Divider` and `Bind`.

the API games call (`CreateModule`, `CreateToggle`, `CreateSlider`,
`CreateDropdown`, `CreateColorSlider`, `CreateTextBox`, `CreateTextList`,
`CreateTargets`, `CreateNotification`, `LoadGUI`, `Uninject`) did not change.

`cakeware-full.lua` carries the same menu as a base64 entry; refresh it after
touching the file:

```sh
python3 tools/bundle_gui.py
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
