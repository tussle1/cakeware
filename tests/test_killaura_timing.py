"""Mocked regression tests for BedWars killaura hit pacing.

Run with a Luau CLI:
    LUAU=/path/to/luau python3 tests/test_killaura_timing.py

The harness executes the real killaura block from both BedWars copies. Only
Roblox services and the clock are mocked; the scheduler and timing library are
the production code.
"""

from pathlib import Path
import os
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
LUAU = os.environ.get("LUAU", "luau")

PRELUDE = r"""
local now = 0
local frame = 1 / 60
local hit_times = {}
local current_module = nil
busy_wait = false

task = {
    wait = function(seconds)
        now += seconds or frame
        if now >= 10.5 and current_module then
            current_module.Enabled = false
        end
        return true
    end,
    spawn = function(Func, ...)
        return Func(...)
    end,
}
tick = function() return now end
os = {clock = function()
    if busy_wait then
        now += 0.00001
    end
    return now + 100
end}

local Vector3 = {}
Vector3.__index = function(self, Key)
    if Key == "Unit" then
        local Magnitude = self.Magnitude
        if Magnitude == 0 then return Vector3.new() end
        return self * (1 / Magnitude)
    end
    return Vector3[Key]
end
function Vector3.new(X, Y, Z)
    X, Y, Z = X or 0, Y or 0, Z or 0
    return setmetatable({X = X, Y = Y, Z = Z, Magnitude = math.sqrt(X * X + Y * Y + Z * Z)}, Vector3)
end
Vector3.zero = Vector3.new()
Vector3.one = Vector3.new(1, 1, 1)
function Vector3.__add(A, B) return Vector3.new(A.X + B.X, A.Y + B.Y, A.Z + B.Z) end
function Vector3.__sub(A, B) return Vector3.new(A.X - B.X, A.Y - B.Y, A.Z - B.Z) end
function Vector3.__mul(A, B)
    if type(A) == "number" then return Vector3.new(A * B.X, A * B.Y, A * B.Z) end
    if type(B) == "number" then return Vector3.new(A.X * B, A.Y * B, A.Z * B) end
    return Vector3.new(A.X * B.X, A.Y * B.Y, A.Z * B.Z)
end
function Vector3.__div(A, B) return Vector3.new(A.X / B, A.Y / B, A.Z / B) end
function Vector3:Dot(Other) return self.X * Other.X + self.Y * Other.Y + self.Z * Other.Z end
function Vector3:Lerp(Other, Alpha) return self + (Other - self) * Alpha end

local CFrame = {}
function CFrame.new(Position) return {Position = Position, LookVector = Vector3.new(0, 0, 1)} end
function CFrame.lookAt(From, To)
    local Delta = To - From
    return {Position = From, LookVector = Delta.Magnitude > 0 and Delta.Unit or Vector3.new(0, 0, 1)}
end

local Enum = {
    Material = {Air = "Air", Ground = "Ground"},
    RaycastFilterType = {Exclude = "Exclude", Include = "Include"},
    EasingStyle = {Linear = "Linear", Exponential = "Exponential"},
}
function Enum.EasingStyle:GetEnumItems() return {} end

local RaycastParams = {new = function() return {} end}
local Random = {new = function() return {NextNumber = function() return 50 end} end}

local InstanceMethods = {}
function InstanceMethods:IsA(Class) return self.Class == Class end
function InstanceMethods:IsDescendantOf(Ancestor) return self.Descendant == Ancestor end
function InstanceMethods:HasTag() return false end
function InstanceMethods:FindFirstChild() return nil end
function InstanceMethods:GetAttribute(Name) return self.Attributes and self.Attributes[Name] or nil end
function InstanceMethods:SetAttribute(Name, Value)
    self.Attributes = self.Attributes or {}
    self.Attributes[Name] = Value
end
function InstanceMethods:GetChildren() return {} end
local Instance = {new = function(Class)
    return setmetatable({Class = Class, Attributes = {}}, {__index = InstanceMethods})
end}

local workspace = {Gravity = 196.2}
function workspace:GetServerTimeNow() return now end
function workspace:FindFirstChild() return nil end

local local_root = Instance.new("Part")
local_root.Position = Vector3.new(0, 0, 0)
local_root.AssemblyLinearVelocity = Vector3.zero
local_root.CFrame = {LookVector = Vector3.new(1, 0, 0)}
local character = Instance.new("Model")
character.Parent = workspace
character.PrimaryPart = local_root
local target_root = Instance.new("Part")
target_root.Position = Vector3.new(2, 0, 0)
target_root.AssemblyLinearVelocity = Vector3.zero
target_root.CFrame = {LookVector = Vector3.new(1, 0, 0)}
local target_character = Instance.new("Model")
target_character.Parent = workspace
target_character.PrimaryPart = target_root
target_root.Descendant = target_character
local target = {
    Character = target_character,
    RootPart = target_root,
    Humanoid = {FloorMaterial = Enum.Material.Ground},
    Health = 100,
    Targetable = true,
}

LocalPlayer = {Character = character}
function LocalPlayer:GetNetworkPing() return 0 end

Entity = {
    isAlive = true,
    character = {RootPart = local_root},
    List = {target},
    AllPosition = function() return {target} end,
    isVulnerable = function() return true end,
    Events = {
        EntityAdded = {Connect = function() return {Disconnect = function() end} end},
        EntityRemoved = {Connect = function() return {Disconnect = function() end} end},
    },
}
TargetInfo = {Targets = {}}
sortmethods = {Damage = function() end, Distance = function() end}
sortlist = {}

local sword_tool = {Name = "sword", itemType = "sword"}
store = {
    tools = {sword = {tool = sword_tool}},
    hand = {tool = sword_tool, toolType = "sword"},
    rootpart = local_root,
    ping = {total = 0},
    inventory = {hotbarSlot = 1},
}
function switchItem() end
function getReach() return 5 end
function getTinkerMount() return nil end
function isAfk() return false end
UserInputService = {IsMouseButtonPressed = function() return true end, TouchEnabled = false}

local remotes = {}
local function make_remote(Name)
    return {
        ID = Name,
        GetRateLimit = function() return 300 end,
        Fire = function(self, ...)
            if Name == "SwordHit" then
                table.insert(hit_times, tick())
            end
            return true
        end,
    }
end
remotes.SwordHit = make_remote("SwordHit")
remotes.SwordSwingMiss = make_remote("SwordSwingMiss")
remotes.ProjectileFire = make_remote("ProjectileFire")
local old_swing = function() end
local sword_controller = {lastAttack = -100, lastSwing = -100, playSwordEffect = old_swing}
setmetatable(sword_controller, {__index = {playSwordEffect = old_swing}})
bedwars = {
    Handler = {Get = function(_, Name) return remotes[Name] end},
    SwordController = sword_controller,
    ScytheController = {playLocalAnimation = function() end},
    ViewmodelController = {isVisible = function() return true end, playAnimation = function() end},
    ItemMeta = {sword = {sword = {attackSpeed = 0.3}, displayName = "Sword"}},
    StatusEffectUtil = {isActive = function() return false end},
    AppController = {isLayerOpen = function() return false end},
    UILayers = {MAIN = 1},
    DaoController = {chargingMaid = false},
    BlackMarketeerBalance = {FURY_POTION_ATTACK_SPEED_MULTIPLIER = 1},
    AudioManager = {playAudio = function() end},
    SoundList = {},
    MountAnimationController = {playAnimationInMount = function() end},
    AnimationType = {},
    Knit = {},
    ProjectileMeta = {},
    BowConstantsTable = {},
    IdUtil = {generateId = function() return "id" end},
    getShotData = function() return {} end,
}

local modules = {HitregAdjuster = {Options = {Hitreg = {Value = 36}}}}
local function make_control(Definition)
    local Control = {
        Name = Definition.Name,
        Min = Definition.Min,
        Max = Definition.Max,
        Value = Definition.Default,
        Default = Definition.Default,
        Enabled = Definition.Default == true,
        ListEnabled = Definition.Default or {},
        Object = {Visible = Definition.Visible ~= false},
    }
    if Definition.DefaultMin ~= nil then
        Control.ValueMin, Control.ValueMax = Definition.DefaultMin, Definition.DefaultMax
        Control.GetRandomValue = function() return Control.ValueMin end
    end
    if Definition.List then Control.Value = Definition.Default or Definition.List[1] or "None" end
    function Control:SetValue(Value) self.Value = Value end
    function Control:Toggle()
        self.Enabled = not self.Enabled
        if self.Function then self.Function(self.Enabled) end
    end
    function Control:Load() end
    function Control:Save() end
    return Control
end
local function make_option(Module, Definition)
    local Control = make_control(Definition)
    Module.Options[Definition.Name] = Control
    return Control
end
local category = {}
function category:CreateModule(Definition)
    local Module = make_control(Definition)
    Module.Definition = Definition
    Module.Options = {}
    Module.Function = Definition.Function
    Module.Clean = function() end
    Module.CreateSlider = function(ModuleSelf, D) return make_option(ModuleSelf, D) end
    Module.CreateToggle = function(ModuleSelf, D) return make_option(ModuleSelf, D) end
    Module.CreateTwoSlider = function(ModuleSelf, D) return make_option(ModuleSelf, D) end
    Module.CreateDropdown = function(ModuleSelf, D) return make_option(ModuleSelf, D) end
    Module.CreateTextList = function(ModuleSelf, D) return make_option(ModuleSelf, D) end
    Module.CreateTextBox = function(ModuleSelf, D) return make_option(ModuleSelf, D) end
    Module.CreateColorSlider = function(ModuleSelf, D) return make_option(ModuleSelf, D) end
    Module.CreateButton = function(ModuleSelf, D) return make_option(ModuleSelf, D) end
    Module.CreateTargets = function(_, D)
        return {Players = {Enabled = D.Players}, NPCs = {Enabled = D.NPCs}, Walls = {Enabled = D.Walls}, Priority = {Value = D.Priority or "Players"}}
    end
    modules[Definition.Name] = Module
    return Module
end
cakeware = {
    Libraries = {auraanims = {Normal = {}}},
    Categories = {Blatant = category},
    Modules = modules,
    ThreadFix = false,
}
cakewareEvents = {EntityDamageEvent = {Event = {Connect = function() return {Disconnect = function() end} end}}}
RunService = {Heartbeat = {
    Wait = function() return frame end,
    Connect = function(_, Callback) Callback(frame) return {Disconnect = function() end} end,
}}
TweenService = {Create = function() return {Play = function() end, Completed = {Wait = function() end}} end}
TweenInfo = {new = function() return {} end}
Run = function(Func) Func() end

"""

