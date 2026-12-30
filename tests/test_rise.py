"""Runtime tests for rise-bedwars.lua (standalone Rise-for-BedWars client).

Runs the real client chunk under a mocked Roblox runtime (Lua via lupa).
Run:  python3 tests/test_rise.py
Needs: pip install lupa   (or set LUAU=/path/to/luau to use a Luau binary instead)

The mock implements just enough Roblox (Instance tree, signals, Vector3/CFrame/
Color3/UDim2, Humanoid, Players, UIS, TweenService, executor file globals) for
the client to build its GUI, and the driver then exercises: GUI toggle,
search filter, Kill Aura swinging, Sprint WalkSpeed, theme switching,
`.` commands, bind capture and config save/load round-trip.
"""

import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CLIENT = ROOT / "rise-bedwars.lua"

PRELUDE = r"""
-- ===================== Mock Roblox runtime =====================
warn = print
loadstring = load
shared = {}
MockFiles = {}
MockMouseClicks = 0
MockRightClicks = 0
MockKeys = {}
MockMouseLocation = nil -- set after Vector2 exists
MockNow = 0

local scheduled = {}
task = {}
function task.wait(sec)
    MockNow = MockNow + (sec or 0)
    -- fire due delayed callbacks
    local due = {}
    for i = #scheduled, 1, -1 do
        if scheduled[i].at <= MockNow then
            table.insert(due, scheduled[i].fn)
            table.remove(scheduled, i)
        end
    end
    for i = #due, 1, -1 do due[i]() end
    return 0
end
function task.spawn(fn, ...)
    local args = {...}
    local unpackFn = table.unpack or unpack
    local ok, err = pcall(function() return fn(unpackFn(args)) end)
    if not ok then error(err) end
    return true
end
task.defer = task.spawn
function task.delay(sec, fn)
    table.insert(scheduled, { at = MockNow + sec, fn = fn })
    return true
end
function task.cancel() end
tick = function() return MockNow end
if table.find == nil then
    table.find = function(t, v, init)
        for i = init or 1, #t do if t[i] == v then return i end end
        return nil
    end
end

-- Vector3
Vector3 = {}
Vector3.__index = Vector3
local function vec3raw(x, y, z)
    return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, Vector3)
end
function Vector3.new(x, y, z) return vec3raw(x, y, z) end
function Vector3.__add(a, b) return vec3raw(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function Vector3.__sub(a, b) return vec3raw(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function Vector3.__mul(a, b)
    if type(a) == "table" and type(b) == "number" then return vec3raw(a.X*b, a.Y*b, a.Z*b) end
    if type(b) == "table" and type(a) == "number" then return vec3raw(b.X*a, b.Y*a, b.Z*a) end
    return vec3raw(a*b, a*b, a*b)
end
Vector3.__div = function(a, b) return vec3raw(a.X/b, a.Y/b, a.Z/b) end
function Vector3.__unm(a) return vec3raw(-a.X, -a.Y, -a.Z) end
function Vector3.__eq(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end
setmetatable(Vector3, Vector3) -- placeholder replaced below
local Vec3MT = getmetatable(Vector3) or {}
Vector3.__index = function(self, k)
    if k == "Magnitude" then return math.sqrt(self.X*self.X + self.Y*self.Y + self.Z*self.Z) end
    if k == "Unit" then local m = math.sqrt(self.X*self.X + self.Y*self.Y + self.Z*self.Z); if m < 1e-9 then return vec3raw(0,0,0) end; return vec3raw(self.X/m, self.Y/m, self.Z/m) end
    if k == "Zero" then return vec3raw(0,0,0) end
    if k == "Dot" then return function(_, other) return self.X*other.X + self.Y*other.Y + self.Z*other.Z end end
    if k == "Cross" then return function(_, o) return vec3raw(self.Y*o.Z - self.Z*o.Y, self.Z*o.X - self.X*o.Z, self.X*o.Y - self.Y*o.X) end end
    if k == "Lerp" then return function(_, o, a) return vec3raw(self.X + (o.X-self.X)*a, self.Y + (o.Y-self.Y)*a, self.Z + (o.Z-self.Z)*a) end end
    return rawget(Vector3, k)
end
Vector3.__add = function(a, b) return vec3raw(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
Vector3.__sub = function(a, b) return vec3raw(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
Vector3.__mul = function(a, b)
    if type(a) == "table" and type(b) == "number" then return vec3raw(a.X*b, a.Y*b, a.Z*b) end
    if type(b) == "table" and type(a) == "number" then return vec3raw(b.X*a, b.Y*a, b.Z*a) end
    return nil
end
Vector3.__unm = function(a) return vec3raw(-a.X, -a.Y, -a.Z) end
Vector3.__eq = function(a, b) return a.X == b.X and a.Y == b.Y and a.Z == b.Z end

-- Vector2
Vector2 = {}
local function vec2raw(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, Vector2) end
function Vector2.new(x, y) return vec2raw(x, y) end
Vector2.__index = Vector2
Vector2.__add = function(a, b) return vec2raw(a.X + b.X, a.Y + b.Y) end
Vector2.__sub = function(a, b) return vec2raw(a.X - b.X, a.Y - b.Y) end
Vector2.__mul = function(a, b)
    if type(a) == "table" and type(b) == "number" then return vec2raw(a.X*b, a.Y*b) end
    return nil
end
Vector2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
MockMouseLocation = vec2raw(400, 300)

-- UDim / UDim2
UDim = {}
function UDim.new(s, o) return setmetatable({ Scale = s or 0, Offset = o or 0 }, UDim) end
UDim2 = {}
local function udim2raw(xs, xo, ys, yo)
    return setmetatable({ X = UDim.new(xs, xo), Y = UDim.new(ys, yo) }, UDim2)
end
function UDim2.new(a, b, c, d)
    if type(a) == "table" then return a end -- already a UDim-ish
    return udim2raw(a or 0, b or 0, c or 0, d or 0)
end
function UDim2.fromScale(x, y) return udim2raw(x, 0, y, 0) end
function UDim2.fromOffset(x, y) return udim2raw(0, x, 0, y) end
UDim2.__index = UDim2

-- Color3
Color3 = {}
local function colorraw(r, g, b) return setmetatable({ R = r, G = g, B = b }, Color3) end
function Color3.new(r, g, b) return colorraw(r or 0, g or 0, b or 0) end
function Color3.fromRGB(r, g, b) return colorraw((r or 0)/255, (g or 0)/255, (b or 0)/255) end
function Color3.fromHSV(h, s, v)
    local c = v * s
    local x = c * (1 - math.abs(((h * 6) % 6) - 3) + 1) -- rough; only used for themes
    local m = v - c
    local sector = math.floor(h * 6) % 6
    local r, g, b = 0, 0, 0
    if sector == 0 then r, g, b = c, x, 0
    elseif sector == 1 then r, g, b = x, c, 0
    elseif sector == 2 then r, g, b = 0, c, x
    elseif sector == 3 then r, g, b = 0, x, c
    elseif sector == 4 then r, g, b = x, 0, c
    else r, g, b = c, 0, x end
    return colorraw(r + m, g + m, b + m)
end
function Color3.__index(self, k)
    if k == "Lerp" then
        return function(_, other, t) return colorraw(self.R + (other.R - self.R)*t, self.G + (other.G - self.G)*t, self.B + (other.B - self.B)*t) end
    end
    if k == "ToHSV" then
        return function(_) return 0.58, 0.8, math.max(self.R, self.G, self.B) end
    end
    return rawget(Color3, k)
end
Color3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end

-- CFrame
CFrame = {}
local function cfrraw(pos, look)
    local dir = look or vec3raw(0, 0, -1)
    if look and pos then dir = (look - pos).Unit end
    local right = vec3raw(-dir.Z, 0, dir.X)
    if right.Magnitude < 1e-9 then right = vec3raw(1, 0, 0) end
    return setmetatable({ Position = pos or vec3raw(0,0,0), LookVector = dir, RightVector = right, UpVector = vec3raw(0,1,0) }, CFrame)
end
function CFrame.new(a, b)
    if type(a) == "number" then return cfrraw(vec3raw(a, b or 0, 0), nil) end
    if b ~= nil then return cfrraw(a, b) end
    return cfrraw(a, nil)
end
function CFrame.lookAt(a, b) return cfrraw(a, b) end
function CFrame.Angles(x, y, z) return cfrraw(vec3raw(0,0,0), vec3raw(-math.sin(y or 0), 0, -math.cos(y or 0))) end
CFrame.__mul = function(self, other)
    if type(other) == "table" and other.Position ~= nil then
        return cfrraw(self.Position, self.Position + (other.LookVector or vec3raw(0,0,-1)))
    end
    return self
end
CFrame.__add = function(self, vec) return cfrraw(self.Position + vec, self.Position + self.LookVector) end
CFrame.__index = function(self, k)
    if k == "Lerp" then
        return function(_, other, t)
            local p = self.Position + (other.Position - self.Position) * t
            local l = self.LookVector + (other.LookVector - self.LookVector) * t
            return cfrraw(p, p + l)
        end
    end
    if k == "VectorToObjectSpace" then return function(_, v) return v end end
    if k == "ToEulerAnglesYXZ" then return function(_) return 0, 0, 0 end end
    return rawget(CFrame, k)
end

-- Enum
local enumCache = {}
Enum = setmetatable({}, { __index = function(self, cat)
    local c = enumCache[cat]
    if c == nil then
        c = setmetatable({}, { __index = function(cc, k)
            local v = rawget(cc, k)
            if v == nil then v = { Name = k, _cat = cat }; rawset(cc, k, v) end
            return v
        end })
        enumCache[cat] = c
    end
    return c
end })

TweenInfo = {}
function TweenInfo.new(t, ...) return { Time = t } end
NumberSequence = {}
function NumberSequence.new(v) return { Value = v } end
NumberSequenceKeypoint = {}
function NumberSequenceKeypoint.new(t, v) return { Time = t, Value = v } end
Rect = {}
function Rect.new(a, b, c, d) return {} end
RaycastParams = {}
function RaycastParams.new() return { FilterDescendantsInstances = {} } end

-- Signals
local SIGNAL_NAMES = {
    InputBegan = true, InputChanged = true, InputEnded = true,
    MouseButton1Click = true, MouseButton2Click = true, MouseEnter = true, MouseLeave = true,
    FocusLost = true, Activated = true, Deactivated = true, DescendantAdded = true,
    CharacterAdded = true, MessageReceived = true, Heartbeat = true, RenderStepped = true,
    Changed = true,
}
local function makeSignal()
    local handlers = {}
    local sig = {}
    function sig:Connect(fn)
        table.insert(handlers, fn)
        local conn = { _fn = fn }
        function conn:Disconnect()
            for i, h in ipairs(handlers) do if h == fn then table.remove(handlers, i) break end end
        end
        return conn
    end
    sig._handlers = handlers
    return sig
end
local function fireSignal(sig, ...)
    if sig == nil or sig._handlers == nil then return end
    local copy = {}
    for _, h in ipairs(sig._handlers) do table.insert(copy, h) end
    for _, h in ipairs(copy) do h(...) end
end

-- Instance
Instance = {}
local PARENT_CLASS = {
    Part = "BasePart", MeshPart = "BasePart", UnionOperation = "BasePart",
    Frame = "GuiObject", TextLabel = "GuiObject", TextButton = "GuiObject", TextBox = "GuiObject",
    ScrollingFrame = "GuiObject", ImageLabel = "GuiObject", ImageButton = "GuiObject",
    ScreenGui = "GuiBase2d", BillboardGui = "GuiBase2d",
    Model = "PVInstance", Tool = "PVInstance",
}
local InstMT = {}
local function isA(inst, cls)
    if inst.ClassName == cls then return true end
    local p = PARENT_CLASS[inst.ClassName]
    while p do
        if p == cls then return true end
        p = PARENT_CLASS[p]
    end
    return false
end
local function collectDescendants(inst, out)
    for _, ch in ipairs(inst._children) do
        table.insert(out, ch)
        collectDescendants(ch, out)
    end
    return out
end
InstMT.__index = function(self, k)
    if type(k) == "string" then
        -- children by name (Instance["child"] indexing)
        for _, ch in ipairs(self._children) do if ch.Name == k then return ch end end
        if SIGNAL_NAMES[k] then
            local sigs = rawget(self, "_signals")
            if sigs == nil then sigs = {}; rawset(self, "_signals", sigs) end
            if sigs[k] == nil then sigs[k] = makeSignal() end
            return sigs[k]
        end
        if k == "AbsoluteSize" then return vec2raw(1280, 720) end
        if k == "AbsolutePosition" then return vec2raw(100, 100) end
        if k == "AbsoluteContentSize" then return vec2raw(0, 0) end
    end
    return nil
end
InstMT.__newindex = function(self, k, v)
    if k == "Parent" then
        local old = rawget(self, "_parent")
        if old then
            for i, ch in ipairs(old._children) do if ch == self then table.remove(old._children, i) break end end
        end
        rawset(self, "_parent", v)
        if v ~= nil and v._children ~= nil then table.insert(v._children, self) end
    else
        rawset(self, k, v)
    end
end
local InstMethods = {}
function Instance.new(class)
    local inst = setmetatable({ ClassName = class, Name = class, _children = {}, _parent = nil, _attrs = {}, _destroyed = false }, InstMT)
    -- methods as raw fields (looked up before __index children search? fields win over metatable __index)
    inst.Destroy = function(self2) self2._destroyed = true; local p = self2.Parent; if p then for i, ch in ipairs(p._children) do if ch == self2 then table.remove(p._children, i) break end end end; rawset(self2, "_parent", nil) end
    inst.GetChildren = function(self2) local o = {}; for _, c in ipairs(self2._children) do table.insert(o, c) end; return o end
    inst.GetDescendants = function(self2) return collectDescendants(self2, {}) end
    inst.FindFirstChild = function(self2, name) for _, c in ipairs(self2._children) do if c.Name == name then return c end end; return nil end
    inst.FindFirstChildOfClass = function(self2, cls) for _, c in ipairs(self2._children) do if isA(c, cls) then return c end end; return nil end
    inst.FindFirstChildWhichIsA = function(self2, cls, rec)
        for _, c in ipairs(self2._children) do if isA(c, cls) then return c end end
        if rec then for _, c in ipairs(self2._children) do local r = c:FindFirstChildWhichIsA(cls, true); if r then return r end end end
        return nil
    end
    inst.FindFirstAncestorOfClass = function(self2, cls) local p = self2.Parent; while p do if isA(p, cls) then return p end; p = p.Parent end; return nil end
    inst.IsA = function(self2, cls) return isA(self2, cls) end
    inst.IsDescendantOf = function(self2, anc) local p = self2.Parent; while p do if p == anc then return true end; p = p.Parent end; return false end
    inst.WaitForChild = function(self2, name) local c = self2:FindFirstChild(name); if c then return c end; local n = Instance.new("Folder"); n.Name = name; n.Parent = self2; return n end
    inst.GetAttribute = function(self2, name) return self2._attrs[name] end
    inst.SetAttribute = function(self2, name, v) self2._attrs[name] = v end
    inst.CaptureFocus = function() end
    inst.GetPropertyChangedSignal = function(self2, prop)
        local sigs = rawget(self2, "_signals") or {}; rawset(self2, "_signals", sigs)
        sigs["prop:" .. prop] = sigs["prop:" .. prop] or makeSignal()
        return sigs["prop:" .. prop]
    end
    inst.Clone = function(self2) local n = Instance.new(self2.ClassName); n.Name = self2.Name; return n end
    return inst
end

local function svcInstance(name)
    local inst = Instance.new(name)
    inst.Name = name
    return inst
end

-- Services
local PlayersSvc = svcInstance("Players")
local UIS = svcInstance("UserInputService")
UIS.IsKeyDown = function(self, code) return MockKeys[code.Name] == true end
UIS.IsMouseButtonPressed = function(self, input) return MockKeys["__mouse_" .. tostring(input.Name)] == true end
UIS.GetMouseLocation = function() return MockMouseLocation end
UIS.GetMouseDelta = function() return vec2raw(0, 0) end
UIS.GetFocusedTextBox = function() return nil end
local RunSvc = svcInstance("RunService")
local TweenSvc = svcInstance("TweenService")
TweenSvc.Create = function(self, obj, info, goal)
    local tw = {}
    function tw.Play(_)
        -- apply goal immediately (mock tween)
        for k, v in pairs(goal) do pcall(function() obj[k] = v end) end
    end
    return tw
end
local HttpSvc = svcInstance("HttpService")
-- deliberately no JSONEncode/Decode: Rise must fall back to its own serializer
local LightingSvc = svcInstance("Lighting")
LightingSvc.Brightness = 1; LightingSvc.Ambient = Color3.fromRGB(0,0,0); LightingSvc.OutdoorAmbient = Color3.fromRGB(0,0,0)
LightingSvc.FogEnd = 1000; LightingSvc.FogStart = 0; LightingSvc.ClockTime = 12
local CoreGuiSvc = svcInstance("CoreGui")
local RSSvc = svcInstance("ReplicatedStorage")

local WorkspaceSvc = svcInstance("Workspace")
local camera = {
    CFrame = CFrame.lookAt(Vector3.new(0, 12, 0), Vector3.new(6, 10, 0)),
    FieldOfView = 70,
    CameraType = Enum.CameraType.Custom,
    CameraSubject = nil,
    ViewportSize = Vector2.new(1280, 720),
}
function camera.WorldToViewportPoint(self, pos) return Vector3.new(640, 360, 1) end
WorkspaceSvc.CurrentCamera = camera
WorkspaceSvc.Raycast = function() return nil end

-- Players / characters
local function makeCharacter(name, rootPos, health)
    local char = Instance.new("Model"); char.Name = name
    local hum = Instance.new("Humanoid"); hum.Name = "Humanoid"
    hum.Health = health or 100; hum.MaxHealth = 100; hum.WalkSpeed = 16; hum.JumpPower = 50; hum.HipHeight = 2
    hum.FloorMaterial = Enum.Material.Ground; hum.MoveDirection = Vector3.new(0, 0, 0); hum.Jump = false
    hum.PlatformStand = false; hum.AutoRotate = true
    hum.EquipTool = function(self, tool) tool.Parent = char end
    local root = Instance.new("Part"); root.Name = "HumanoidRootPart"; root.Position = rootPos
    root.AssemblyLinearVelocity = Vector3.new(0, 0, 0); root.CFrame = CFrame.lookAt(rootPos, rootPos + Vector3.new(1, 0, 0))
    root.CanCollide = true
    local head = Instance.new("Part"); head.Name = "Head"; head.Position = rootPos + Vector3.new(0, 2, 0); head.CanCollide = true
    hum.Parent = char; root.Parent = char; head.Parent = char
    return char, hum, root
end

local LocalPlayerChar, LocalHum, LocalRoot = makeCharacter("Commander", Vector3.new(0, 10, 0), 100)
local EnemyChar, EnemyHum, EnemyRoot = makeCharacter("Enemy1", Vector3.new(6, 10, 0), 80)

local LocalPlayer = Instance.new("Player"); LocalPlayer.Name = "Commander"; LocalPlayer.DisplayName = "Commander"
LocalPlayer.UserId = 1; LocalPlayer.Character = LocalPlayerChar; LocalPlayer.Team = nil
LocalPlayer.TeamColor = { Name = "White" }
LocalPlayer.GetNetworkPing = function() return 0.042 end
LocalPlayer.LoadCharacter = function() end
local backpack = Instance.new("Folder"); backpack.Name = "Backpack"; backpack.Parent = LocalPlayer
LocalPlayer.PlayerGui = Instance.new("PlayerGui")

local Enemy = Instance.new("Player"); Enemy.Name = "Enemy1"; Enemy.DisplayName = "Enemy1"
Enemy.UserId = 2; Enemy.Character = EnemyChar; Enemy.Team = nil; Enemy.TeamColor = { Name = "White" }

PlayersSvc.LocalPlayer = LocalPlayer
PlayersSvc.GetPlayers = function() return { LocalPlayer, Enemy } end
camera.CameraSubject = LocalHum

local services = {
    Players = PlayersSvc, UserInputService = UIS, RunService = RunSvc, TweenService = TweenSvc,
    HttpService = HttpSvc, Lighting = LightingSvc, CoreGui = CoreGuiSvc, ReplicatedStorage = RSSvc,
    Workspace = WorkspaceSvc, TextChatService = svcInstance("TextChatService"),
}
local vu = { clicks = 0 }
vu.Button1Down = function() vu.clicks = vu.clicks + 1 end
vu.Button1Up = function() end
vu.Button2Down = function() end
vu.Button2Up = function() end
vu.CaptureController = function() end
services.VirtualUser = vu

game = { PlaceId = 6872274481 }
function game.GetService(self, name)
    local s = services[name]
    if s == nil then s = svcInstance(name); services[name] = s end
    return s
end
workspace = WorkspaceSvc

-- a bed + chest + dropped item in the world for ESP/BedPlates scans
local bedModel = Instance.new("Model"); bedModel.Name = "Bed"
local bedPart = Instance.new("Part"); bedPart.Name = "Bed"; bedPart.Position = Vector3.new(14, 10, 0)
bedPart.Parent = bedModel; bedModel.Parent = WorkspaceSvc
local woolPart = Instance.new("Part"); woolPart.Name = "WoolBlock"; woolPart.Position = Vector3.new(14.5, 10, 0); woolPart.Parent = WorkspaceSvc
local chestModel = Instance.new("Model"); chestModel.Name = "Chest"
local chestPart = Instance.new("Part"); chestPart.Name = "Chest"; chestPart.Position = Vector3.new(-8, 10, 0)
chestPart.Parent = chestModel; chestModel.Parent = WorkspaceSvc
local dropTool = Instance.new("Tool"); dropTool.Name = "Diamond"; dropTool.Parent = WorkspaceSvc

-- executor globals
writefile = function(path, contents) MockFiles[path] = contents end
readfile = function(path) return MockFiles[path] end
isfile = function(path) return MockFiles[path] ~= nil end
isfolder = function() return true end
makefolder = function() end
listfiles = function() local o = {}; for p in pairs(MockFiles) do table.insert(o, p) end; return o end
delfile = function(path) MockFiles[path] = nil end
getgenv = function() return _G end
mouseclick = function() MockMouseClicks = MockMouseClicks + 1 end
mouse2click = function() MockRightClicks = MockRightClicks + 1 end

-- test helpers exposed to the driver
Mock = {
    UIS = UIS, RunService = RunSvc, LocalHum = LocalHum, LocalRoot = LocalRoot,
    Enemy = Enemy, EnemyHum = EnemyHum, EnemyRoot = EnemyRoot, Vu = vu,
    Fire = fireSignal, SignalOf = function(obj, name) return obj[name] end,
}
"""

