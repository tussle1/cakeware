-- Minimal Roblox/Luau-executor emulation so the cakeware GUI can be built headless.
-- Not a renderer: only enough surface for the GUI code paths to run and fail loudly.

local function class(...)
    local c = {}
    for _, v in {...} do for k, x in pairs(v) do c[k] = x end end
    return c
end

-- Any: swallows unknown reads/arithmetic so stub gaps do not mask real code paths.
local Any
Any = setmetatable({}, {
    __index = function() return Any end,
    __call = function() return Any end,
    __add = function() return Any end,
    __sub = function() return Any end,
    __mul = function() return Any end,
    __div = function() return Any end,
    __mod = function() return Any end,
    __pow = function() return Any end,
    __unm = function() return Any end,
    __concat = function() return "" end,
    __tostring = function() return "" end,
    __len = function() return 0 end,
})

-- ---------------------------------------------------------------------------
-- math types
-- ---------------------------------------------------------------------------
local Vector2 = {}
Vector2.__index = Vector2
function Vector2.new(x, y) return setmetatable({X = x or 0, Y = y or 0, _t = "Vector2"}, Vector2) end
Vector2.zero = Vector2.new(0, 0)
Vector2.one = Vector2.new(1, 1)
function Vector2.__add(a, b) return Vector2.new(a.X + b.X, a.Y + b.Y) end
function Vector2.__sub(a, b) return Vector2.new(a.X - b.X, a.Y - b.Y) end
function Vector2.__mul(a, b)
    if type(a) == "number" then return Vector2.new(a * b.X, a * b.Y) end
    if type(b) == "number" then return Vector2.new(a.X * b, a.Y * b) end
    return Vector2.new(a.X * b.X, a.Y * b.Y)
end
function Vector2.__div(a, b)
    if type(b) == "number" then return Vector2.new(a.X / b, a.Y / b) end
    return Vector2.new(a.X / b.X, a.Y / b.Y)
end
function Vector2.__eq(a, b) return a.X == b.X and a.Y == b.Y end
Vector2.__tostring = function(v) return string.format("%.1f, %.1f", v.X, v.Y) end
getmetatable(Vector2.zero).__index = function(t, k)
    if k == "Magnitude" then return math.sqrt(t.X * t.X + t.Y * t.Y) end
    if k == "Unit" then return Vector2.new(1, 1) end
    return Vector2[k]
end