HELPER_ASSERTIONS = r"""
local Timing = cakeware.Libraries.swordtiming
assert(Timing.NormalizeHits(1) == 1, "one hit must be honored")
assert(Timing.NormalizeHits(35) == 35, "35 must be honored")
assert(Timing.NormalizeHits(36) == 36, "36 must be honored")
assert(Timing.NormalizeHits(60) == 36, "values above the cap must clamp")
assert(Timing.NormalizeHits(0) == 1, "values below the minimum must clamp")
assert(Timing.NormalizeHits(nil) == 35, "missing values must retain the default")
for Hits = 1, 36 do
    local Expected = 10 / math.max(Hits - 1, 1)
    local Spacing, _, Gap, Cooldown = Timing.Calculate(0.3, 1, true, 0.2, Hits)
    assert(math.abs(Spacing - Expected) < 0.000001, "requested spacing for " .. tostring(Hits))
    assert(Gap <= Spacing + 0.000001, "gap must not cancel requested spacing")
    assert(Cooldown <= Spacing + 0.000001, "game cooldown must not cancel requested spacing")
end
local SafeSpacing = Timing.Calculate(0.3, 1, false, 0.2, 36)
assert(math.abs(SafeSpacing - (10 / 35)) < 0.000001, "36 hits with high hitreg off")
local CappedSpacing = Timing.Calculate(0.3, 1, true, 0.2, 60)
assert(math.abs(CappedSpacing - Timing.GetSpacing(36)) < 0.000001, "60 must use the 36-hit cadence")
local DefaultSpacing = Timing.Calculate(0.3, 1, true, 0.2)
assert(math.abs(DefaultSpacing - Timing.HighSpacing) < 0.000001, "default timing changed")
"""