DRIVER = r"""
-- ===================== Driver =====================
local function check(cond, msg)
    if not cond then error("ASSERT FAILED: " .. msg) end
    print("ok - " .. msg)
end

check(Rise ~= nil, "Rise global returned by chunk")
check(shared.RiseClient == Rise, "shared.RiseClient registered")
check(#Rise.Modules == 54, "54 native modules registered (got " .. #Rise.Modules .. ")")
check(#Rise.Themes == 38, "38 themes (got " .. #Rise.Themes .. ")")
check(Rise.ScreenGui ~= nil, "ScreenGui built")
check(Rise.Cards["Kill Aura"] ~= nil, "Kill Aura card built")
check(Rise.Cards["Sprint"] ~= nil, "Sprint card built")
check(Rise.WindowFrame.Visible == false, "GUI starts closed")

-- GUI toggle via RightShift InputBegan
local function fireKey(keyEnum)
    Mock.Fire(Mock.UIS.InputBegan, { UserInputType = Enum.UserInputType.Keyboard, KeyCode = keyEnum }, false)
end
fireKey(Enum.KeyCode.RightShift)
check(Rise.WindowFrame.Visible == true, "RightShift opens GUI")
fireKey(Enum.KeyCode.RightShift)
check(Rise.WindowFrame.Visible == false, "RightShift closes GUI")

-- Search filter
Rise.SearchBox.Text = "kill"
Mock.Fire(Rise.SearchBox:GetPropertyChangedSignal("Text"))
check(Rise.Cards["Kill Aura"].Frame.Visible == true, "search 'kill' shows Kill Aura")
check(Rise.Cards["Sprint"].Frame.Visible == false, "search 'kill' hides Sprint")
check(Rise.PageTitle.Text == "Search", "search title shows")
Rise.SearchBox.Text = ""
Mock.Fire(Rise.SearchBox:GetPropertyChangedSignal("Text"))
check(Rise.Cards["Kill Aura"].Frame.Visible == true and Rise.Cards["Sprint"].Frame.Visible == false, "empty search restores Combat category")

-- Sprint walkspeed via heartbeat
local sprint = Rise.ModulesByName["Sprint"]
Rise.SetEnabled("Sprint", true, true)
Mock.LocalHum.MoveDirection = Vector3.new(0, 0, 1)
Mock.Fire(Mock.RunService.Heartbeat, 0.016)
check(Mock.LocalHum.WalkSpeed == 24, "Sprint sets WalkSpeed 24 (got " .. tostring(Mock.LocalHum.WalkSpeed) .. ")")
Rise.SetEnabled("Sprint", false, true)
Mock.Fire(Mock.RunService.Heartbeat, 0.016)
check(Mock.LocalHum.WalkSpeed == 16, "Sprint off restores WalkSpeed 16 (got " .. tostring(Mock.LocalHum.WalkSpeed) .. ")")

-- Kill Aura swings at the enemy in front of the camera
local aura = Rise.ModulesByName["Kill Aura"]
aura.Values["Reaction Time"] = 0
Rise.SetEnabled("Kill Aura", true, true)
local before = MockMouseClicks
Mock.Fire(Mock.RunService.Heartbeat, 0.016)
Mock.Fire(Mock.RunService.Heartbeat, 0.016)
check(MockMouseClicks > before, "Kill Aura swings (clicks " .. before .. " -> " .. MockMouseClicks .. ")")
check(Rise.Runtime.CurrentTarget == Mock.Enemy, "Kill Aura targets the enemy")

check(Rise.IsEnabled("Interface") == true, "Interface HUD on by default")

-- Target HUD: Rise-style card on the aura target (headshot, @user, HP, distance, held item, combo)
-- HudTick throttles to 10Hz on os.clock(); burn a little CPU so the mock passes the throttle.
local function pumpHud()
    local t0 = os.clock()
    while os.clock() - t0 < 0.12 do end
    Mock.Fire(Mock.RunService.Heartbeat, 0.016)
end
local sword = Instance.new("Tool"); sword.Name = "Wooden Sword"; sword.Parent = Mock.Enemy.Character
Rise.SetEnabled("Target Info", true, true)
Rise.Runtime.Combo = 3
pumpHud()
check(Rise.HUDTarget ~= nil and Rise.HUDTarget.Visible == true, "Target HUD visible while Kill Aura is on the enemy")
check(Rise.HUDTargetName.Text == "Enemy1", "Target HUD shows target name (got " .. tostring(Rise.HUDTargetName.Text) .. ")")
check(Rise.HUDTargetUser ~= nil and Rise.HUDTargetUser.Text == "@Enemy1", "Target HUD shows @username (got " .. tostring(Rise.HUDTargetUser and Rise.HUDTargetUser.Text) .. ")")
check(Rise.HUDTargetHead ~= nil and string.find(Rise.HUDTargetHead.Image or "", "AvatarHeadShot", 1, true) ~= nil and string.find(Rise.HUDTargetHead.Image or "", "id=2", 1, true) ~= nil, "Target HUD headshot uses enemy UserId (got " .. tostring(Rise.HUDTargetHead and Rise.HUDTargetHead.Image) .. ")")
check(string.find(Rise.HUDTargetInfo.Text or "", "80 / 100 HP", 1, true) ~= nil, "Target HUD shows HP (got " .. tostring(Rise.HUDTargetInfo.Text) .. ")")
check(string.find(Rise.HUDTargetInfo.Text or "", "6m", 1, true) ~= nil, "Target HUD shows distance (got " .. tostring(Rise.HUDTargetInfo.Text) .. ")")
check(string.find(Rise.HUDTargetInfo.Text or "", "Wooden Sword", 1, true) ~= nil, "Target HUD shows held item (got " .. tostring(Rise.HUDTargetInfo.Text) .. ")")
check(string.find(Rise.HUDTargetCombo.Text or "", "Combo x", 1, true) ~= nil, "Target HUD shows combo (got " .. tostring(Rise.HUDTargetCombo.Text) .. ")")
local targetInfoMod = Rise.ModulesByName["Target Info"]
targetInfoMod.Values["Show Health"] = false
pumpHud()
check(string.find(Rise.HUDTargetInfo.Text or "", "HP", 1, true) == nil, "Target HUD respects Show Health off")
targetInfoMod.Values["Show Health"] = true
Rise.SetEnabled("Target Info", false, true)
Rise.SetEnabled("Kill Aura", false, true)

-- ESP creates a box on the enemy
Rise.SetEnabled("ESP", true, true)
Rise.SetEnabled("Name Tags", true, true)
Mock.Fire(Mock.RunService.Heartbeat, 0.016)
local foundBox = false
for _, child in ipairs(Mock.Enemy.Character:GetChildren()) do
    if child.Name == "RiseESP" then foundBox = true end
end
check(foundBox, "ESP billboard created on enemy character")
Rise.SetEnabled("ESP", false, true)
Rise.SetEnabled("Name Tags", false, true)

-- Bed ESP + Bed Plates use the mocked world
Rise.SetEnabled("Bed Plates", true, true)
Mock.Fire(Mock.RunService.Heartbeat, 0.016)
check(Rise.Runtime.BedPlatesText ~= nil and string.find(Rise.Runtime.BedPlatesText, "Bed Plates") ~= nil, "BedPlates computed: " .. tostring(Rise.Runtime.BedPlatesText))
Rise.SetEnabled("Bed Plates", false, true)

-- Theme switch repaints the window
Rise.SetTheme(Rise.ThemeByName("Blend"), true)
check(Rise.Theme.Name == "Blend", "theme switched to Blend")
check(Rise.WindowFrame.BackgroundColor3 == Rise.Theme.Bg, "window bg follows theme")

-- Commands: toggle, bind, theme, config round-trip
Rise.RunCommand(".toggle sprint")
check(sprint.Enabled == true, ".toggle sprint enables")
Rise.RunCommand(".bind sprint KeyH")
check(sprint.Bind == "KeyH", ".bind sets KeyH (got " .. tostring(sprint.Bind) .. ")")
Rise.RunCommand(".theme nebula")
check(Rise.Theme.Name == "Nebula", ".theme nebula applies")
sprint.Values["Speed"] = 31
Rise.RunCommand(".config save testprof")
check(MockFiles["rise/config-testprof.json"] ~= nil, "config saved to rise/config-testprof.json")
sprint.Values["Speed"] = 99
Rise.RunCommand(".config load testprof")
check(sprint.Values["Speed"] == 31, "config load restores Speed 31 (got " .. tostring(sprint.Values["Speed"]) .. ")")
check(Rise.Theme.Name == "Nebula", "config load restores theme")

-- Bind capture through InputBegan
Rise.CapturingBind = { Mod = sprint, Paint = function() end }
fireKey(Enum.KeyCode.KeyJ)
check(sprint.Bind == "KeyJ", "bind capture sets KeyJ (got " .. tostring(sprint.Bind) .. ")")

-- Friends excluded from targeting
check(Rise.IsEnemy(Mock.Enemy) == true, "enemy is an enemy before friending")
Rise.Friends["enemy1"] = true
check(Rise.IsEnemy(Mock.Enemy) == false, "friend is not targeted")
Rise.Friends["enemy1"] = nil

-- Script API: register a custom module live
Rise.RegisterModuleAPI({ Name = "Test Module", Category = "Utility", Desc = "test", Settings = { { Kind = "Slider", Name = "Power", Min = 1, Max = 10, Default = 3, Unit = "x" } } })
check(Rise.ModulesByName["Test Module"] ~= nil, "script API module registered")
check(Rise.Cards["Test Module"] ~= nil, "script API module card built")

-- QueueSave writes the default profile
Rise.QueueSave()
check(MockFiles["rise/config-default.json"] ~= nil, "QueueSave writes default profile")

-- Self destruct tears everything down
local guiRef = Rise.ScreenGui
local riseRef = Rise
Rise.SelfDestruct()
task.wait(0.5)
check(riseRef.Alive == false, "self destruct marks client dead")
check(guiRef._destroyed == true, "self destruct destroys the ScreenGui")

print("ALL RISE TESTS PASSED")
"""


