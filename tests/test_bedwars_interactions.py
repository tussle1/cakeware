"""Focused mocked tests for the BedWars AutoFeed and AutoBeekeeper blocks.

Run with a Luau CLI, for example:
    LUAU=/path/to/luau python3 tests/test_bedwars_interactions.py

The tests execute the real module blocks from both BedWars copies; they do not
just search for source strings. Roblox and Cakeware services are mocked below.
"""

from pathlib import Path
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
PRELUDE = r"""
-- Mock Roblox and Cakeware services for the real BedWars module blocks.
local now = 0
local main_waits = 0
local stop_after = 0
local active_module = nil

task = {
    wait = function(seconds)
        now += seconds or 0.1
        if seconds ~= nil and seconds == 0.1 and active_module then
            main_waits += 1
            if stop_after > 0 and main_waits >= stop_after then
                active_module.Enabled = false
            end
        end
        return true
    end,
    spawn = function(Func, ...)
        return Func(...)
    end,
}

tick = function()
    return now
end

local Vector3 = {}
Vector3.__index = Vector3
function Vector3.new(X, Y, Z)
    X, Y, Z = X or 0, Y or 0, Z or 0
    return setmetatable({X = X, Y = Y, Z = Z, Magnitude = math.sqrt(X * X + Y * Y + Z * Z)}, Vector3)
end
function Vector3.__sub(A, B)
    return Vector3.new(A.X - B.X, A.Y - B.Y, A.Z - B.Z)
end
function Vector3.__add(A, B)
    return Vector3.new(A.X + B.X, A.Y + B.Y, A.Z + B.Z)
end

local Instance = {}
Instance.__index = Instance
function Instance.new(Class, Name)
    return setmetatable({Class = Class or "Folder", Name = Name or Class or "Folder", ChildrenList = {}, Attributes = {}}, Instance)
end
function Instance:AddChild(Child)
    table.insert(self.ChildrenList, Child)
    Child.Parent = self
    return Child
end
function Instance:FindFirstChild(Name)
    for _, Child in self.ChildrenList do
        if Child.Name == Name then
            return Child
        end
    end
    return nil
end
function Instance:FindFirstChildWhichIsA(ClassName, Recursive)
    for _, Child in self.ChildrenList do
        if Child:IsA(ClassName) then
            return Child
        end
        if Recursive then
            local Found = Child:FindFirstChildWhichIsA(ClassName, true)
            if Found then
                return Found
            end
        end
    end
    return nil
end
function Instance:IsA(ClassName)
    if self.Class == ClassName then
        return true
    end
    if ClassName == "BasePart" and (self.Class == "Part" or self.Class == "MeshPart") then
        return true
    end
    return false
end
function Instance:GetAttribute(Name)
    return self.Attributes[Name]
end
function Instance:SetAttribute(Name, Value)
    self.Attributes[Name] = Value
end
function Instance:GetChildren()
    return self.ChildrenList
end
function Instance:Destroy()
    self.Parent = nil
end

local tagged = {["team-crate"] = {}, ["bee"] = {}, ["beehive"] = {}}
CollectionService = {
    GetTagged = function(_, Name)
        return tagged[Name] or {}
    end,
}
function Collection(Name, _)
    return tagged[Name] or {}
end

local item_registry = {}
function GetItem(Name)
    return item_registry[Name]
end

local character = Instance.new("Model", "Character")
local hand_value = character:AddChild(Instance.new("ObjectValue", "HandInvItem"))
local observed_value = character:AddChild(Instance.new("ObjectValue", "ObservedChestFolder"))
LocalPlayer = Instance.new("Player", "LocalPlayer")
LocalPlayer.UserId = 1
LocalPlayer.Character = character
LocalPlayer:SetAttribute("Team", 1)

local entity_root = Instance.new("Part", "Root")
entity_root.Position = Vector3.new(0, 0, 0)
Entity = {isAlive = true, character = {RootPart = entity_root}}
Store = {
    matchState = 1,
    inventory = {inventory = {items = {}}},
    hand = {tool = nil},
}

fireproximityprompt = function() end

local modules = {}
local controls = {}
local notifications = {}
local function make_control(Module, Definition)
    local Control = {
        Name = Definition.Name,
        Value = Definition.Default,
        Default = Definition.Default,
        Enabled = Definition.Default == true,
        ListEnabled = Definition.Default or {},
        Object = {Visible = Definition.Visible ~= false},
    }
    if Module and Module.Name then
        controls[Module.Name .. "." .. Definition.Name] = Control
    end
    return Control
end

local function new_category()
    local Category = {}
    function Category:CreateModule(Definition)
        local Module = make_control(nil, Definition)
        Module.Enabled = true
        Module.Definition = Definition
        Module.Function = Definition.Function
        Module.CreateTextList = function(ModuleSelf, ControlDefinition)
            return make_control(ModuleSelf, ControlDefinition)
        end
        Module.CreateSlider = function(ModuleSelf, ControlDefinition)
            return make_control(ModuleSelf, ControlDefinition)
        end
        Module.CreateToggle = function(ModuleSelf, ControlDefinition)
            return make_control(ModuleSelf, ControlDefinition)
        end
        Module.Clean = function(_, Connection)
            if Connection and Connection.Disconnect then
                Connection:Disconnect()
            end
        end
        modules[Definition.Name] = Module
        return Module
    end
    function Category:CreateTextList(Definition)
        return make_control(self, Definition)
    end
    function Category:CreateSlider(Definition)
        return make_control(self, Definition)
    end
    function Category:CreateToggle(Definition)
        return make_control(self, Definition)
    end
    return Category
end

cakeware = {
    Categories = {Inventory = new_category(), Kits = new_category()},
    CreateNotification = function(_, Name, Message)
        table.insert(notifications, {Name = Name, Message = Message})
    end,
}

Run = function(Func)
    Func()
end

local calls = {observations = {}, gives = {}, pickups = {}, fallback_pickups = {}, events = {}}
local behavior = {
    give_result = true,
    client_pickup_error = false,
    pickup_send_error = false,
    on_observe = nil,
    on_give = nil,
    bee_removed_callback = nil,
}

local function record(Event, Data)
    table.insert(calls.events, Event)
    if Data then
        table.insert(calls.events, Data)
    end
end

local pickup_remote = {}
function pickup_remote:SendToServer(Data)
    if behavior.pickup_send_error then
        error("mock pickup send failed")
    end
    table.insert(calls.pickups, Data)
    record("pickup", Data.beeId)
    return true
end
local fallback_pickup_remote = {}
function fallback_pickup_remote:SendToServer(Data)
    table.insert(calls.fallback_pickups, Data)
    record("fallback_pickup", Data.beeId)
    return true
end
local bee_removed_remote = {}
function bee_removed_remote:Connect(Callback)
    behavior.bee_removed_callback = Callback
    return {Disconnect = function() end}
end

local inventory_namespace = {}
function inventory_namespace:Get(Name)
    if Name == "SetObservedChest" then
        return {
            SendToServer = function(_, Folder)
                table.insert(calls.observations, Folder)
                record("observe", Folder)
                if behavior.on_observe then
                    behavior.on_observe(Folder)
                end
            end,
        }
    elseif Name == "ChestGiveItem" then
        return {
            CallServer = function(_, Folder, Tool)
                table.insert(calls.gives, {Folder = Folder, Tool = Tool})
                record("give", Tool.Name)
                if behavior.on_give then
                    behavior.on_give(Folder, Tool)
                end
                return behavior.give_result
            end,
        }
    end
    error("unknown inventory remote " .. tostring(Name))
end

local client = {}
function client:GetNamespace(Name)
    assert(Name == "Inventory", "unexpected namespace " .. tostring(Name))
    return inventory_namespace
end
function client:Get(Name)
    if Name == "PickUpBee" then
        if behavior.client_pickup_error then
            error("mock client pickup unavailable")
        end
        return pickup_remote
    elseif Name == "BeeRemoved" then
        return bee_removed_remote
    end
    error("unknown client remote " .. tostring(Name))
end

local handler = {}
function handler:Get(Name)
    if Name == "PickUpBee" then
        return {Remote = fallback_pickup_remote}
    elseif Name == "SetInvItem" then
        return {
            Fire = function()
                return {await = function()
                    return true, true
                end}
            end,
        }
    end
    error("unknown handler remote " .. tostring(Name))
end

bedwars = {Client = client, Handler = handler, Knit = nil}

function start_module(Name, Iterations)
    local Module = assert(modules[Name], "missing module " .. Name)
    active_module = Module
    main_waits = 0
    stop_after = Iterations
    Module.Enabled = true
    Module.Function(true)
    active_module = nil
end

function assert_equal(Actual, Expected, Message)
    assert(Actual == Expected, (Message or "values differ") .. ": expected " .. tostring(Expected) .. ", got " .. tostring(Actual))
end

function make_crate(Team, Distance, DirectValue)
    local Folder = Instance.new("Folder", "TeamFolder")
    Folder:SetAttribute("Team", Team)
    local Crate = Instance.new("Model", "TeamCrate")
    local Root = Crate:AddChild(Instance.new("Part", "Root"))
    Root.Position = Vector3.new(Distance, 0, 0)
    Crate.PrimaryPart = Root
    if DirectValue ~= false then
        local Value = Crate:AddChild(Instance.new("ObjectValue", "ChestFolderValue"))
        Value.Value = Folder
    end
    return Crate, Folder, Root
end

function make_bee(ModelId, RootId, Distance)
    local Bee = Instance.new("Model", "Bee")
    local Root = Bee:AddChild(Instance.new("Part", "Root"))
    Root.Position = Vector3.new(Distance, 0, 0)
    if ModelId ~= nil then
        Bee:SetAttribute("BeeId", ModelId)
    end
    if RootId ~= nil then
        Root:SetAttribute("BeeId", RootId)
    end
    -- A different primary part verifies that the native direct Root is used.
    local Primary = Bee:AddChild(Instance.new("Part", "Primary"))
    Primary.Position = Vector3.new(0, 0, 0)
    Bee.PrimaryPart = Primary
    return Bee, Root
end
"""