ADJUSTER_PRELUDE = r"""
cakeware.Categories.Combat = category
UserInputService.InputBegan = {Connect = function()
    return {Destroy = function() end}
end}
local swing_callbacks = {}
bedwars.SyncEvents = {SwordSwing = {
    setPriority = function(self, Priority)
        self.Priority = Priority
        return self
    end,
    connect = function(self, Callback)
        swing_callbacks[self.Priority] = Callback
        return {Destroy = function() end}
    end,
}}
"""

ADJUSTER_ASSERTIONS = r"""
local Adjuster = modules.HitregAdjuster
local Slider = Adjuster.Options.Hitreg
assert(Slider.Max == 36, "HitregAdjuster maximum must be 36")
Slider:SetValue(60)
assert(Slider.Value == 36, "typed values must clamp to 36")
Slider:SetValue(1)
assert(Slider.Value == 1, "one hit must remain selectable")
Slider:SetValue(0)
assert(Slider.Value == 1, "values below one must clamp")
Adjuster.Function(true)
for _, Requested in {1, 2, 35, 36, 60} do
    Slider:SetValue(Requested)
    local Timing = cakeware.Libraries.swordtiming
    local Expected = math.max(Timing.GetSpacing(Requested), 0.3 - Timing.CooldownCorrection)
    local Event = {attackSpeed = 0.3, swordType = "sword"}
    swing_callbacks[150](Event)
    assert(math.abs(Event.attackSpeed - Expected) < 0.000001, "manual hitreg spacing for " .. tostring(Requested))
end
print("ADJUSTER PASS")
"""


