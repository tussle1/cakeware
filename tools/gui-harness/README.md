# gui harness

Headless build test for `src/guis/based.lua`. No Roblox needed: `roblox-stub.lua`
fakes the services, instances and task scheduler the menu touches, then
`checks.lua` drives the real menu code — every rail tab, a module with all four
widget kinds, notifications, search, themes, every settings pane, close/reopen.

It catches what a syntax check cannot: nil lookups on the instance tree, bad
`UDim2` math, layout that runs off the window, widgets whose callbacks explode on
the first click.

## run it

```sh
python3 tools/gui-harness/run.py
```

Needs a `luau` CLI on `PATH`, or point at one:

```sh
git clone https://github.com/luau-lang/luau /tmp/luau-src && make -C /tmp/luau-src luau
LUAU=/tmp/luau-src/luau python3 tools/gui-harness/run.py
```

Exit code is 0 only when every check passes.

## what is covered

| files | purpose |
| --- | --- |
| `roblox-stub.lua` | `Instance.new`, the instance tree, `UDim2`/`Color3` math, `Tween`, `task` scheduler (jobs are abandoned after 400 yields so a stuck loop fails instead of hanging), asset/fs functions |
| `checks.lua` | the assertions, ending in `ALL CHECKS PASSED` |
| `run.py` | glues stub + `src/guis/based.lua` + checks into one chunk and runs it |

The stub is deliberately dumb: `AbsoluteSize` is a constant, there is no
rendering, no `UIListLayout` measurement. Layout is checked through the `UDim2`
values the menu sets, not through pixels — if you need pixel proof, load the
menu in Studio.