normal_feed = r'''
local Crate, Folder = make_crate(1, 10)
table.insert(tagged["team-crate"], Crate)
local Tool = Instance.new("Tool", "iron")
Tool.Parent = {}
Store.inventory.inventory.items = {{tool = Tool, itemType = "iron", amount = 1}}
controls["AutoFeed.Range"].Value = 20
controls["AutoFeed.Delay"].Value = 0
controls["AutoFeed.Minimum"].Value = 1
controls["AutoFeed.Notify"].Enabled = false
behavior.on_observe = function(FolderArg)
    if FolderArg then
        observed_value.Value = FolderArg
    end
end
behavior.on_give = function(_, GivenTool)
    GivenTool.Parent = nil
end
start_module("AutoFeed", 9)
assert_equal(#calls.gives, 1, "matching observation should feed once")
assert(calls.gives[1].Folder == Folder, "feed must use the crate folder")
assert(calls.gives[1].Tool == Tool, "feed must use the inventory tool")
assert(#calls.observations >= 1, "observation must be requested")
assert(calls.observations[1] == Folder, "observation must use the crate folder")
local observed_index, give_index
for Index, Event in calls.events do
    if Event == "observe" and not observed_index then observed_index = Index end
    if Event == "give" and not give_index then give_index = Index end
end
assert(observed_index and give_index and observed_index < give_index, "observation must precede deposit")
'''