def extract_killaura(path: Path) -> str:
    text = path.read_text()
    marker = text.index("local HitregTiming = {")
    start = text.rfind("Run(function()", 0, marker)
    end = text.find("\nRun(function()", marker)
    assert start >= 0 and end > start, path
    return text[start:end]


def extract_adjuster(path: Path) -> str:
    text = path.read_text()
    position = text.index("local HitregAdjuster")
    start = text.rfind("Run(function()", 0, position)
    end = text.find("\nRun(function()", position)
    assert start >= 0 and end > start, path
    return text[start:end]


def instrument_clock(block: str) -> str:
    """Mark only the intentional busy-wait so the mock clock can advance it."""
    finish = "local Finish: number = os.clock() + Remaining"
    repeat_until = "repeat until os.clock() >= Finish"
    assert block.count(finish) == 1
    assert block.count(repeat_until) == 1
    block = block.replace(finish, "busy_wait = true\n\t                                    " + finish, 1)
    return block.replace(repeat_until, repeat_until + "\n\t                                    busy_wait = false", 1)


def make_script(
    copy: str,
    frame: str,
    high_hitreg: bool = True,
    target_loss: bool = False,
    clock_offset: float = 100,
    hitreg: float = 36,
) -> str:
    game = ROOT / copy / "games" / "6872274481.lua"
    library = (ROOT / copy / "libraries" / "swordtiming.lua").read_text()
    prelude = PRELUDE.replace("local frame = 1 / 60", f"local frame = {frame}", 1)
    prelude = prelude.replace("    return now + 100\n", f"    return now + {clock_offset}\n", 1)
    prelude = prelude.replace("Hitreg = {Value = 36}", f"Hitreg = {{Value = {hitreg}}}", 1)
    if target_loss:
        prelude = prelude.replace("local hit_times = {}", "local hit_times = {}\ntarget_active = true", 1)
        prelude = prelude.replace(
            "AllPosition = function() return {target} end",
            "AllPosition = function() return target_active and {target} or {} end",
            1,
        )
        prelude = prelude.replace(
            "        now += seconds or frame\n",
            "        now += seconds or frame\n        target_active = not (now >= 1 and now < 2)\n",
            1,
        )
    block = instrument_clock(extract_killaura(game))
    script = (
        prelude
        + "\ncakeware.Libraries.swordtiming = (function()\n"
        + library
        + "\nend)()\n"
        + HELPER_ASSERTIONS
        + "\n"
        + block
        + "\n"
    )
    if not high_hitreg:
        script += '\nmodules.Killaura.Options["High hitreg"].Enabled = false\n'
    script += """
current_module = modules.Killaura
current_module.Enabled = true
current_module.Function(true)
print("HITS", #hit_times)
for Index, Time in hit_times do
    print("HIT", Index, string.format("%.9f", Time))
end
"""
    return script


def run_script(script: str, require_hits: bool = True) -> list[float]:
    with tempfile.NamedTemporaryFile("w", suffix=".lua", delete=False) as handle:
        handle.write(script)
        path = Path(handle.name)
    try:
        result = subprocess.run([LUAU, str(path)], capture_output=True, text=True, timeout=60)
    finally:
        path.unlink(missing_ok=True)
    if result.returncode != 0:
        raise AssertionError(f"Luau failed:\n{result.stdout}\n{result.stderr}")
    times = []
    for line in result.stdout.splitlines():
        parts = line.split()
        if len(parts) == 3 and parts[0] == "HIT":
            times.append(float(parts[2]))
    if require_hits:
        assert times, result.stdout
    return times


def run_adjuster_script(copy: str) -> None:
    game = ROOT / copy / "games" / "6872274481.lua"
    library = (ROOT / copy / "libraries" / "swordtiming.lua").read_text()
    script = (
        PRELUDE
        + ADJUSTER_PRELUDE
        + "\ncakeware.Libraries.swordtiming = (function()\n"
        + library
        + "\nend)()\n"
        + extract_adjuster(game)
        + "\n"
        + ADJUSTER_ASSERTIONS
    )
    run_script(script, require_hits=False)


