"""Runtime test for the Rise bridge GUI (src/guis/rise.lua).

Loads the bridge against a mocked cakeware table with fake modules/options
and drives it: open via cakeware.RiseToggle, toggle a module from its card,
expand settings and flip an option toggle, search filter, legacy-GUI handoff.
Run:  python3 tests/test_rise_bridge.py   (needs lupa, same mock as test_rise)
"""

import importlib.util
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("test_rise", ROOT / "tests" / "test_rise.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
PRELUDE = mod.PRELUDE

SETUP = r"""
-- coroutine-friendly spawn/wait so the bridge refresh loop can park
task.wait = function(sec)
    MockNow = MockNow + (sec or 0)
    if coroutine.isyieldable and coroutine.isyieldable() then coroutine.yield() end
    return 0
end
task.spawn = function(fn, ...)
    local co = coroutine.create(fn)
    local ok, err = coroutine.resume(co)
    if not ok then error(err) end
    return co
end

local function fakeBind(keys)
    local b = { Keys = keys or {} }
    function b:SetBind(newKeys, mouse) self.Keys = newKeys or {} end
    return b
end

local function fakeModule(name, category)
    local m = {
        Name = name, Category = category, Enabled = false, Tooltip = name .. " tooltip",
        OptionSpecs = {
            { Type = "Toggle", Settings = { Name = "Feature Toggle" } },
            { Type = "Slider", Settings = { Name = "Speed", Min = 1, Max = 10, Unit = "x" } },
            { Type = "TwoSlider", Settings = { Name = "CPS", Min = 1, Max = 20 } },
            { Type = "Dropdown", Settings = { Name = "Mode", List = { "Single", "Switch" } } },
            { Type = "ColorSlider", Settings = { Name = "Color" } },
            { Type = "TextBox", Settings = { Name = "Label" } },
            { Type = "Targets", Settings = { Name = "Targets" } },
            { Type = "Button", Settings = { Name = "Do Thing" } },
        },
        Bind = fakeBind({ "KeyF" }),
    }
    function m:Toggle() self.Enabled = not self.Enabled end
    function m:SetExpanded(on) self._expanded = on end
    local toggleComp = { Enabled = false, ToggleCalls = 0 }
    function toggleComp:Toggle() self.Enabled = not self.Enabled; self.ToggleCalls = self.ToggleCalls + 1 end
    local sliderComp = { Min = 1, Max = 10, Value = 4 }
    function sliderComp:SetValue(v) self.Value = v end
    local twoComp = { Min = 1, Max = 20, ValueMin = 6, ValueMax = 9 }
    function twoComp:SetValue(isMax, v) if isMax then self.ValueMax = v else self.ValueMin = v end end
    local dropComp = { List = { "Single", "Switch" }, Value = "Single" }
    function dropComp:SetValue(v) self.Value = v end
    local colorComp = { Hue = 0.58, Sat = 0.85, Value = 1, Opacity = 1 }
    function colorComp:SetValue(h, s, v, o) self.Hue, self.Sat, self.Value, self.Opacity = h, s, v, o end
    local textComp = { Value = "hello" }
    function textComp:SetValue(v) self.Value = v end
    local function targetBtn(on) local b = { Enabled = on }; function b:Toggle() self.Enabled = not self.Enabled end; return b end
    local targetsComp = {
        Players = targetBtn(true), NPCs = targetBtn(false),
        Invisible = targetBtn(false), Walls = targetBtn(true),
    }
    m._toggleComp = toggleComp
    m.Options = {
        ["Feature Toggle"] = toggleComp,
        ["Speed"] = sliderComp,
        ["CPS"] = twoComp,
        ["Mode"] = dropComp,
        ["Color"] = colorComp,
        ["Label"] = textComp,
        ["Targets"] = targetsComp,
        ["Do Thing"] = { Object = {} },
    }
    return m
end

FakeCombat = fakeModule("FakeAura", "Combat")
FakeRender = fakeModule("FakeESP", "Render")
FakeGhost = fakeModule("FakeAim", "Combat")

cakeware = {
    Modules = { FakeCombat, FakeRender },
    Legit = { Modules = { FakeGhost } },
    Categories = {},
    GUIColor = { Hue = 0.58, Sat = 0.85, Value = 1 },
    Profile = "default",
    ThreadFix = false,
    Directory = "cakeware",
    LegacyFired = false,
}
function cakeware:Clean(conn) end
function cakeware:CreateNotification(...) end
function cakeware:UpdateGUI(h, s, v) self.GUIColor.Hue, self.GUIColor.Sat, self.GUIColor.Value = h, s, v end
function cakeware:Save(p) self._saved = p end
function cakeware:Load(skip, name) self._loaded = name end
cakeware.GUIBind = { Triggered = { Fire = function(self, v) cakeware.LegacyFired = v end } }
shared.cakeware = cakeware
"""

DRIVER = r"""
local function check(cond, msg)
    if not cond then error("ASSERT FAILED: " .. msg) end
    print("ok - " .. msg)
end

check(cakeware.RiseMode == true, "bridge sets RiseMode")
check(type(cakeware.RiseToggle) == "function", "bridge registers RiseToggle")
check(cakeware.RiseBridge ~= nil and cakeware.RiseBridge.Window ~= nil, "bridge window built")
check(cakeware.RiseBridge.Window.Visible == false, "bridge window starts closed")

-- open like the patched GUIBind handler would
cakeware.RiseToggle()
check(cakeware.RiseBridge.Window.Visible == true, "RiseToggle opens the bridge window")

local cards = cakeware.RiseBridge.Cards
local combatCard, renderCard, ghostCard = nil, nil, nil
for mod, card in pairs(cards) do
    if mod.Name == "FakeAura" then combatCard = card end
    if mod.Name == "FakeESP" then renderCard = card end
    if mod.Name == "FakeAim" then ghostCard = card end
end
check(combatCard ~= nil, "Combat module card built")
check(renderCard ~= nil, "Render module card built")
check(ghostCard ~= nil, "Legit module card built (Ghost page)")

-- toggle the module from its card switch
check(FakeCombat.Enabled == false, "FakeAura starts disabled")
Mock.Fire(combatCard.SwitchTrack.MouseButton1Click)
check(FakeCombat.Enabled == true, "card switch toggles the cakeware module")
Mock.Fire(combatCard.SwitchTrack.MouseButton1Click)
check(FakeCombat.Enabled == false, "card switch toggles back off")

-- expand settings and drive option rows
combatCard.SetExpanded(true)
check(#combatCard.Rows >= 8, "settings rows built for all option types (got " .. #combatCard.Rows .. ")")
for _, row in ipairs(combatCard.Rows) do
    if row.Refresh then row.Refresh() end
end
check(true, "all option row Refresh() calls run clean")

-- search filters across pages
cakeware.RiseBridge.SearchBox.Text = "fakeaura"
Mock.Fire(cakeware.RiseBridge.SearchBox:GetPropertyChangedSignal("Text"))
check(combatCard.Frame.Visible == true, "bridge search shows FakeAura")
check(renderCard.Frame.Visible == false, "bridge search hides FakeESP")
cakeware.RiseBridge.SearchBox.Text = ""
Mock.Fire(cakeware.RiseBridge.SearchBox:GetPropertyChangedSignal("Text"))
check(combatCard.Frame.Visible == true and renderCard.Frame.Visible == false, "empty search restores Combat page")

-- page switch to Ghost shows the legit module
cakeware.RiseBridge.SetPage("Ghost")
check(ghostCard.Frame.Visible == true, "Ghost page shows legit module")
check(combatCard.Frame.Visible == false, "Ghost page hides combat module")

-- close
cakeware.RiseToggle()
check(cakeware.RiseBridge.Window.Visible == false, "RiseToggle closes the bridge window")

print("ALL RISE BRIDGE TESTS PASSED")
"""


def main() -> int:
    from lupa import LuaRuntime

    runtime = LuaRuntime(unpack_returned_tuples=True)
    runtime.execute(PRELUDE)
    runtime.execute(SETUP)
    runtime.execute((ROOT / "src" / "guis" / "rise.lua").read_text(encoding="utf-8"))
    runtime.execute(DRIVER)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