fallback_feed = r'''
-- Simulate a character whose inventory entity has not replicated yet.
character.ChildrenList = {hand_value}
local Crate, Folder = make_crate(1, 10)
table.insert(tagged["team-crate"], Crate)
local Tool = Instance.new("Tool", "iron")
Tool.Parent = {}
Store.inventory.inventory.items = {{tool = Tool, itemType = "iron", amount = 1}}
controls["AutoFeed.Range"].Value = 20
controls["AutoFeed.Delay"].Value = 0
controls["AutoFeed.Minimum"].Value = 1
controls["AutoFeed.Notify"].Enabled = false
behavior.on_observe = function() end
behavior.on_give = function(_, GivenTool)
    GivenTool.Parent = nil
end
start_module("AutoFeed", 18)
assert_equal(#calls.gives, 1, "missing observation must have a bounded fallback")
assert(calls.gives[1].Folder == Folder, "fallback must use the selected folder")
'''

different_observation = r'''
local Crate, Folder = make_crate(1, 10)
table.insert(tagged["team-crate"], Crate)
local Other = Instance.new("Folder", "OtherFolder")
observed_value.Value = Other
local Tool = Instance.new("Tool", "iron")
Tool.Parent = {}
Store.inventory.inventory.items = {{tool = Tool, itemType = "iron", amount = 1}}
controls["AutoFeed.Range"].Value = 20
controls["AutoFeed.Delay"].Value = 0
controls["AutoFeed.Minimum"].Value = 1
controls["AutoFeed.Notify"].Enabled = false
behavior.on_observe = function() end
start_module("AutoFeed", 18)
assert_equal(#calls.gives, 0, "a different observed chest must not receive items")
'''

nested_folder = r'''
local Crate, Folder = make_crate(1, 10, false)
local Nested = Crate:AddChild(Instance.new("Model", "Nested"))
local Value = Nested:AddChild(Instance.new("ObjectValue", "ChestFolderValue"))
Value.Value = Folder
table.insert(tagged["team-crate"], Crate)
controls["AutoFeed.Range"].Value = 20
controls["AutoFeed.Delay"].Value = 0
start_module("AutoFeed", 4)
assert_equal(#calls.observations, 0, "nested ChestFolderValue must not be selected")
assert_equal(#calls.gives, 0, "nested crate must not be fed")
'''