def run_with_lupa() -> int:
    from lupa import LuaRuntime

    runtime = LuaRuntime(unpack_returned_tuples=True)
    runtime.execute(PRELUDE)
    runtime.execute(CLIENT.read_text(encoding="utf-8"))
    runtime.execute(DRIVER)
    return 0


def run_with_luau(binary: str) -> int:
    combined = PRELUDE + "\n" + CLIENT.read_text(encoding="utf-8") + "\n" + DRIVER
    tmp = ROOT / "tests" / ".rise_test_combined.lua"
    tmp.write_text(combined, encoding="utf-8")
    try:
        result = subprocess.run([binary, str(tmp)], capture_output=True, text=True, timeout=120)
        print(result.stdout)
        print(result.stderr, file=sys.stderr)
        return result.returncode
    finally:
        tmp.unlink(missing_ok=True)


def main() -> int:
    import os

    # builder idempotence: committed single file must equal a fresh build
    before = CLIENT.read_bytes()
    subprocess.run([sys.executable, str(ROOT / "tools" / "build_rise.py")], check=True, capture_output=True)
    after = CLIENT.read_bytes()
    if before != after:
        print("FAIL: rise-bedwars.lua is stale - run python3 tools/build_rise.py", file=sys.stderr)
        return 1
    print("ok - rise-bedwars.lua matches src/rise/sections (builder idempotent)")

    luau = os.environ.get("LUAU")
    if luau:
        return run_with_luau(luau)
    try:
        import lupa  # noqa: F401
    except ImportError:
        print("SKIP runtime driver: install lupa (pip install lupa) or set LUAU=/path/to/luau", file=sys.stderr)
        return 0
    return run_with_luau_lupa()


def run_with_luau_lupa() -> int:
    return run_with_lupa()


if __name__ == "__main__":
    raise SystemExit(main())