local Vector3 = {}
Vector3.__index = Vector3
function Vector3.new(x, y, z) return setmetatable({X = x or 0, Y = y or 0, Z = z or 0, _t = "Vector3"}, Vector3) end
Vector3.zero = Vector3.new()
function Vector3.__add(a, b) return Vector3.new(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
function Vector3.__sub(a, b) return Vector3.new(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
function Vector3.__mul(a, b)
    if type(a) == "number" then return Vector3.new(a * b.X, a * b.Y, a * b.Z) end
    return Vector3.new(a.X * b, a.Y * b, a.Z * b)
end
Vector3.__tostring = function(v) return string.format("%.1f, %.1f, %.1f", v.X, v.Y, v.Z) end

local UDim = {}
UDim.__index = UDim
function UDim.new(scale, offset) return setmetatable({Scale = scale or 0, Offset = offset or 0, _t = "UDim"}, UDim) end
function UDim.__add(a, b) return UDim.new(a.Scale + b.Scale, a.Offset + b.Offset) end
UDim.__tostring = function(u) return string.format("{%g, %d}", u.Scale, u.Offset) end

local UDim2 = {}
UDim2.__index = UDim2
function UDim2.__add(a, b) return UDim2.new(a.X.Scale + b.X.Scale, a.X.Offset + b.X.Offset, a.Y.Scale + b.Y.Scale, a.Y.Offset + b.Y.Offset) end
function UDim2.__sub(a, b) return UDim2.new(a.X.Scale - b.X.Scale, a.X.Offset - b.X.Offset, a.Y.Scale - b.Y.Scale, a.Y.Offset - b.Y.Offset) end
function UDim2.__mul(a, b)
  if type(b) == "number" then return UDim2.new(a.X.Scale * b, a.X.Offset * b, a.Y.Scale * b, a.Y.Offset * b) end
  if type(a) == "number" then return UDim2.new(b.X.Scale * a, b.X.Offset * a, b.Y.Scale * a, b.Y.Offset * a) end
  return UDim2.new(a.X.Scale * b.X.Scale, a.X.Offset * b.X.Offset, a.Y.Scale * b.Y.Scale, a.Y.Offset * b.Y.Offset)
end
function UDim2.__tostring(v) return string.format("{%g, %d}, {%g, %d}", v.X.Scale, v.X.Offset, v.Y.Scale, v.Y.Offset) end
function UDim2.new(xs, xo, ys, yo)
    return setmetatable({X = UDim.new(xs or 0, xo or 0), Y = UDim.new(ys or 0, yo or 0), _t = "UDim2"}, UDim2)
end
function UDim2.fromOffset(x, y) return UDim2.new(0, x or 0, 0, y or 0) end
function UDim2.fromScale(x, y) return UDim2.new(x or 0, 0, y or 0, 0) end
UDim2.__tostring = function(u)
    return string.format("%s, %s", tostring(u.X), tostring(u.Y))
end

local Color3 = {}
Color3.__index = Color3
local function c3(r, g, b) return setmetatable({R = r, G = g, B = b, _t = "Color3"}, Color3) end
function Color3.new(r, g, b) return c3(r or 0, g or 0, b or 0) end
function Color3.fromRGB(r, g, b) return c3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255) end
function Color3.fromHex(hex)
    hex = tostring(hex):gsub("#", "")
    if #hex == 3 then hex = hex:gsub(".", "%0%0") end
    return Color3.fromRGB(tonumber(hex:sub(1, 2), 16) or 0, tonumber(hex:sub(3, 4), 16) or 0, tonumber(hex:sub(5, 6), 16) or 0)
end
function Color3.fromHSV(h, s, v)
    local i = math.floor(h * 6)
    local f = h * 6 - i
    local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    local r, g, b
    local m = i % 6
    if m == 0 then r, g, b = v, t, p
    elseif m == 1 then r, g, b = q, v, p
    elseif m == 2 then r, g, b = p, v, t
    elseif m == 3 then r, g, b = p, q, v
    elseif m == 4 then r, g, b = t, p, v
    else r, g, b = v, p, q end
    return c3(r, g, b)
end
function Color3:ToHSV()
    local r, g, b = self.R, self.G, self.B
    local max, min = math.max(r, g, b), math.min(r, g, b)
    local d = max - min
    local h = 0
    if d ~= 0 then
        if max == r then h = ((g - b) / d) % 6
        elseif max == g then h = (b - r) / d + 2
        else h = (r - g) / d + 4 end
        h = h / 6
    end
    return h, max == 0 and 0 or d / max, max
end
function Color3:Lerp(other, alpha)
    return c3(self.R + (other.R - self.R) * alpha, self.G + (other.G - self.G) * alpha, self.B + (other.B - self.B) * alpha)
end
function Color3:ToHex()
    return string.format("%02X%02X%02X", math.floor(self.R * 255 + 0.5), math.floor(self.G * 255 + 0.5), math.floor(self.B * 255 + 0.5))
end
Color3.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
Color3.__tostring = function(v) return string.format("%.3f, %.3f, %.3f", v.R, v.G, v.B) end
getmetatable(c3(0, 0, 0)).__index = function(t, k)
    if k == "R" or k == "G" or k == "B" then return rawget(t, k) end
    return Color3[k]
end

local CFrame = {}
CFrame.__index = CFrame
local function cf(x, y, z)
    local obj = {_t = "CFrame", Position = Vector3.new(x or 0, y or 0, z or 0),
        LookVector = Vector3.new(0, 0, -1), RightVector = Vector3.new(1, 0, 0),
        UpVector = Vector3.new(0, 1, 0), X = x or 0, Y = y or 0, Z = z or 0}
    return setmetatable(obj, CFrame)
end
function CFrame.new(x, y, z)
    if type(x) == "table" and x.X then return cf(x.X, x.Y, x.Z) end
    return cf(x, y, z)
end
function CFrame.Angles(...) return cf(0, 0, 0) end
CFrame.fromEulerAnglesXYZ = CFrame.Angles
CFrame.fromOrientation = CFrame.Angles
CFrame.fromAxisAngle = function() return cf() end
CFrame.lookAt = function(a, b) return cf(a and a.X, a and a.Y, a and a.Z) end
CFrame.identity = cf()
function CFrame.__mul(a, b) return cf(a.X, a.Y, a.Z) end
function CFrame:Lerp(other, alpha) return self end
function CFrame:ToWorldSpace(other) return self end
function CFrame:ToObjectSpace(other) return self end
CFrame.__tostring = function() return "CFrame" end

local Rect = {}
Rect.__index = Rect
function Rect.new(x, y, w, h) return setmetatable({X = x or 0, Y = y or 0, Width = w or 0, Height = h or 0, _t = "Rect"}, Rect) end

local function factory(kind)
    local t = {}
    t.__index = t
    t.new = function(...)
        if kind == "ColorSequenceKeypoint" then return {_t = kind, Time = select(1, ...), Value = select(2, ...)} end
        if kind == "NumberSequenceKeypoint" then return {_t = kind, Time = select(1, ...), Value = select(2, ...), Envelope = select(3, ...) or 0} end
        return {_t = kind, List = {...}, A = select(1, ...), B = select(2, ...)}
    end
    return t
end
local ColorSequenceKeypoint = factory("ColorSequenceKeypoint")
local NumberSequenceKeypoint = factory("NumberSequenceKeypoint")
local NumberSequence = factory("NumberSequence")
local ColorSequence = factory("ColorSequence")
local NumberRange = factory("NumberRange")
local TweenInfo = factory("TweenInfo")

local Font = {}
Font.__index = Font
local function fontObj(family, weight, style)
    return setmetatable({
        _t = "Font",
        Family = family,
        Weight = {Name = weight or "Regular", Value = 400},
        Style = {Name = style or "Normal", Value = 0},
    }, Font)
end
function Font.new(family, weight) return fontObj(family, type(weight) == "string" and weight or "Regular") end
function Font.fromEnum(_, weight) return fontObj("rbxasset://fonts/families/Arial.json", "Regular") end
Font.fromName = Font.new
Font.fromId = function(id) return fontObj("rbxassetid://" .. tostring(id)) end

-- ---------------------------------------------------------------------------
-- Enum: every category/item exists on demand.
-- ---------------------------------------------------------------------------
local EnumItem = {}
EnumItem.__index = EnumItem
EnumItem.__tostring = function(self) return self.Name end

local EnumType = {}
EnumType.__index = function(t, k)
    if k == "GetEnumItems" then return function() return {} end end
    local item = setmetatable({Name = k, Value = 0, EnumType = rawget(t, "__name") or "Enum"}, EnumItem)
    rawset(t, k, item)
    return item
end
local Enum = setmetatable({}, {
    __index = function(t, k)
        local e = setmetatable({__name = k}, EnumType)
        rawset(t, k, e)
        return e
    end,
})

-- ---------------------------------------------------------------------------
-- Signals
-- ---------------------------------------------------------------------------
local Signal = {}
Signal.__index = Signal
function Signal.new(name) return setmetatable({_h = {}, _name = name or "Signal"}, Signal) end
function Signal:Connect(fn)
    local h = {fn = fn}
    local conn = {Connected = true}
    function conn:Disconnect()
        self.Connected = false
        h.dead = true
    end
    function conn:Once(fn2)
        self.fn2 = fn2
        return self
    end
    table.insert(self._h, h)
    h.conn = conn
    return conn
end
Signal.Once = function(self, fn)
    local conn
    conn = self:Connect(function(...)
        conn:Disconnect()
        fn(...)
    end)
    return conn
end
function Signal:Wait() return nil end
function Signal:Fire(...)
    local errors = {}
    for _, h in ipairs(self._h) do
        if not h.dead and type(h.fn) == "function" then
            local ok, err = pcall(h.fn, ...)
            if not ok and not h.quiet then table.insert(errors, err) end
        end
    end
    if #errors > 0 then error(table.concat(errors, "\n"), 0) end
end

-- ---------------------------------------------------------------------------
-- Instances
-- ---------------------------------------------------------------------------
local Instance_ = {}
Instance_.__index = Instance_

local function mkUDim2() return UDim2.new() end
local DEFAULTS = {
    Size = mkUDim2,
    Position = mkUDim2,
    AnchorPoint = function() return Vector2.zero end,
    AbsoluteSize = function() return Vector2.new(400, 200) end,
    AbsolutePosition = function() return Vector2.new(0, 0) end,
    -- camera / viewport metrics: a fixed 1920x1080 client keeps layout math finite
    ViewportSize = function() return Vector2.new(1920, 1080) end,
    -- scrollers ask for these before laying a thumb out; zero-sized canvas means no bar
    AbsoluteWindowSize = function() return Vector2.new(400, 200) end,
    AbsoluteCanvasSize = function() return Vector2.new(400, 200) end,
    AbsoluteContentSize = function() return Vector2.new(400, 200) end,
    CanvasSize = mkUDim2,
    CanvasPosition = function() return Vector2.zero end,
    Visible = function() return true end,
    Enabled = function() return true end,
    Active = function() return false end,
    AutoButtonColor = function() return true end,
    Text = function() return "" end,
    PlaceholderText = function() return "" end,
    TextSize = function() return 14 end,
    TextTransparency = function() return 0 end,
    TextColor3 = function() return Color3.new() end,
    PlaceholderColor3 = function() return Color3.new() end,
    BackgroundColor3 = function() return Color3.new() end,
    BackgroundTransparency = function() return 0 end,
    ImageColor3 = function() return Color3.new(1, 1, 1) end,
    ImageTransparency = function() return 0 end,
    ScrollBarImageTransparency = function() return 0 end,
    ScrollBarImageColor3 = function() return Color3.new() end,
    ScrollBarThickness = function() return 12 end,
    BorderSizePixel = function() return 1 end,
    ZIndex = function() return 1 end,
    LayoutOrder = function() return 0 end,
    Rotation = function() return 0 end,
    -- UIScale.Scale and friends: scale factors default to 1, not to a sentinel table
    Scale = function() return 1 end,
    Thickness = function() return 1 end,
    BlurRadius = function() return UDim.new(0, 0) end,
    Transparency = function() return 0 end,
    ClipsDescendants = function() return false end,
    RichText = function() return false end,
    TextWrapped = function() return false end,
    FontFace = function() return Font.fromEnum(Enum.Font.Arial) end,
    Font = function() return Enum.Font.Arial end,
    LineHeight = function() return 1 end,
    AutomaticSize = function() return Enum.AutomaticSize.None end,
    AutomaticCanvasSize = function() return Enum.AutomaticSize.None end,
    ScrollingDirection = function() return Enum.ScrollingDirection.XY end,
    LineJoinMode = function() return Enum.LineJoinMode.Round end,
    ApplyStrokeMode = function() return Enum.ApplyStrokeMode.Contextual end,
    Thickness = function() return 1 end,
    Transparency = function() return 0 end,
    Color = function() return Color3.new() end,
    BlurRadius = function() return UDim.new(0, 0) end,
    Spread = function() return UDim2.new() end,
    Offset = function() return UDim2.new() end,
    CornerRadius = function() return UDim.new(0, 0) end,
    BorderOffset = function() return UDim.new(0, 0) end,
    PaddingLeft = function() return UDim.new(0, 0) end,
    SortOrder = function() return Enum.SortOrder.LayoutOrder end,
    CellSize = mkUDim2,
    CellPadding = mkUDim2,
    Padding = function() return UDim.new(0, 0) end,
    HorizontalAlignment = function() return Enum.HorizontalAlignment.Left end,
    VerticalAlignment = function() return Enum.VerticalAlignment.Top end,
    FillDirection = function() return Enum.FillDirection.Horizontal end,
    FillDirectionMaxCells = function() return 0 end,
    TextXAlignment = function() return Enum.TextXAlignment.Center end,
    TextYAlignment = function() return Enum.TextYAlignment.Center end,
    TextTruncate = function() return Enum.TextTruncate.None end,
    ScaleType = function() return Enum.ScaleType.Stretch end,
    SliceCenter = function() return Rect.new() end,
    Modal = function() return false end,
    Draggable = function() return false end,
    ClearTextOnFocus = function() return true end,
    MultiLine = function() return false end,
    DisplayOrder = function() return 0 end,
    IgnoreGuiInset = function() return false end,
    ResetOnSpawn = function() return true end,
    ZIndexBehavior = function() return Enum.ZIndexBehavior.Sibling end,
    OnTopOfCoreBlur = function() return false end,
    Image = function() return "" end,
    AbsoluteContentSize = function() return Vector2.zero end,
}

local SIGNALS = {
    MouseEnter = true, MouseLeave = true, MouseMoved = true, MouseButton1Click = true, MouseButton2Click = true,
    MouseButton1Down = true, MouseButton1Up = true, MouseButton2Down = true, MouseButton2Up = true,
    InputBegan = true, InputChanged = true, InputEnded = true, FocusLost = true, Focused = true,
    Activated = true, Deactivated = true, ChildAdded = true, ChildRemoved = true, DescendantAdded = true,
    Destroying = true, Changed = true, TextChanged = true, AncestryChanged = true, SelectionGained = true,
    SelectionLost = true, GetPropertyChangedSignalUnused = true, TouchTap = true, TouchLongPress = true,
}

local Instance
local METHODS = {}
function METHODS:IsA(cls)
    if cls == "Instance" then return true end
    if self.ClassName == cls then return true end
    local gui = {Frame = true, TextLabel = true, TextButton = true, ImageLabel = true, ImageButton = true,
        ScrollingFrame = true, TextBox = true, VideoFrame = true, ViewportFrame = true}
    if cls == "GuiObject" and gui[self.ClassName] then return true end
    if cls == "GuiBase2d" and (gui[self.ClassName] or self.ClassName == "ScreenGui") then return true end
    if cls == "LayerCollector" and (self.ClassName == "ScreenGui" or self.ClassName == "BillboardGui") then return true end
    if cls == "GuiBase" and gui[self.ClassName] then return true end
    return false
end
function METHODS:GetChildren()
    local out = {}
    for i, v in ipairs(self._children) do out[i] = v end
    return out
end
function METHODS:GetDescendants()
    local out = {}
    for _, child in ipairs(self._children) do
        table.insert(out, child)
        for _, d in ipairs(child:GetDescendants()) do table.insert(out, d) end
    end
    return out
end
function METHODS:FindFirstChild(name, recursive)
    for _, child in ipairs(self._children) do if child.Name == name then return child end end
    if recursive then
        for _, child in ipairs(self._children) do
            local found = child:FindFirstChild(name, true)
            if found then return found end
        end
    end
    return nil
end
function METHODS:FindFirstChildOfClass(cls)
    for _, child in ipairs(self._children) do if child.ClassName == cls then return child end end
end
function METHODS:FindFirstAncestorOfClass(cls)
    local p = self.Parent
    while p do
        if p.ClassName == cls then return p end
        p = p.Parent
    end
end
function METHODS:FindFirstChildWhichIsA(cls, recursive)
    for _, child in ipairs(self._children) do if child:IsA(cls) then return child end end
    if recursive then
        for _, child in ipairs(self._children) do
            local found = child:FindFirstChildWhichIsA(cls, true)
            if found then return found end
        end
    end
end
function METHODS:WaitForChild(name, timeout)
    return self:FindFirstChild(name) or self:_newChild("Frame", name)
end
function METHODS:_newChild(cls, name)
    local child
    child = Instance.new(cls)
    child.Name = name
    child.Parent = self
    return child
end
function METHODS:Destroy()
    self:_fire("Destroying")
    self.Parent = nil
    for _, child in ipairs(self._children) do child:Destroy() end
    self._children = {}
    self._destroyed = true
end
function METHODS:ClearAllChildren()
    for _, child in ipairs(self:GetChildren()) do child:Destroy() end
end
function METHODS:Clone()
    local copy = Instance.new(self.ClassName)
    for k, v in pairs(self._props) do
        if k ~= "Parent" and k ~= "Name" then copy[k] = v end
    end
    copy.Name = self.Name
    for _, child in ipairs(self._children) do
        local c = child:Clone()
        c.Parent = copy
    end
    return copy
end
function METHODS:GetPropertyChangedSignal(prop)
    self._signals = self._signals or {}
    self._signals[prop] = self._signals[prop] or Signal.new(prop)
    return self._signals[prop]
end
function METHODS:GetAttribute(name) return self._attrs and self._attrs[name] end
function METHODS:SetAttribute(name, value)
    self._attrs = self._attrs or {}
    self._attrs[name] = value
    if self._attrSignals and self._attrSignals[name] then self._attrSignals[name]:Fire() end
end
function METHODS:GetAttributeChangedSignal(name)
    self._attrSignals = self._attrSignals or {}
    self._attrSignals[name] = self._attrSignals[name] or Signal.new(name)
    return self._attrSignals[name]
end
function METHODS:IsDescendantOf(other)
    local p = self.Parent
    while p do
        if p == other then return true end
        p = p.Parent
    end
    return false
end
function METHODS:GetFullName()
    local p = self.Parent
    return p and (p:GetFullName() .. "." .. self.Name) or self.Name
end
function METHODS:QueryDescendants() return {} end
function METHODS:GetPivot() return Any end
function METHODS:_fire(name, ...)
    self._signals = self._signals or {}
    local sig = self._signals[name]
    if sig then sig:Fire(...) end
end

Instance = {}
Instance.fromExisting = function(existing) return existing:Clone() end
Instance.new = function(className, parent)
    local obj = {
        ClassName = className,
        Name = className,
        _props = {},
        _children = {},
        _signals = {},
        _attrs = {},
    }
    setmetatable(obj, {
        __index = function(t, k)
            if SIGNALS[k] then
                t._signals = t._signals or {}
                t._signals[k] = t._signals[k] or Signal.new(k)
                return t._signals[k]
            end
            if k == "Parent" then return rawget(t, "_parent") end
            if k == "ClassName" then return rawget(t, "ClassName") end
            local props = rawget(t, "_props")
            if props[k] ~= nil then return props[k] end
            local d = DEFAULTS[k]
            if d then
                local v = d(t)
                props[k] = v
                return v
            end
            if METHODS[k] then return METHODS[k] end
            return Any
        end,
        __newindex = function(t, k, v)
            -- roblox rejects a nil Font for FontFace; the stub used to swallow it
            if (k == "FontFace" or k == "Font") and v == nil then
                error(`Unable to assign property {k}. Font expected, got nil`, 2)
            end
            if k == "Name" then
                rawset(t, "Name", v)
                return
            end
            if k == "Parent" then
                local old = rawget(t, "_parent")
                if old then
                    for i, c in ipairs(old._children) do
                        if c == t then table.remove(old._children, i) break end
                    end
                    old:_fire("ChildRemoved", t)
                end
                rawset(t, "_parent", v)
                if v and type(v) == "table" and v._children then
                    table.insert(v._children, t)
                    if v._fire then v:_fire("ChildAdded", t) end
                end
                t:_fire("AncestryChanged", t)
                return
            end
            rawget(t, "_props")[k] = v
            if k == "Text" then t:_fire("TextChanged", v) end
            if k == "Visible" then t:_fire("Changed", "Visible") end
            local sig = rawget(t, "_signals")[k]
            if sig then sig:Fire() end
            local changed = rawget(t, "_signals").Changed
            if changed and k ~= "Changed" then changed:Fire(k) end
        end,
    })
    if parent then obj.Parent = parent end
    return obj
end

-- ---------------------------------------------------------------------------
-- Services
-- ---------------------------------------------------------------------------
local function makeService(name, extra)
    local svc = Instance.new("Folder")
    svc.Name = name
    svc.ClassName = name
    if extra then for k, v in pairs(extra) do svc._props[k] = v end end
    return svc
end

local function makeSignalProp(inst, name)
    inst._signals[name] = Signal.new(name)
    return inst._signals[name]
end

local LocalPlayer = Instance.new("Player")
LocalPlayer.Name = "Captain"
LocalPlayer.UserId = 1
LocalPlayer.Character = nil
makeSignalProp(LocalPlayer, "CharacterAdded")
makeSignalProp(LocalPlayer, "OnTeleport")

local Players = makeService("Players")
Players._props.LocalPlayer = LocalPlayer
Players.LocalPlayer = LocalPlayer
makeSignalProp(Players, "PlayerAdded")
makeSignalProp(Players, "PlayerRemoving")
Players.GetPlayers = function(self) return {LocalPlayer} end
Players.GetPlayerFromCharacter = function() return LocalPlayer end
Players.GetPlayerByUserId = function() return LocalPlayer end
Players.GetUserIdFromNameAsync = function(_, name) return 1 end
Players.GetNameFromUserIdAsync = function(_, id) return "Captain" end
Players.GetUserThumbnailAsync = function() return "rbxassetid://0", Enum.ThumbnailType.HeadShot end

local TweenService = makeService("TweenService")
TweenService.Create = function(_, obj, info, goals)
    local tween = {Completed = Signal.new("Completed")}
    function tween:Play()
        for k, v in pairs(goals or {}) do
            if type(k) == "string" then pcall(function() obj[k] = v end) end
        end
        tween.Completed:Fire(Enum.PlaybackState.Completed)
    end
    function tween:Cancel() end
    function tween:Pause() end
    return tween
end

local UserInputService = makeService("UserInputService")
for _, n in {"InputBegan", "InputEnded", "InputChanged", "TouchStarted", "TouchEnded", "WindowFocused", "WindowFocusReleased"} do
    makeSignalProp(UserInputService, n)
end
local uisProps = {
    TouchEnabled = false,
    MouseEnabled = true,
    KeyboardEnabled = true,
    MouseIconEnabled = true,
    GamepadEnabled = false,
    VREnabled = false,
    AccelerometerEnabled = false,
    GyroEnabled = false,
    TouchCameraMovementMode = Enum.TouchCameraMovementMode.Default,
}
for k, v in pairs(uisProps) do UserInputService._props[k] = v end
UserInputService.GetPlatform = function() return Enum.Platform.Windows end
UserInputService.GetFocusedTextBox = function() return nil end
UserInputService.GetMouseLocation = function() return Vector2.new(400, 300) end
UserInputService.IsKeyDown = function() return false end
UserInputService.GetKeysPressed = function() return {} end
UserInputService.GetStringForKeyCode = function(_, k) return k and k.Name or "" end

local TextService = makeService("TextService")
TextService.GetTextBoundsAsync = function(_, params)
    local text = tostring(params.Text or "")
    local size = tonumber(params.Size) or 14
    return Vector2.new(#text * size * 0.55, size * 1.2)
end
TextService.FilterStringAsync = function(_, s)
    return {GetNonChatStringForBroadcastAsync = function() return s end, GetChatForUserAsync = function() return s end}
end

local RunService = makeService("RunService")
for _, n in {"Heartbeat", "Stepped", "RenderStepped", "PreRender", "PreSimulation", "PostSimulation"} do
    makeSignalProp(RunService, n)
end
RunService.IsStudio = function() return false end
RunService.IsClient = function() return true end
RunService.IsServer = function() return false end
RunService.BindToRenderStep = function() end
RunService.SetRobloxGuiFocused = function() end
RunService.UnbindFromRenderStep = function() end

local GuiService = makeService("GuiService")
makeSignalProp(GuiService, "TopbarInsetChanged")
GuiService.GetGuiInset = function() return Vector2.new(0, 58), Vector2.new(0, 36) end
GuiService.GetScreenResolution = function() return Vector2.new(1920, 1080) end
GuiService.SelectedObject = nil
GuiService.GetErrorType = function() return Enum.ConnectionError.OK end
GuiService.SetRobloxGuiFocused = function() end

local HttpService = makeService("HttpService")
HttpService._props.HttpEnabled = true
HttpService.JSONEncode = function(_, v)
    local function enc(val)
        local t = type(val)
        if t == "table" then
            local isArray = true
            local n = 0
            for _ in pairs(val) do n += 1 end
            for i = 1, n do if val[i] == nil then isArray = false end end
            local parts = {}
            if isArray and n > 0 then
                for i = 1, n do table.insert(parts, enc(val[i])) end
                return "[" .. table.concat(parts, ",") .. "]"
            end
            for k, v2 in pairs(val) do
                table.insert(parts, string.format("%q:%s", tostring(k), enc(v2)))
            end
            return "{" .. table.concat(parts, ",") .. "}"
        elseif t == "string" then
            return string.format("%q", val)
        elseif t == "number" or t == "boolean" then
            return tostring(val)
        end
        return "null"
    end
    return enc(v)
end
HttpService.JSONDecode = function(_, s)
    -- tiny JSON parser good enough for profiles
    local pos = 1
    local function skip() while pos <= #s and s:sub(pos, pos):match("%s") do pos += 1 end end
    local parse
    local function parseString()
        local out = {}
        pos += 1
        while pos <= #s do
            local c = s:sub(pos, pos)
            if c == '"' then pos += 1 break end
            if c == "\\" then
                pos += 1
                local e = s:sub(pos, pos)
                if e == "n" then table.insert(out, "\n")
                elseif e == "t" then table.insert(out, "\t")
                elseif e == "u" then
                    table.insert(out, "")
                    pos += 4
                else table.insert(out, e) end
                pos += 1
            else
                table.insert(out, c)
                pos += 1
            end
        end
        return table.concat(out)
    end
    function parse()
        skip()
        local c = s:sub(pos, pos)
        if c == "{" then
            pos += 1
            local obj = {}
            skip()
            if s:sub(pos, pos) == "}" then pos += 1 return obj end
            while true do
                skip()
                local key = parseString()
                skip()
                if s:sub(pos, pos) == ":" then pos += 1 end
                obj[key] = parse()
                skip()
                local d = s:sub(pos, pos)
                pos += 1
                if d == "}" then return obj end
                if d ~= "," then return obj end
            end
        elseif c == "[" then
            pos += 1
            local arr = {}
            skip()
            if s:sub(pos, pos) == "]" then pos += 1 return arr end
            while true do
                table.insert(arr, parse())
                skip()
                local d = s:sub(pos, pos)
                pos += 1
                if d == "]" then return arr end
                if d ~= "," then return arr end
            end
        elseif c == '"' then
            return parseString()
        elseif s:sub(pos, pos + 3) == "true" then pos += 4 return true
        elseif s:sub(pos, pos + 4) == "false" then pos += 5 return false
        elseif s:sub(pos, pos + 3) == "null" then pos += 4 return nil
        else
            local num = s:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos) or "0"
            pos += #num
            return tonumber(num) or 0
        end
    end
    local ok, result = pcall(parse)
    if not ok then return {} end
    return result
end
HttpService.GetAsync = function() return "{}" end
HttpService.GenerateGUID = function() return "guid" end

local CoreGui = makeService("CoreGui")
local Lighting = makeService("Lighting")
local Stats = makeService("Stats")
Stats.PerformanceStats = setmetatable({}, {
    __index = function(t, k)
        local item = {GetValue = function() return 1.5 end}
        rawset(t, k, item)
        return item
    end,
})
Stats.Network = {ServerStatsItem = {["Data Ping"] = {GetValue = function() return 40 end}}}
Stats.GetTotalMemoryUsageMb = function() return 512 end
Stats.DataSendKbps = 10
Stats.DataReceiveKbps = 20

local LogService = makeService("LogService")
makeSignalProp(LogService, "MessageOut")
LogService.GetLogHistory = function() return {} end

local ContextActionService = makeService("ContextActionService")
ContextActionService.BindAction = function() end
ContextActionService.UnbindAction = function() end
ContextActionService.BindActionAtPriority = function() end

local SoundService = makeService("SoundService")
local Workspace = makeService("Workspace")
Workspace._props.CurrentCamera = Instance.new("Camera")
Workspace.CurrentCamera = Workspace._props.CurrentCamera
makeSignalProp(Workspace, "ChildAdded")
makeSignalProp(Workspace, "DescendantAdded")

local CollectionService = makeService("CollectionService")
CollectionService.GetTagged = function() return {} end
CollectionService.GetInstanceAddedSignal = function() return Signal.new() end
CollectionService.GetInstanceRemovedSignal = function() return Signal.new() end
CollectionService.HasTag = function() return false end

local VirtualUser = {Button1Down = function() end, Button1Up = function() end, MoveMouse = function() end}

local SERVICES = {
    Players = Players,
    TweenService = TweenService,
    UserInputService = UserInputService,
    TextService = TextService,
    RunService = RunService,
    GuiService = GuiService,
    HttpService = HttpService,
    CoreGui = CoreGui,
    Lighting = Lighting,
    Stats = Stats,
    LogService = LogService,
    ContextActionService = ContextActionService,
    SoundService = SoundService,
    Workspace = Workspace,
    CollectionService = CollectionService,
    VirtualUser = VirtualUser,
    ReplicatedStorage = makeService("ReplicatedStorage"),
    StarterGui = makeService("StarterGui"),
    StarterPlayer = makeService("StarterPlayer"),
    ContentProvider = makeService("ContentProvider"),
    TeleportService = makeService("TeleportService"),
    MarketplaceService = makeService("MarketplaceService"),
    Players1 = nil,
}
SERVICES.ReplicatedStorage._props.MainEvent = Instance.new("RemoteEvent")
SERVICES.ContentProvider.PreloadAsync = function() end
SERVICES.TeleportService.Teleport = function() end
SERVICES.TeleportService.TeleportToPlaceInstance = function() end
SERVICES.StarterGui.SetCoreGuiEnabled = function() end
SERVICES.MarketplaceService.GetProductInfo = function() return {} end

local game = {
    PlaceId = 6872274481,
    GameId = 6872274481,
    JobId = "job",
    IsLoaded = function() return true end,
    Loaded = Signal.new("Loaded"),
    GetService = function(_, name)
        if not SERVICES[name] then
            SERVICES[name] = makeService(name)
        end
        return SERVICES[name]
    end,
    FindService = function(_, name) return SERVICES[name] end,
    GetDescendants = function() return {} end,
    GetChildren = function() return {} end,
    Players = Players,
    Workspace = Workspace,
}
-- Roblox's DataModel has a raw metatable with __namecall.  Extras installs and
-- restores that metamethod during injection; a plain table without one makes
-- the stub fail before any feature module is registered.
setmetatable(game, {
    __namecall = function(self, method, ...)
        local fn = rawget(self, method)
        if type(fn) == "function" then
            return fn(self, ...)
        end
    end,
})
game.Loaded = Signal.new("Loaded")
game.Loaded.Wait = function() return nil end

-- ---------------------------------------------------------------------------
-- executor surface
-- ---------------------------------------------------------------------------
local FS = {}
local FOLDERS = {cakeware = true, ["cakeware/games"] = true, ["cakeware/profiles"] = true,
    ["cakeware/assets"] = true, ["cakeware/libraries"] = true, ["cakeware/guis"] = true,
    ["cakeware/assets/new"] = true, ["cakeware_dev"] = true}

isfile = function(path) return FS[path] ~= nil end
readfile = function(path)
    if FS[path] == nil then error("file not found: " .. tostring(path)) end
    return FS[path]
end
writefile = function(path, data) FS[path] = tostring(data) end
delfile = function(path) FS[path] = nil end
isfolder = function(path) return FOLDERS[path] == true end
makefolder = function(path) FOLDERS[path] = true end
delfolder = function(path) FOLDERS[path] = nil end
listfiles = function() return {} end
appendfile = function(path, data) FS[path] = (FS[path] or "") .. tostring(data) end
getcustomasset = function(path) return "rbxasset://fake/" .. tostring(path):gsub("[^%w]", "_") end
cloneref = function(v) return v end
getgenv = function() return _G end
getreg = function() return {} end
gethui = function() return CoreGui end
setclipboard = function() end
identifyexecutor = function() return "stub", "1.0" end
setthreadidentity = function() end
getthreadidentity = function() return 8 end
checkcaller = function() return true end
getconnections = function() return {} end
hookmetamethod = function(_, _, f) return f end
hookfunction = function(_, f) return f end
newcclosure = function(f) return f end
getnamecallmethod = function() return "" end
clonefunction = function(f) return f end
getgc = function() return {} end
getupvalues = function() return {} end
getinfo = function() return {source = "stub", name = "stub"} end
islclosure = function() return true end
firetouchinterest = function() end
setsimulationradius = function() end
queue_on_teleport = function() end
getsenv = function() return _G end
getrawmetatable = function(t) return getmetatable(t) end
setreadonly = function() end
isexecutorclosure = function() return true end
base64_decode = function(s) return "" end
base64_encode = function(s) return "" end
tick = function() return os.clock() end
elapsedTime = function() return os.clock() end
request = function() return {} end
syn = nil

Instance = Instance
Enum = Enum
Vector2 = Vector2
Vector3 = Vector3
UDim = UDim
UDim2 = UDim2
Color3 = Color3
Rect = Rect
CFrame = CFrame
NumberSequence = NumberSequence
ColorSequenceKeypoint = ColorSequenceKeypoint
NumberSequenceKeypoint = NumberSequenceKeypoint
ColorSequence = ColorSequence
NumberRange = NumberRange
TweenInfo = TweenInfo
Font = Font
getfenv(0).game = game
workspace = Workspace
Workspace = Workspace
Signal = Signal
shared = _G.shared or {}
script = Instance.new("Script")
_VERSION = "Luau"

typeof = function(value)
    local t = type(value)
    if t == "table" then
        if value.ClassName ~= nil then return "Instance" end
        local tag = rawget(value, "_t")
        if tag then return tag end
        return "table"
    end
    return t
end

-- task scheduler: jobs run when DrainQueue is called, but task.spawn/defer/delay
-- still return a real thread.  Features use coroutine.status/cancel on the
-- returned value, so queueing a bare callback (and returning nil) is not a valid
-- Roblox emulation.  Keep the old deterministic, queued execution model while
-- resuming the coroutine that was actually returned to the caller.
local QUEUE = {}
local JOB_BY_THREAD = {}
local YIELD = setmetatable({}, {__tostring = function() return "yielded" end})
local WaitCount = 0
local InJob = false
local function enqueue(fn, ...)
    if type(fn) ~= "function" then
        error("task.spawn expected a function", 2)
    end
    local thread = coroutine.create(fn)
    local job = {thread = thread, args = table.pack(...), cancelled = false, yields = 0}
    JOB_BY_THREAD[thread] = job
    table.insert(QUEUE, job)
    return thread
end
local function cancel(thread)
    if type(thread) ~= "thread" then return end
    local job = JOB_BY_THREAD[thread]
    if job then
        job.cancelled = true
        JOB_BY_THREAD[thread] = nil
    end
end
task = {
    spawn = enqueue,
    defer = enqueue,
    delay = function(_, fn, ...) return enqueue(fn, ...) end,
    wait = function(t)
        if InJob then
            WaitCount += 1
            if WaitCount > 400 then error(YIELD, 0) end
        end
        return t or 0
    end,
    cancel = cancel,
}
wait = task.wait
delay = function(_, fn, ...) return enqueue(fn, ...) end
spawn = enqueue
DrainQueue = function(limit)
    local count, errors, yields = 0, {}, 0
    while QUEUE[1] and count < (limit or 50) do
        local job = table.remove(QUEUE, 1)
        count += 1
        local thread = job.thread
        if not job.cancelled and coroutine.status(thread) == "suspended" then
            WaitCount = 0
            InJob = true
            local ok, err = coroutine.resume(thread, table.unpack(job.args, 1, job.args.n))
            InJob = false
            if not ok then
                JOB_BY_THREAD[thread] = nil
                if err == YIELD then
                    yields += 1
                else
                    table.insert(errors, tostring(err))
                end
            elseif coroutine.status(thread) == "suspended" then
                -- Explicit coroutine.yield calls remain pending, just as they do
                -- in Roblox.  Bound the emulated scheduler so a test cannot spin
                -- forever on a job which yields on every resume.
                job.yields += 1
                if job.yields <= 400 then
                    table.insert(QUEUE, job)
                else
                    yields += 1
                    JOB_BY_THREAD[thread] = nil
                end
            else
                JOB_BY_THREAD[thread] = nil
            end
        elseif job.cancelled then
            JOB_BY_THREAD[thread] = nil
        end
    end
    return count, errors, yields
end

NewSignal = Signal.new
DEBUG_DEFAULTS = DEFAULTS
FS = FS
SERVICES = SERVICES
Players = Players
LocalPlayer = LocalPlayer
Fire = function(inst, signal, ...)
    inst._signals = inst._signals or {}
    inst._signals[signal] = inst._signals[signal] or Signal.new(signal)
    inst._signals[signal]:Fire(...)
end
print("[stub] roblox emulation ready")

Region3 = { new = function(a, b)
  local r = { CFrame = CFrame.identity or {}, Size = Vector3.new(0, 0, 0), Min = a or Vector3.zero, Max = b or Vector3.zero }
  function r:ExpandToGrid() return r end
  function r:FindPartsInRegion3() return {} end
  return r
end }

warn = warn or function(...) print("[warn]", ...) end

-- datatypes the feature files construct that the stub did not model yet
RaycastParams = { new = function() return {} end }
OverlapParams = { new = function() return {} end }
GetTextBoundsParams = { new = function() return { Width = 0, Size = 14, Text = "" } end }
Path2D = { new = function() return { Color = { 1, 1, 1 }, Thickness = 1, Transparency = 0, Visible = true, NumbOfPoints = 0,
    SetColorAt = function() end, RemovePoint = function() end, Update = function() end, Destroy = function() end } end }
Random = { new = function(seed)
  local state = seed or 1
  local api = {}
  function api:NextNumber(a, b)
    state = (state * 1103515245 + 12345) % 2147483648
    local unit = state / 2147483648
    if a and b then return a + unit * (b - a) end
    return unit
  end
  function api:NextInteger(a, b) return math.floor(self:NextNumber(a, b + 1)) end
  function api:Clone() return Random.new(state) end
  return api
end }
Drawing = setmetatable({}, { __index = function()
  return function() return { Remove = function() end } end
end })

-- luau CLI: bare global writes in this chunk don't reach loadstring'd chunks, so publish
-- the factories explicitly
do
  local ENV = getfenv(0)
  local Export = {
    Color3 = Color3, ColorSequence = ColorSequence, ColorSequenceKeypoint = ColorSequenceKeypoint,
    CFrame = CFrame, Enum = Enum, Font = Font, Instance = Instance, NumberRange = NumberRange,
    NumberSequence = NumberSequence, NumberSequenceKeypoint = NumberSequenceKeypoint, Ray = Ray,
    Rect = Rect, Signal = Signal, TweenInfo = TweenInfo, UDim = UDim,
    UDim2 = UDim2, Vector2 = Vector2, Vector3 = Vector3, Workspace = Workspace,
    workspace = Workspace, game = game, task = task, wait = wait, typeof = typeof,
    tick = tick, time = time, spawn = spawn, delay = delay, cloneref = cloneref,
    getgenv = getgenv, getfenv = getfenv, setfenv = setfenv,
    RaycastParams = RaycastParams, OverlapParams = OverlapParams, Random = Random,
    Drawing = Drawing, GetTextBoundsParams = GetTextBoundsParams, Path2D = Path2D, Region3 = Region3,
  }
  for Name, Value in Export do
    if Value ~= nil then
      ENV[Name] = Value
    end
  end
  print("[stub] exported", #Export, "globals")
end