range_cap = r'''
local Far, FarFolder = make_crate(1, 21)
local Near, NearFolder = make_crate(1, 20)
tagged["team-crate"] = {Far, Near}
local Tool = Instance.new("Tool", "iron")
Tool.Parent = {}
Store.inventory.inventory.items = {{tool = Tool, itemType = "iron", amount = 1}}
controls["AutoFeed.Range"].Value = 500
controls["AutoFeed.Delay"].Value = 0
controls["AutoFeed.Minimum"].Value = 1
controls["AutoFeed.Notify"].Enabled = false
behavior.on_observe = function(FolderArg)
    if FolderArg then
        observed_value.Value = FolderArg
    end
end
behavior.on_give = function(_, GivenTool)
    GivenTool.Parent = nil
end
start_module("AutoFeed", 9)
assert_equal(#calls.gives, 1, "the 20-stud crate should be selected")
assert(calls.gives[1].Folder == NearFolder, "a 21-stud crate must be skipped with a stale range value")
assert(calls.gives[1].Folder ~= FarFolder, "range must be capped at the native chest distance")
'''

item_aliases = r'''
local Crate, Folder = make_crate(1, 10)
table.insert(tagged["team-crate"], Crate)
observed_value.Value = Folder
local ItemTypes = {"iron", "emerald", "pie", "golden_apple", "apple"}
Store.inventory.inventory.items = {}
for _, ItemType in ItemTypes do
    local Tool = Instance.new("Tool", ItemType)
    Tool.Parent = {}
    table.insert(Store.inventory.inventory.items, {tool = Tool, itemType = ItemType, amount = 1})
end
controls["AutoFeed.Range"].Value = 20
controls["AutoFeed.Delay"].Value = 0
controls["AutoFeed.Minimum"].Value = 1
controls["AutoFeed.Notify"].Enabled = false
behavior.on_give = function(_, GivenTool)
    GivenTool.Parent = nil
end
start_module("AutoFeed", 12)
assert_equal(#calls.gives, 5, "all five native item ids should feed through the friendly defaults")
local fed = {}
for _, Call in calls.gives do fed[Call.Tool.Name] = true end
for _, ItemType in ItemTypes do
    assert(fed[ItemType], "missing direct transfer for " .. ItemType)
end
'''

health_alias = r'''
local Crate, Folder = make_crate(1, 10)
table.insert(tagged["team-crate"], Crate)
observed_value.Value = Folder
local HealthTool = Instance.new("Tool", "apple")
HealthTool.Parent = {}
local GoldenTool = Instance.new("Tool", "golden_apple")
GoldenTool.Parent = {}
Store.inventory.inventory.items = {
    {tool = HealthTool, itemType = "apple", amount = 1},
    {tool = GoldenTool, itemType = "golden_apple", amount = 1},
}
controls["AutoFeed.Items"].ListEnabled = {"health_apple"}
controls["AutoFeed.Range"].Value = 20
controls["AutoFeed.Delay"].Value = 0
controls["AutoFeed.Minimum"].Value = 1
controls["AutoFeed.Notify"].Enabled = false
behavior.on_give = function(_, GivenTool)
    GivenTool.Parent = nil
end
start_module("AutoFeed", 12)
assert_equal(#calls.gives, 1, "health_apple must not select golden apples")
assert(calls.gives[1].Tool == HealthTool, "health_apple should select the native apple item")
assert(GoldenTool.Parent ~= nil, "golden apple must remain in inventory")
'''

bee_scan = r'''
controls["AutoBeekeeper.Collect Range"].Value = 500
controls["AutoBeekeeper.Collect delay"].Value = 0
controls["AutoBeekeeper.Auto Switch"].Enabled = false
controls["AutoBeekeeper.Limit to item"].Enabled = false
controls["AutoBeekeeper.Deposit bees"].Enabled = false
controls["AutoBeekeeper.Collect bees"].Enabled = true
local Bee1 = make_bee("model-bee", "wrong-root", 500)
local Bee2 = make_bee(nil, "root-bee", 200)
tagged["bee"] = {Bee1, Bee2}
item_registry["bee_net"] = {tool = Instance.new("Tool", "bee_net")}
bedwars.Knit = {Controllers = {BeeNetController = {trigger = function()
    error("controller must not be required for direct pickup")
end}}}
start_module("AutoBeekeeper", 2)
assert_equal(#calls.pickups, 2, "both in-range bees should use direct pickup")
assert_equal(#calls.fallback_pickups, 0, "direct remote should not need fallback")
local ids = {}
for _, Data in calls.pickups do ids[Data.beeId] = true end
assert(ids["model-bee"] and ids["root-bee"], "model and root bee ids must be delivered")
'''