def assert_cadence(times: list[float], label: str) -> None:
    assert len(times) >= 36, f"{label}: only {len(times)} hits"
    assert abs(times[0]) < 0.002, f"{label}: first hit was delayed"
    assert abs(times[35] - 10) < 0.03, f"{label}: 36th hit was {times[35]:.6f}s"
    intervals = [times[index + 1] - times[index] for index in range(35)]
    assert max(intervals) < 0.31, f"{label}: attack stalled"
    assert max(abs(value - (10 / 35)) for value in intervals) < 0.01, f"{label}: inconsistent cadence"


def assert_requested_cadence(times: list[float], hits: int, label: str) -> None:
    assert times, f"{label}: no attacks"
    assert abs(times[0]) < 0.002, f"{label}: first hit was delayed"
    expected_interval = 10 / max(hits - 1, 1)
    if hits == 1:
        assert len(times) >= 2, f"{label}: one-hit cadence did not repeat"
        assert abs(times[1] - 10) < 0.03, f"{label}: second hit was {times[1]:.6f}s"
    else:
        assert len(times) >= hits, f"{label}: only {len(times)} hits for setting {hits}"
        assert abs(times[hits - 1] - 10) < 0.03, (
            f"{label}: hit {hits} was {times[hits - 1]:.6f}s instead of 10s"
        )
    for index in range(hits - 1):
        interval = times[index + 1] - times[index]
        assert abs(interval - expected_interval) < 0.03, (
            f"{label}: interval {index + 1} was {interval:.6f}s, expected {expected_interval:.6f}s"
        )


def assert_target_recovery(times: list[float], label: str) -> None:
    resumed = next((time for time in times if time >= 2), None)
    assert resumed is not None and resumed < 2.2, f"{label}: did not resume after target returned"
    gaps = [times[index + 1] - times[index] for index in range(len(times) - 1)]
    assert max(gaps) < 1.5, f"{label}: permanent or excessive stall"
    later = [times[index + 1] - times[index] for index in range(len(times) - 1) if times[index] >= 2]
    assert later and max(later) < 0.31, f"{label}: catch-up burst after target returned"


def main() -> None:
    scenarios = 0
    for copy in ("src", "default-cakeware"):
        run_adjuster_script(copy)
        scenarios += 1
        for clock_offset in (100, 0):
            for frame in ("1 / 30", "1 / 60", "1 / 240"):
                times = run_script(make_script(copy, frame, clock_offset=clock_offset))
                assert_cadence(times, f"{copy} at {frame}, clock offset {clock_offset}")
                scenarios += 1
            times = run_script(make_script(copy, "1 / 60", high_hitreg=False, clock_offset=clock_offset))
            assert_cadence(times, f"{copy} with high hitreg off, clock offset {clock_offset}")
            scenarios += 1
            times = run_script(make_script(copy, "1 / 60", target_loss=True, clock_offset=clock_offset))
            assert_target_recovery(times, f"{copy} target loss, clock offset {clock_offset}")
            scenarios += 1

        # Every slider value must produce its own endpoint-inclusive cadence.
        for high_hitreg in (True, False):
            for hits in range(1, 37):
                times = run_script(make_script(copy, "1 / 60", high_hitreg=high_hitreg, hitreg=hits))
                label = f"{copy}, hits={hits}, high hitreg={high_hitreg}"
                assert_requested_cadence(times, hits, label)
                scenarios += 1

        # Check the slower and faster frame-rate paths at representative rates.
        for frame in ("1 / 30", "1 / 240"):
            for high_hitreg in (True, False):
                for hits in (1, 2, 10, 20, 30, 34, 35, 36):
                    times = run_script(make_script(copy, frame, high_hitreg=high_hitreg, hitreg=hits))
                    label = f"{copy}, hits={hits}, frame={frame}, high hitreg={high_hitreg}"
                    assert_requested_cadence(times, hits, label)
                    scenarios += 1

        # Out-of-range values must have exactly the same schedule as the cap.
        for high_hitreg in (True, False):
            capped = run_script(make_script(copy, "1 / 60", high_hitreg=high_hitreg, hitreg=60))
            reference = run_script(make_script(copy, "1 / 60", high_hitreg=high_hitreg, hitreg=36))
            assert len(capped) == len(reference), f"{copy}: 60 did not clamp to 36"
            assert all(abs(a - b) < 0.000001 for a, b in zip(capped, reference)), (
                f"{copy}: 60 changed the 36-hit schedule"
            )
            scenarios += 1
    print(f"PASS: {scenarios} killaura scenarios across both BedWars copies")


if __name__ == "__main__":
    main()