bee_fallback = r'''
controls["AutoBeekeeper.Collect Range"].Value = 500
controls["AutoBeekeeper.Collect delay"].Value = 0
controls["AutoBeekeeper.Auto Switch"].Enabled = false
controls["AutoBeekeeper.Limit to item"].Enabled = false
controls["AutoBeekeeper.Deposit bees"].Enabled = false
local Bee = make_bee(nil, "fallback-bee", 100)
tagged["bee"] = {Bee}
item_registry["bee_net"] = {tool = Instance.new("Tool", "bee_net")}
behavior.client_pickup_error = true
start_module("AutoBeekeeper", 2)
assert_equal(#calls.pickups, 0, "failed client getter should not send direct pickup")
assert_equal(#calls.fallback_pickups, 1, "handler remote fallback should send pickup")
assert_equal(calls.fallback_pickups[1].beeId, "fallback-bee", "fallback payload mismatch")
'''

bee_send_fallback = r'''
controls["AutoBeekeeper.Collect Range"].Value = 500
controls["AutoBeekeeper.Collect delay"].Value = 0
controls["AutoBeekeeper.Auto Switch"].Enabled = false
controls["AutoBeekeeper.Limit to item"].Enabled = false
controls["AutoBeekeeper.Deposit bees"].Enabled = false
local Bee = make_bee(nil, "send-fallback-bee", 100)
tagged["bee"] = {Bee}
item_registry["bee_net"] = {tool = Instance.new("Tool", "bee_net")}
behavior.pickup_send_error = true
start_module("AutoBeekeeper", 2)
assert_equal(#calls.pickups, 0, "a throwing direct send should not be counted")
assert_equal(#calls.fallback_pickups, 1, "a send failure should try the handler remote")
assert_equal(calls.fallback_pickups[1].beeId, "send-fallback-bee", "send fallback payload mismatch")
'''


def extract_block(source, marker):
    position = source.index(marker)
    start = source.rfind("Run(function()", 0, position)
    end = source.find("\nRun(function()", position)
    assert start >= 0 and end >= 0, marker
    return source[start:end]


SCENARIOS = {
    "feed": ("local AutoFeed", normal_feed),
    "fallback": ("local AutoFeed", fallback_feed),
    "different": ("local AutoFeed", different_observation),
    "nested": ("local AutoFeed", nested_folder),
    "range-cap": ("local AutoFeed", range_cap),
    "item-aliases": ("local AutoFeed", item_aliases),
    "health-alias": ("local AutoFeed", health_alias),
    "bee": ("local AutoBee", bee_scan),
    "bee-fallback": ("local AutoBee", bee_fallback),
    "bee-send-fallback": ("local AutoBee", bee_send_fallback),
}


def run_scenario(luau, directory, source_path, name, marker, scenario):
    source = source_path.read_text()
    lua = PRELUDE + "\n" + extract_block(source, marker) + "\n" + scenario
    lua += "\nprint(\"PASS " + name + "\")\n"
    path = directory / (source_path.parent.parent.name + "-" + name + ".lua")
    path.write_text(lua)
    result = subprocess.run([luau, str(path)], text=True, capture_output=True)
    if result.returncode:
        print(result.stdout, end="")
        print(result.stderr, end="")
        raise RuntimeError(f"{source_path}: {name} failed")
    print(f"{source_path.relative_to(ROOT)}: {name} passed")


def main():
    luau = os.environ.get("LUAU") or shutil.which("luau")
    if not luau:
        raise SystemExit("Set LUAU to a Luau CLI (the test harness needs a Lua VM)")
    sources = [
        ROOT / "src/games/6872274481.lua",
        ROOT / "default-cakeware/games/6872274481.lua",
    ]
    with tempfile.TemporaryDirectory(prefix="cakeware-bedwars-tests-") as temp:
        directory = Path(temp)
        for source in sources:
            for name, (marker, scenario) in SCENARIOS.items():
                run_scenario(luau, directory, source, name, marker, scenario)
    print(f"PASS: {len(sources) * len(SCENARIOS)} mocked BedWars scenarios")


if __name__ == "__main__":
    main()
