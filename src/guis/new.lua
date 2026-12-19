-- Clean-room interface implementation. The game-facing API lives here; no legacy GUI code is reused.
local License = ... or {}
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local function clearTable(value)
    for key in pairs(value) do value[key] = nil end
    return value
end

local function copyTable(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = copyTable(item) end
    return result
end

local function safeCall(callback, ...)
    return pcall(callback, ...)
end

local function makeSignal()
    local event = Instance.new("BindableEvent")
    local signal = {}
    function signal:Connect(callback)
        return event.Event:Connect(callback)
    end
    function signal:Wait()
        return event.Event:Wait()
    end
    function signal:Fire(...)
        event:Fire(...)
    end
    function signal:Destroy()
        event:Destroy()
    end
    -- Both signal:Connect(...) and signal.Event:Connect(...) are used by the
    -- game scripts. Keeping the same facade on Event preserves both forms.
    signal.Event = signal
    return signal
end

local function keyName(key)
    if type(key) == "string" then return key end
    if key and key.Name then return key.Name end
    return tostring(key or "")
end

-- Some game files use the executor Font helper directly. Provide a small,
-- compatible fallback without replacing a helper supplied by the executor.
local Font = rawget(_G, "Font")
if not Font and getgenv then Font = rawget(getgenv(), "Font") end
if not Font then
    Font = {Cache = {}}
    local function resolve(family, weight, style)
        family = family or "Gotham"
        if type(family) ~= "string" then return family end
        if Font.fromEnum and Enum.Font[family] then
            local ok, value = pcall(Font.fromEnum, Enum.Font[family])
            if ok and value then return value end
        end
        if Font.fromName then
            local ok, value = pcall(Font.fromName, family, weight or (Enum.FontWeight and Enum.FontWeight.Normal), style)
            if ok and value then return value end
        end
        return Enum.Font[family] or Enum.Font.Gotham
    end
    function Font.new(family, weight, style)
        return resolve(family, weight, style)
    end
    function Font.fromEnum(value)
        if type(value) == "string" then value = Enum.Font[value] end
        if not value then return Enum.Font.Gotham end
        local ok, result = pcall(function() return value end)
        return ok and result or Enum.Font.Gotham
    end
    function Font.fromName(name, weight, style)
        name = name or "Gotham"
        local key = tostring(name) .. "|" .. tostring(weight) .. "|" .. tostring(style)
        if Font.Cache[key] then return Font.Cache[key] end
        local ok, result = pcall(function()
            if Enum.Font[name] then return Enum.Font[name] end
            return Enum.Font.Gotham
        end)
        Font.Cache[key] = ok and result or Enum.Font.Gotham
        return Font.Cache[key]
    end
    function Font.get(name) return Font.fromName(name) end
    function Font.load(name) return Font.fromName(name) end
    pcall(function() _G.Font = Font end)
    if getgenv then pcall(function() getgenv().Font = Font end) end
end

-- Executors expose Font in slightly different shapes. Keep an existing
-- implementation, but fill in the enum constants and helper methods that the
-- game files use directly.
if Font then
    Font.Cache = Font.Cache or {}
    for name, value in pairs(Enum.Font) do
        if type(name) == "string" and Font[name] == nil then Font[name] = value end
    end
    if not Font.fromEnum then
        function Font.fromEnum(value)
            if type(value) == "string" then value = Enum.Font[value] end
            return value or Enum.Font.Gotham
        end
    end
    if not Font.fromName then
        function Font.fromName(name, weight, style)
            if type(name) == "table" and name.Family then name = name.Family end
            name = name or "Gotham"
            local key = tostring(name) .. "|" .. tostring(weight) .. "|" .. tostring(style)
            if Font.Cache[key] then return Font.Cache[key] end
            local face = Enum.Font[name] or Enum.Font.Gotham
            Font.Cache[key] = face
            return face
        end
    end
    if not Font.new then
        function Font.new(family, weight, style)
            if type(family) ~= "string" then return family end
            return Font.fromName(family, weight, style)
        end
    end
    pcall(function() _G.Font = Font end)
    if getgenv then pcall(function() getgenv().Font = Font end) end
end

local function fontFace(name, weight)
    name = name or "Gotham"
    if Font and Font.fromName then
        local ok, face = pcall(Font.fromName, name, weight or (Enum.FontWeight and Enum.FontWeight.Normal))
        if ok and face then return face end
    end
    if Enum.Font[name] then return Enum.Font[name] end
    return Enum.Font.Gotham
end

local function fontName(face)
    if type(face) == "string" then return face end
    if face and face.Name then return face.Name end
    return tostring(face or "Gotham")
end

local function setFont(object, face)
    if not object then return end
    local ok = pcall(function() object.FontFace = face end)
    if not ok then pcall(function() object.Font = Enum.Font.Gotham end) end
end

local function addCorner(object, radius)
    local ok, corner = pcall(Instance.new, "UICorner")
    if not ok then return nil end
    corner.CornerRadius = radius or UDim.new(0, 7)
    corner.Parent = object
    return corner
end

local function addStroke(object, color, thickness)
    local ok, stroke = pcall(Instance.new, "UIStroke")
    if not ok then return nil end
    stroke.Color = color or Color3.fromRGB(55, 55, 65)
    stroke.Thickness = thickness or 1
    stroke.Transparency = 0.25
    stroke.Parent = object
    return stroke
end

local function makeFrame(parent, name, size, color, transparency, radius)
    local object = Instance.new("Frame")
    object.Name = name or "Frame"
    object.Size = size or UDim2.fromScale(1, 1)
    object.BackgroundColor3 = color or Color3.fromRGB(18, 18, 24)
    object.BackgroundTransparency = transparency or 0
    object.BorderSizePixel = 0
    object.Parent = parent
    if radius then addCorner(object, UDim.new(0, radius)) end
    return object
end

local function makeLabel(parent, name, text, size, color, position, bounds)
    local label = Instance.new("TextLabel")
    label.Name = name or "Label"
    label.Text = text or ""
    label.TextSize = size or 13
    label.TextColor3 = color or Color3.fromRGB(230, 230, 236)
    label.BackgroundTransparency = 1
    label.BorderSizePixel = 0
    label.TextXAlignment = Enum.TextXAlignment.Left
    label.TextYAlignment = Enum.TextYAlignment.Center
    label.Position = position or UDim2.fromScale(0, 0)
    label.Size = bounds or UDim2.fromScale(1, 1)
    label.Parent = parent
    setFont(label, fontFace("Inter"))
    return label
end

local function makeButton(parent, name, text, size, position)
    local button = Instance.new("TextButton")
    button.Name = name or "Button"
    button.Text = text or ""
    button.TextSize = 12
    button.TextColor3 = Color3.fromRGB(230, 230, 236)
    button.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
    button.BackgroundTransparency = 0.12
    button.BorderSizePixel = 0
    button.AutoButtonColor = false
    button.Size = size or UDim2.fromOffset(80, 28)
    button.Position = position or UDim2.fromScale(0, 0)
    button.Parent = parent
    setFont(button, fontFace("Inter"))
    addCorner(button, UDim.new(0, 6))
    return button
end

local function makeScroll(parent, name, position, size)
    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = name or "Scroll"
    scroll.Position = position or UDim2.fromScale(0, 0)
    scroll.Size = size or UDim2.fromScale(1, 1)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 0
    scroll.CanvasSize = UDim2.fromOffset(0, 0)
    scroll.Parent = parent
    local layout = Instance.new("UIListLayout")
    layout.Name = "ListLayout"
    layout.Padding = UDim.new(0, 6)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = scroll
    return scroll, layout
end

local function resetContainer(container)
    if not container then return end
    for _, child in container:GetChildren() do
        if not child:IsA("UIListLayout") and not child:IsA("UIGridLayout") then
            child:Destroy()
        end
    end
end

local cakeware = {
    ActiveBinds = {},
    Categories = {},
    Components = {},
    Directory = shared.CakewareDeveloper and "cakeware_dev" or "cakeware",
    DiscordInvite = "https://discord.gg/Je32QwEd8j",
    FavoriteCount = 0,
    GUIColor = {Hue = 0.92, Sat = 0.72, Value = 1, Theme = "Custom"},
    HeldKeybinds = {},
    Loaded = false,
    Libraries = {},
    Modules = {},
    Legit = {Modules = {}, ModuleList = {}, ModuleMap = {}, Options = {}},
    Overlays = {Options = {}, List = {}},
    Place = game.PlaceId or game.GameId or 0,
    Profile = "default",
    RainbowSliders = {},
    Settings = {},
    SettingToggleNotifications = {},
    ThreadFix = setthreadidentity ~= nil,
    ToggleNotifications = {},
    Version = "4.22",
    Windows = {},
    MaxSize = {Value = 2},
    guiscale = {Scale = 1},
    ClickGuiOpen = false,
    Notifications = {Enabled = true}
}

local Palette = {
    Shell = Color3.fromRGB(10, 10, 16),
    Panel = Color3.fromRGB(17, 17, 25),
    Card = Color3.fromRGB(25, 25, 35),
    Input = Color3.fromRGB(20, 20, 29),
    Text = Color3.fromRGB(235, 235, 241),
    Muted = Color3.fromRGB(137, 137, 151),
    Outline = Color3.fromRGB(52, 52, 65),
    Accent = Color3.fromRGB(255, 85, 170),
    Good = Color3.fromRGB(80, 220, 150),
    Bad = Color3.fromRGB(255, 95, 105)
}

local componentStore, overlayRoot, gui, scaledGui, clickGui, shell
local notificationRoot, tooltipRoot, bodyRoot, navRoot, legitWindow, legitContent
local refreshGUIScale
local componentMethods, containerMethods
local registerOption, ensureComponentUI, ensureContainerUI, refreshComponentUI
local setContainerEnabled, setComponentValue, changeListValue, queueSave
local selectCategory, showCategory, showLegacyPage, openColorPopup
local saveComponent, saveComponentBase, loadComponent, loadComponentBase
local saveContainer, saveContainerBase, loadContainer, loadContainerBase, loadOptions
local changeProfileList, listIndex
local createOverlay, createCategory, createCategoryList
local renderShell, renderCategory, renderLegit, renderNavigation, openPlayerList, openWorkspace
local attachGui, setGuiVisible, createNotification, refreshProfiles
local listeningBind
local allComponents, allContainers, allBinds, globalCleanups = {}, {}, {}, {}
local renderedObjects = {}
local currentCategory, currentLegacy, selectedModule, searchText = nil, nil, nil, ""
local currentPage = "Main"
local loadingProfile = false
local activatingProfile = false
local guiBuilt = false
local saveGeneration = 0
local pendingProfile = nil
local categoryOrder = {"Main", "Combat", "Blatant", "Render", "Utility", "World", "Inventory", "Kits", "Minigames", "Favorites", "Friends", "Targets", "Profiles"}
local displayNames = {Render = "Visuals", Utility = "Character", Profiles = "Configs", Targets = "NPC", Friends = "Teams"}

local function accentColor()
    local color = cakeware.GUIColor
    return Color3.fromHSV(color.Hue or 0.92, color.Sat or 0.72, color.Value or 1)
end

local function textColorFor(color)
    local luminance = color.R * 0.2126 + color.G * 0.7152 + color.B * 0.0722
    return luminance > 0.55 and Color3.fromRGB(10, 10, 14) or Color3.fromRGB(245, 245, 248)
end

local function getAsset(path)
    if type(path) ~= "string" or path == "" then return "" end
    if path:sub(1, 10) == "rbxassetid" or path:sub(1, 8) == "rbxthumb" then return path end
    if getcustomasset then
        local ok, result = pcall(getcustomasset, path)
        if ok and result then return result end
    end
    return path
end

local function getTextBounds(text, size, face, maximum)
    text = tostring(text or "")
    size = size or 14
    maximum = maximum or Vector2.new(math.huge, math.huge)
    local ok, bounds = pcall(function()
        return TextService:GetTextSize(text, size, face or fontFace("Inter"), maximum)
    end)
    if ok and bounds then return bounds end
    return Vector2.new(#text * size * 0.54, size * 1.35)
end

local function getTableSize(value)
    if type(value) ~= "table" then return 0 end
    local count = 0
    for _ in pairs(value) do count += 1 end
    return count
end

local function removeTags(text)
    return tostring(text or ""):gsub("<br%s*/>", "\n"):gsub("<[^<>]->", "")
end

local function isRendered(object)
    if not object or not object.Parent then return false end
    local current = object
    while current do
        if current.Visible == false then return false end
        current = current.Parent
    end
    return true
end

local ColorLibrary = {}
local function colorArguments(first, second, third)
    if first == ColorLibrary then return second, third end
    return first, second
end
function ColorLibrary.Light(first, second, third)
    local color, amount = colorArguments(first, second, third)
    amount = amount or 0.1
    return Color3.new(
        math.clamp(color.R + (1 - color.R) * amount, 0, 1),
        math.clamp(color.G + (1 - color.G) * amount, 0, 1),
        math.clamp(color.B + (1 - color.B) * amount, 0, 1)
    )
end
function ColorLibrary.Dark(first, second, third)
    local color, amount = colorArguments(first, second, third)
    amount = amount or 0.1
    return Color3.new(color.R * (1 - amount), color.G * (1 - amount), color.B * (1 - amount))
end
function ColorLibrary.Format(color)
    return string.format("#%02X%02X%02X", math.floor(color.R * 255 + 0.5), math.floor(color.G * 255 + 0.5), math.floor(color.B * 255 + 0.5))
end
function ColorLibrary.Parse(text)
    local hex = tostring(text or ""):gsub("#", "")
    if #hex ~= 6 then return nil end
    local r = tonumber(hex:sub(1, 2), 16)
    local g = tonumber(hex:sub(3, 4), 16)
    local b = tonumber(hex:sub(5, 6), 16)
    if not r or not g or not b then return nil end
    return Color3.fromRGB(r, g, b)
end
function ColorLibrary.ToHSV(color)
    local h, s, v = Color3.toHSV(color)
    return h, s, v
end
function ColorLibrary.FromHSV(h, s, v)
    return Color3.fromHSV(h, s, v)
end
function ColorLibrary.Random()
    return Color3.fromHSV(math.random(), 0.75, 1)
end

local TweenLibrary = {}
local activeTweens = setmetatable({}, {__mode = "k"})
local function tweenStart(self, object, info, properties)
    if self ~= TweenLibrary then
        properties = info
        info = object
        object = self
    end
    if not object or not info or type(properties) ~= "table" then return nil end
    local tween = TweenService:Create(object, info, properties)
    activeTweens[object] = tween
    tween:Play()
    return tween
end
function TweenLibrary:Tween(object, info, properties) return tweenStart(self, object, info, properties) end
function TweenLibrary:Cancel(object)
    local tween = activeTweens[object]
    if tween then tween:Cancel() end
end
function TweenLibrary:Play(object)
    local tween = activeTweens[object]
    if tween then tween:Play() end
end
setmetatable(TweenLibrary, {__call = function(_, ...) return tweenStart(...) end})

local UIPallet = {
    Main = Palette.Panel,
    Panel = Palette.Panel,
    Secondary = Palette.Card,
    Text = Palette.Text,
    Muted = Palette.Muted,
    Font = fontFace("Inter"),
    FontBold = fontFace("Inter", Enum.FontWeight and Enum.FontWeight.Bold),
    FontSemiBold = fontFace("Inter", Enum.FontWeight and Enum.FontWeight.SemiBold),
    FontDisplay = fontFace("Inter", Enum.FontWeight and Enum.FontWeight.Bold),
    DisplayScale = 1,
    Tween = TweenInfo.new(0.2),
    Spring = TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
}

local Fonts = {}
function Fonts.track(label, role)
    if not label then return end
    local weight = role == "Bold" and (Enum.FontWeight and Enum.FontWeight.Bold)
        or role == "SemiBold" and (Enum.FontWeight and Enum.FontWeight.SemiBold)
        or (Enum.FontWeight and Enum.FontWeight.Normal)
    setFont(label, fontFace("Inter", weight))
end
function Fonts.get(name) return fontFace(name) end
function Fonts.fromName(name, weight) return fontFace(name, weight) end

local TargetInfo = {
    Targets = {},
    Stats = {},
    LastTarget = nil,
    TargetChanged = makeSignal()
}
TargetInfo.Object = makeFrame(nil, "TargetInfo", UDim2.fromOffset(250, 110), Palette.Panel, 0.08, 8)
TargetInfo.Children = makeFrame(TargetInfo.Object, "Children", UDim2.fromScale(1, 1), Palette.Panel, 1, 0)
function TargetInfo:CreateStat(properties)
    properties = properties or {}
    local stat = {
        Name = properties.Name or "Stat",
        Value = 0,
        Signed = properties.Signed == true,
        Tint = properties.Tint == true,
        Enabled = properties.Default ~= false,
        Settings = properties,
        Type = "Stat"
    }
    stat.Object = makeFrame(self.Children, stat.Name, UDim2.fromOffset(70, 24), Palette.Input, 0.1, 5)
    stat.Label = makeLabel(stat.Object, "Value", "0", 12, Palette.Text, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
    if properties.Icon then
        local icon = Instance.new("ImageLabel")
        icon.Name = "Icon"
        icon.BackgroundTransparency = 1
        icon.Image = getAsset(properties.Icon)
        icon.Size = properties.IconSize or UDim2.fromOffset(14, 14)
        icon.Position = UDim2.fromOffset(5, 5)
        icon.Parent = stat.Object
        stat.Label.Position = UDim2.fromOffset(24, 0)
        stat.Label.Size = UDim2.fromScale(1, 1)
    end
    stat.Object.Visible = stat.Enabled
    table.insert(self.Stats, stat)
    return stat
end
function TargetInfo:SetStat(stat, value)
    if not stat then return end
    stat.Value = tonumber(value) or 0
    stat.Enabled = stat.Enabled ~= false
    stat.Object.Visible = stat.Enabled
    if stat.Label then
        stat.Label.Text = stat.Signed and string.format("%+d", math.clamp(stat.Value, -99, 99)) or tostring(math.abs(stat.Value))
        stat.Label.TextColor3 = stat.Tint and (stat.Value < 0 and Palette.Bad or accentColor()) or Palette.Text
    end
end
function TargetInfo:Update()
    local latest, latestExpiry = nil, 0
    for target, expiry in pairs(self.Targets) do
        if expiry < tick() then self.Targets[target] = nil
        elseif expiry > latestExpiry then latest, latestExpiry = target, expiry end
    end
    if latest ~= self.LastTarget then
        self.LastTarget = latest
        self.TargetChanged:Fire(latest)
    end
    self.Object.Visible = latest ~= nil
end
function TargetInfo:Load(data)
    if type(data) == "table" then
        for _, stat in ipairs(self.Stats) do
            local saved = data.Options and data.Options[stat.Name]
            if saved and saved.Enabled ~= nil then stat.Enabled = saved.Enabled == true end
            if saved and saved.Value ~= nil then self:SetStat(stat, saved.Value) end
        end
    end
end
function TargetInfo:Save(data)
    data.Options = data.Options or {}
    for _, stat in ipairs(self.Stats) do
        data.Options[stat.Name] = {Enabled = stat.Enabled ~= false, Value = stat.Value}
    end
end

local SessionInfo = {Objects = {}}
function SessionInfo:AddItem(name, startValue, formatter, saved)
    formatter = formatter or function(value) return value end
    saved = saved == nil or saved
    self.Objects[name] = {Function = formatter, Saved = saved, Value = startValue or 0, Index = #self.Objects + 2}
    return {
        Increment = function(_, amount) self.Objects[name].Value += amount or 1 end,
        Get = function() return self.Objects[name].Value end
    }
end

cakeware.Libraries.color = ColorLibrary
cakeware.Libraries.tween = TweenLibrary
cakeware.Libraries.uipallet = UIPallet
cakeware.Libraries.fonts = Fonts
cakeware.Libraries.targetinfo = TargetInfo
cakeware.Libraries.sessioninfo = SessionInfo
cakeware.Libraries.getfontbounds = getTextBounds
cakeware.Libraries.getfontsize = getTextBounds
cakeware.Libraries.getcakewareasset = getAsset

local function normalizeBind(bind)
    if type(bind) == "table" and bind.Keys then
        return {Keys = copyTable(bind.Keys), Hold = bind.Hold == true}
    end
    if type(bind) == "table" then return {Keys = copyTable(bind), Hold = false} end
    if type(bind) == "string" and bind ~= "" then return {Keys = {bind}, Hold = false} end
    return {Keys = {}, Hold = false}
end

local function saveBind(bind)
    bind = bind or {}
    local keys = {}
    for _, key in ipairs(bind.Keys or {}) do table.insert(keys, keyName(key)) end
    return {Keys = keys, Hold = bind.Hold == true}
end

local function cleanItem(item)
    if item == nil then return end
    if typeof(item) == "function" then
        local ok, err = pcall(item)
        if not ok then warn(err) end
    elseif typeof(item) == "thread" then
        if task and task.cancel then pcall(task.cancel, item) end
    elseif item.Disconnect then
        pcall(item.Disconnect, item)
    elseif item.Destroy then
        pcall(item.Destroy, item)
    elseif item.Cancel then
        pcall(item.Cancel, item)
    end
end

local function runCleanups(owner)
    if not owner or not owner._cleanups then return end
    local items = owner._cleanups
    owner._cleanups = {}
    for _, item in ipairs(items) do cleanItem(item) end
end

function cakeware:Clean(item)
    if item == nil then return item end
    table.insert(globalCleanups, item)
    return item
end

function cakeware:YieldBuild()
    if task and task.wait then task.wait() end
end

-- The ScreenGui exists before game scripts run. Its model objects live in a
-- Folder until a visible panel claims them, so registration stays lazy.
gui = Instance.new("ScreenGui")
gui.Name = "CakewareInterface"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 900
scaledGui = makeFrame(gui, "ScaledGui", UDim2.fromScale(1, 1), Palette.Shell, 1, 0)
clickGui = makeFrame(scaledGui, "ClickGui", UDim2.fromOffset(680, 840), Palette.Shell, 0.08, 14)
clickGui.AnchorPoint = Vector2.new(0.5, 0.5)
clickGui.Position = UDim2.fromScale(0.5, 0.5)
clickGui.Visible = false
clickGui.Active = true
addStroke(clickGui, Palette.Outline, 1)
componentStore = Instance.new("Folder")
componentStore.Name = "ComponentStore"
componentStore.Parent = gui
overlayRoot = makeFrame(scaledGui, "OverlayRoot", UDim2.fromScale(1, 1), Palette.Shell, 1, 0)
notificationRoot = makeFrame(scaledGui, "Notifications", UDim2.fromScale(1, 1), Palette.Shell, 1, 0)
tooltipRoot = makeFrame(scaledGui, "Tooltips", UDim2.fromScale(1, 1), Palette.Shell, 1, 0)
cakeware.gui = gui
local scaleObject = Instance.new("UIScale")
scaleObject.Name = "UIScale"
scaleObject.Scale = 1
scaleObject.Parent = scaledGui
cakeware.guiscale = scaleObject
cakeware.Notifications.Object = notificationRoot

local function attachGui()
    local player = Players.LocalPlayer
    if not player then return end
    local playerGui = player:FindFirstChild("PlayerGui")
    if playerGui and gui.Parent ~= playerGui then gui.Parent = playerGui end
end
attachGui()

local function makeTextBox(parent, name, placeholder, position, size)
    local box = Instance.new("TextBox")
    box.Name = name or "Input"
    box.Text = ""
    box.PlaceholderText = placeholder or ""
    box.TextSize = 12
    box.TextColor3 = Palette.Text
    box.PlaceholderColor3 = Palette.Muted
    box.BackgroundColor3 = Palette.Input
    box.BackgroundTransparency = 0.08
    box.BorderSizePixel = 0
    box.ClearTextOnFocus = false
    box.TextXAlignment = Enum.TextXAlignment.Left
    box.TextYAlignment = Enum.TextYAlignment.Center
    box.Position = position or UDim2.fromScale(0, 0)
    box.Size = size or UDim2.fromOffset(220, 30)
    box.Parent = parent
    setFont(box, fontFace("Inter"))
    addCorner(box, UDim.new(0, 6))
    return box
end

local function makeImage(parent, name, image, size, position)
    local object = Instance.new("ImageLabel")
    object.Name = name or "Icon"
    object.BackgroundTransparency = 1
    object.Image = getAsset(image)
    object.Size = size or UDim2.fromOffset(16, 16)
    object.Position = position or UDim2.fromScale(0, 0)
    object.Parent = parent
    return object
end

local function addPadding(parent, left, top, right, bottom)
    local padding = Instance.new("UIPadding")
    padding.PaddingLeft = UDim.new(0, left or 0)
    padding.PaddingTop = UDim.new(0, top or 0)
    padding.PaddingRight = UDim.new(0, right or 0)
    padding.PaddingBottom = UDim.new(0, bottom or 0)
    padding.Parent = parent
    return padding
end

local fontNames = {"Inter", "Gotham", "Arial", "BuilderSans", "SourceSans", "Ubuntu"}

local function newComponent(owner, kind, properties)
    properties = properties or {}
    local object = Instance.new("TextButton")
    object.Name = properties.Name or kind
    object.Size = UDim2.fromOffset(300, 38)
    object.BackgroundColor3 = Palette.Input
    object.BackgroundTransparency = 1
    object.BorderSizePixel = 0
    object.Text = ""
    object.AutoButtonColor = false
    object.Active = true
    object.Visible = properties.Visible ~= false
    object.Parent = componentStore
    pcall(function() object:SetAttribute("CakewareModel", true) end)

    local component = {
        Type = kind,
        Name = properties.Name or kind,
        Settings = properties,
        Owner = owner,
        Options = {},
        OptionList = {},
        Object = object,
        Visible = object.Visible,
        Triggered = makeSignal(),
        Changed = makeSignal(),
        _cleanups = {},
        _uiBuilt = false,
        Index = getTableSize(owner and owner.Options or {}) + 1
    }
    setmetatable(component, {__index = function(_, index) return componentMethods[index] end})

    if kind == "Toggle" then
        component.Default = properties.Default == true or properties.Enabled == true
        component.Enabled = component.Default
        component.Value = component.Enabled
    elseif kind == "Slider" then
        component.Min = properties.Min or 0
        component.Max = properties.Max or 100
        component.Default = properties.Default or properties.Value or component.Min
        component.Decimal = properties.Decimal or 1
        component.Suffix = properties.Suffix
        component.Value = math.clamp(tonumber(component.Default) or component.Min, component.Min, component.Max)
        component.Val = component.Value
    elseif kind == "TwoSlider" then
        component.Min = properties.Min or 0
        component.Max = properties.Max or 100
        component.DefaultMin = properties.DefaultMin or properties.Min or 0
        component.DefaultMax = properties.DefaultMax or properties.Max or 100
        component.Decimal = properties.Decimal or 1
        component.Suffix = properties.Suffix
        component.ValueMin = math.clamp(tonumber(component.DefaultMin) or component.Min, component.Min, component.Max)
        component.ValueMax = math.clamp(tonumber(component.DefaultMax) or component.Max, component.Min, component.Max)
        if component.ValueMin > component.ValueMax then component.ValueMin, component.ValueMax = component.ValueMax, component.ValueMin end
    elseif kind == "Dropdown" then
        component.List = copyTable(properties.List or {})
        component.Default = properties.Default or properties.Value or component.List[1] or ""
        component.Value = component.Default
        component.Index = 0
    elseif kind == "ColorSlider" then
        component.Hue = properties.DefaultHue or 0.92
        component.Sat = properties.DefaultSat or 0.72
        component.Value = properties.DefaultValue or 1
        component.Val = component.Value
        component.Opacity = properties.DefaultOpacity or 1
        component.Rainbow = properties.Rainbow == true
        component.Default = {Hue = component.Hue, Sat = component.Sat, Value = component.Value, Opacity = component.Opacity}
    elseif kind == "TextBox" then
        component.Default = properties.Default or properties.Value or ""
        component.Value = component.Default
        component.Placeholder = properties.Placeholder or ""
    elseif kind == "TextList" then
        component.Default = copyTable(properties.Default or properties.List or {})
        component.List = copyTable(component.Default)
        component.ListEnabled = copyTable(properties.DefaultEnabled or component.Default)
        component.Objects = {}
        component.Window = {Visible = false}
    elseif kind == "Font" then
        component.List = copyTable(fontNames or {"Inter", "Gotham", "Arial", "BuilderSans", "SourceSans", "Ubuntu"})
        component.Default = properties.Default or "Inter"
        component.Value = fontFace(component.Default)
        component.Blacklist = properties.Blacklist
    elseif kind == "Bind" then
        local bind = normalizeBind(properties.Bind or properties.Default or properties.Keys)
        component.Keys = bind.Keys
        component.Hold = bind.Hold
        component.Mobile = false
    elseif kind == "HotbarList" then
        component.Hotbars = {}
        component.Selected = 1
    elseif kind == "Targets" then
        component.Default = {
            Players = properties.Players == true,
            NPCs = properties.NPCs == true,
            Invisible = properties.Invisible == true,
            Walls = properties.Walls == true or properties.Wallcheck == true,
            Priority = "Players"
        }
    end

    if kind == "Toggle" and not properties.NoBind then
        component.Bind = newComponent(component, "Bind", {Keys = properties.Bind and properties.Bind.Keys or {}, Hold = properties.Bind and properties.Bind.Hold})
        component.Bind.IsOptionBind = true
        table.insert(allBinds, component.Bind)
    end

    -- Some scripts call this with a dot and no argument (for example
    -- CPS.GetRandomValue()), while others use the colon form. A per-component
    -- closure supports both without losing the component through `self`.
    component.GetRandomValue = function()
        if kind == "Slider" then
            return component.Min + math.random() * math.max(component.Max - component.Min, 0)
        elseif kind == "TwoSlider" then
            return component.ValueMin + math.random() * math.max(component.ValueMax - component.ValueMin, 0)
        elseif kind == "Dropdown" then
            local list = component.List or {}
            return #list > 0 and list[math.random(#list)] or component.Value
        elseif kind == "ColorSlider" then
            return Color3.fromHSV(math.random(), math.random() * 0.35 + 0.65, 1)
        elseif kind == "Font" then
            local list = component.List or {}
            return #list > 0 and fontFace(list[math.random(#list)]) or component.Value
        elseif kind == "TextList" then
            local list = component.List or {}
            return #list > 0 and list[math.random(#list)] or nil
        elseif kind == "Toggle" or kind == "TargetsButton" then
            return math.random() < 0.5
        end
        return component.Value
    end
    return component
end

local function newContainer(kind, properties, category, legit)
    properties = properties or {}
    local object = Instance.new("TextButton")
    object.Name = properties.Name or kind
    object.Size = UDim2.fromOffset(210, 48)
    object.BackgroundColor3 = Palette.Card
    object.BackgroundTransparency = 0.08
    object.BorderSizePixel = 0
    object.Text = ""
    object.AutoButtonColor = false
    object.Active = true
    object.Visible = properties.Visible ~= false
    object.Parent = componentStore
    pcall(function() object:SetAttribute("CakewareModel", true) end)
    addCorner(object, UDim.new(0, 7))

    local children = Instance.new("Frame")
    children.Name = "Children"
    children.Size = UDim2.fromScale(1, 1)
    children.BackgroundTransparency = 1
    children.BorderSizePixel = 0
    children.Active = false
    children.Visible = false
    children.Parent = kind == "Overlay" and object or componentStore

    local container = {
        Type = kind,
        Name = properties.Name or kind,
        ConfigName = properties.ConfigName or properties.Name or kind,
        Settings = properties,
        Category = category and category.Name or (legit and (properties.Category or "Game") or nil),
        CategoryRef = category,
        Legit = legit == true,
        Options = {},
        OptionList = {},
        OptionSpecs = {},
        ModuleList = {},
        ModuleMap = {},
        Object = object,
        Children = children,
        Enabled = kind == "Module" and (properties.Enabled == true or properties.Default == true) or kind ~= "Overlay",
        Visible = object.Visible,
        Triggered = makeSignal(),
        Changed = makeSignal(),
        _cleanups = {},
        _uiBuilt = false,
        Expanded = properties.Expanded ~= false,
        Pinned = properties.Pinned == true,
        Standalone = properties.Standalone == true,
        Workspace = false,
        Position = properties.Position or UDim2.fromOffset(12, 12),
        Size = properties.Size or UDim2.fromOffset(240, 200)
    }
    setmetatable(container, {__index = function(_, index) return containerMethods[index] end})
    if kind ~= "Overlay" then container.Button = container end
    if kind == "Module" then children.Visible = container.Enabled == true end
    if kind == "Module" then
        container.Bind = newComponent(container, "Bind", {Bind = properties.Bind or {Keys = {}}})
        container.Bind.IsModuleBind = true
        table.insert(allBinds, container.Bind)
    elseif kind == "Toggle" or kind == "Bind" then
        container.Bind = newComponent(container, "Bind", {Keys = properties.Bind and properties.Bind.Keys or {}, Hold = properties.Bind and properties.Bind.Hold})
    elseif properties.Bind then
        container.Bind = newComponent(container, "Bind", {Bind = properties.Bind})
        container.Bind.IsModuleBind = true
        table.insert(allBinds, container.Bind)
    end
    return container
end

local function addUnique(list, value)
    for _, existing in ipairs(list) do if existing == value then return end end
    table.insert(list, value)
end

local function removeByName(list, name)
    for index = #list, 1, -1 do
        local value = list[index]
        local valueName = type(value) == "table" and (value.Name or value.ConfigName) or value
        if valueName == name then table.remove(list, index) end
    end
end

local function registerContainer(container)
    local name = container.Name
    if container.Legit then
        cakeware.Legit.Modules[name] = container
        addUnique(cakeware.Legit.ModuleList, container)
    else
        cakeware.Modules[name] = container
    end
    if container.CategoryRef and container.CategoryRef.ModuleList then
        removeByName(container.CategoryRef.ModuleList, name)
        table.insert(container.CategoryRef.ModuleList, container)
        container.CategoryRef.ModuleMap = container.CategoryRef.ModuleMap or {}
        container.CategoryRef.ModuleMap[name] = container
    end
    addUnique(allContainers, container)
    return container
end

local function createModule(category, properties, legit)
    properties = properties or {}
    local name = properties.Name or "Module"
    local existing = legit and cakeware.Legit.Modules[name] or cakeware.Modules[name]
    if existing and cakeware.Remove then cakeware:Remove(name) end
    local container = newContainer("Module", properties, category, legit)
    container.Function = properties.Function
    container.Tooltip = properties.Tooltip or ""
    container.Tags = properties.Tags or {}
    container.Icon = properties.Icon
    container.Favorited = properties.Favorited == true
    registerContainer(container)
    return container
end

local function setupTargets(component)
    local properties = component.Settings
    local function targetToggle(name, default)
        local child = newComponent(component, "Toggle", {Name = name, Default = default, NoBind = true})
        child.Type = "TargetsButton"
        child.Nested = true
        child.Settings.Function = properties.Function
        return child
    end
    component.Players = targetToggle("Players", properties.Players == true)
    component.NPCs = targetToggle("NPCs", properties.NPCs == true)
    component.Walls = targetToggle("Walls", properties.Walls == true or properties.Wallcheck == true)
    component.Invisible = targetToggle("Invisible", properties.Invisible == true)
    component.Priority = newComponent(component, "Dropdown", {
        Name = "Priority",
        List = {"Players", "NPCs", "Distance", "Health", "Damage"},
        Default = type(properties.Priority) == "string" and properties.Priority or "Players",
        NoBind = true
    })
    component.Priority.Nested = true
    component.Value = component.Priority.Value
    component.TargetButtons = {component.Players, component.NPCs, component.Walls, component.Invisible, component.Priority}
end

local builtInKinds = {
    Toggle = true, Slider = true, TwoSlider = true, Dropdown = true,
    ColorSlider = true, TextBox = true, TextList = true, Font = true,
    Bind = true, Button = true, Targets = true, HotbarList = true
}

local function refreshOptionAliases(owner, name)
    local group = {}
    for _, option in ipairs(owner.OptionList or {}) do
        if option.Name == name then table.insert(group, option) end
    end
    local hasTargets, hasSlider = false, false
    for _, option in ipairs(group) do
        hasTargets = hasTargets or option.Type == "Targets"
        hasSlider = hasSlider or option.Type == "Slider"
        option._saveKey = nil
        option.DisplayName = option.Name
    end

    local function availableKey(desired, current)
        local used = {}
        for _, option in ipairs(owner.OptionList or {}) do
            if option ~= current and option._saveKey then used[option._saveKey] = true end
        end
        if not used[desired] then return desired end
        local suffix = 2
        while used[desired .. "__" .. suffix] do suffix += 1 end
        return desired .. "__" .. suffix
    end

    local targetIndex, sliderIndex, duplicateIndex = 0, 0, 0
    for _, option in ipairs(group) do
        local desired = name
        if #group > 1 and hasTargets and hasSlider and option.Type == "Targets" then
            targetIndex += 1
            desired = targetIndex == 1 and "TargetsFilter" or "TargetsFilter__" .. targetIndex
        elseif #group > 1 and hasTargets and hasSlider and option.Type == "Slider" then
            sliderIndex += 1
            desired = sliderIndex == 1 and "Targets" or "Targets__" .. sliderIndex
            option.DisplayName = name .. " amount"
        elseif #group > 1 then
            duplicateIndex += 1
            desired = duplicateIndex == 1 and name or name .. "__" .. duplicateIndex
        end
        option._saveKey = availableKey(desired, option)
    end

    owner.OptionBySaveKey = {}
    for _, option in ipairs(owner.OptionList or {}) do
        if option._saveKey then owner.OptionBySaveKey[option._saveKey] = option end
    end
end

local function replaceOption(owner, name, component)
    owner.Options = owner.Options or {}
    owner.OptionList = owner.OptionList or {}
    component._optionKey = name
    if owner.Options[name] and owner.Options[name] ~= component then
        local suffix = 2
        while owner.Options[name .. "__" .. suffix] do suffix += 1 end
        component._optionKey = name .. "__" .. suffix
    end
    -- Keep the legacy name lookup pointed at the most recently registered
    -- component.  OptionList and OptionBySaveKey retain every registration.
    owner.Options[name] = component
    owner.Options[component._optionKey] = component
    local found = false
    for _, existing in ipairs(owner.OptionList) do
        if existing == component then found = true break end
    end
    if not found then table.insert(owner.OptionList, component) end
    refreshOptionAliases(owner, name)
    for _, option in ipairs(owner.OptionList) do
        if option._saveKey and option._saveKey ~= option.Name and owner.Options[option._saveKey] == nil then
            owner.Options[option._saveKey] = option
        end
    end
    addUnique(allComponents, component)
end

registerOption = function(owner, kind, properties)
    properties = properties or {}
    local name = properties.Name or (kind == "Targets" and "Targets" or kind)
    owner.OptionSpecs = owner.OptionSpecs or {}
    local component
    if type(cakeware.Components[kind]) == "function" then
        local placeholder = newComponent(owner, kind, properties)
        local children = makeFrame(placeholder.Object, "Children", UDim2.fromScale(1, 1), Palette.Input, 0.08, 5)
        local ok, custom = pcall(cakeware.Components[kind], properties, children, owner)
        component = ok and type(custom) == "table" and custom or placeholder
        if component ~= placeholder then
            component.Object = component.Object or placeholder.Object
            component.Children = component.Children or children
            component.Settings = properties
            component.Owner = owner
            component.Name = name
            component.Type = kind
            component.Changed = component.Changed or makeSignal()
            component.Triggered = component.Triggered or makeSignal()
            component._cleanups = component._cleanups or {}
            setmetatable(component, {__index = componentMethods})
        end
    else
        component = newComponent(owner, kind, properties)
    end
    component.Name = name
    component.Settings = properties
    component.Visible = properties.Visible ~= false
    if component.Object then component.Object.Visible = component.Visible end
    replaceOption(owner, name, component)
    table.insert(owner.OptionSpecs, {Type = kind, Settings = properties, Option = component})
    if kind == "Targets" then setupTargets(component) end
    if kind == "ColorSlider" and component.Rainbow then addUnique(cakeware.RainbowSliders, component) end
    if kind == "Bind" then
        if properties.Module then owner.Bind = component else addUnique(allBinds, component) end
    end
    return component
end

componentMethods = {}
setmetatable(componentMethods, {__index = function(_, key)
    if type(key) == "string" and key:sub(1, 6) == "Create" then
        local kind = key:sub(7)
        if cakeware.Components[kind] then
            return function(self, properties) return registerOption(self, kind, properties) end
        end
    end
end})

containerMethods = {}
setmetatable(containerMethods, {__index = function(_, key)
    if type(key) == "string" and key:sub(1, 6) == "Create" then
        local kind = key:sub(7)
        if cakeware.Components[kind] then
            return function(self, properties) return registerOption(self, kind, properties) end
        end
    end
end})

-- Custom component registration is intentionally supported after game scripts
-- have already created modules (the BedWars HotbarList uses this extension point).
setmetatable(cakeware.Components, {
    __newindex = function(_, key, value)
        rawset(cakeware.Components, key, value)
    end
})

function containerMethods:CreateModule(properties) return createModule(self, properties, self.Legit) end
function containerMethods:CreateToggle(properties) return registerOption(self, "Toggle", properties) end
function containerMethods:CreateSlider(properties) return registerOption(self, "Slider", properties) end
function containerMethods:CreateTwoSlider(properties) return registerOption(self, "TwoSlider", properties) end
function containerMethods:CreateDropdown(properties) return registerOption(self, "Dropdown", properties) end
function containerMethods:CreateColorSlider(properties) return registerOption(self, "ColorSlider", properties) end
function containerMethods:CreateTextBox(properties) return registerOption(self, "TextBox", properties) end
function containerMethods:CreateTextList(properties) return registerOption(self, "TextList", properties) end
function containerMethods:CreateFont(properties) return registerOption(self, "Font", properties) end
function containerMethods:CreateBind(properties) return registerOption(self, "Bind", properties) end
function containerMethods:CreateButton(properties) return registerOption(self, "Button", properties) end
function containerMethods:CreateTargets(properties) return registerOption(self, "Targets", properties) end
function containerMethods:CreateHotbarList(properties) return registerOption(self, "HotbarList", properties) end
function containerMethods:CreateDivider(properties) return registerOption(self, "Button", properties) end
function containerMethods:CreateImageToggle(properties) return registerOption(self, "Toggle", properties) end
function containerMethods:CreateGUIButton(properties) return registerOption(self, "Button", properties) end
function containerMethods:CreateGUISlider(properties) return registerOption(self, "ColorSlider", properties) end
function containerMethods:CreateLegitModule(properties) return createModule(self, properties, true) end

function containerMethods:Clean(item)
    if item ~= nil then table.insert(self._cleanups, item) end
    return item
end
function containerMethods:Toggle(force, silent)
    if self.Type == "Overlay" or self.Type == "Module" or self.Type == "LegitModule" then
        return setContainerEnabled(self, force == nil and not self.Enabled or force == true, silent)
    end
    return setContainerEnabled(self, force == nil and not self.Enabled or force == true, silent)
end
function containerMethods:SetEnabled(force, silent) return self:Toggle(force, silent) end
function containerMethods:Save(target) return saveContainerBase(self, target) end
function containerMethods:Load(data) return loadContainerBase(self, data) end
function containerMethods:Color(...) refreshComponentUI(self) end
function containerMethods:Refresh() refreshComponentUI(self) end
function containerMethods:SetVisible(visible)
    self.Visible = visible ~= false
    if self.Object then self.Object.Visible = self.Visible and (self.Type ~= "Overlay" or self.Enabled) end
end
function containerMethods:Remove()
    setContainerEnabled(self, false, true)
    runCleanups(self)
    if self.Object then self.Object:Destroy() end
    if self.Children then self.Children:Destroy() end
end
function containerMethods:Destroy() self:Remove() end
function containerMethods:Open()
    if self.Type == "Overlay" then setContainerEnabled(self, true)
    elseif self.Type == "Legit" then cakeware.Legit:Open()
    else selectCategory(self.Name) end
end
function containerMethods:Close()
    if self.Type == "Overlay" then setContainerEnabled(self, false)
    elseif self.Type == "Legit" then cakeware.Legit:Close() end
end
function containerMethods:Select() selectCategory(self.Name) end
function containerMethods:Expand()
    self.Expanded = true
    selectCategory(self.Name)
end
function containerMethods:Collapse() self.Expanded = false; refreshComponentUI(self) end
function containerMethods:SetExpanded(value) self.Expanded = value ~= false; refreshComponentUI(self) end
function containerMethods:ShowSettings(value) self.SettingsVisible = value ~= false; refreshComponentUI(self) end
function containerMethods:SetStandalone(value) self.Standalone = value == true; renderCategory() end
function containerMethods:SetWorkspace(value) self.Workspace = value == true; renderCategory() end
function containerMethods:SetFloating(value) self.Floating = value == true end
function containerMethods:FinishEditing() self.Editing = false end
function containerMethods:MarkTheme(theme) self.Theme = theme end
function containerMethods:CreateOverlayBar() end
function containerMethods:OpenSettings(name)
    if self.Name == "Main" then
        self.Active = name or "Settings"
        selectCategory("Main")
    else selectCategory(self.Name) end
end
function containerMethods:MirrorModule(module)
    if module and not self.ModuleMap[module.Name] then
        table.insert(self.ModuleList, module)
        self.ModuleMap[module.Name] = module
        self.FavoriteCount = #self.ModuleList
        cakeware.FavoriteCount = self.FavoriteCount
    end
    return module
end
function containerMethods:CreateSettingsPane(properties)
    properties = properties or {}
    local name = properties.Name or "Settings"
    if cakeware.Settings[name] then return cakeware.Settings[name] end
    local pane = newContainer("SettingsPane", properties, nil, false)
    pane.Name = name
    pane.Type = "SettingsPane"
    cakeware.Settings[name] = pane
    return pane
end
function containerMethods:GetValue(value)
    if self.Type == "CategoryList" then
        for index, entry in ipairs(self.List) do
            local entryName = type(entry) == "table" and entry.Name or tostring(entry)
            if entryName == value then return index, entry end
        end
        return nil
    end
    return self.Value
end
function containerMethods:ChangeValue(value, enabled)
    if self.Type == "CategoryList" and self.Settings.Profiles then
        return changeProfileList(self, value, enabled)
    end
    return changeListValue(self, value, enabled)
end
function containerMethods:CreateProfile(value, data)
    if self.Type ~= "CategoryList" or value == nil or value == "" then return nil end
    local existingIndex = listIndex(self.List, value)
    if existingIndex then return self.List[existingIndex] end
    local bindData = data and (data.Bind or data) or nil
    local profile = {Name = value, Bind = newComponent(self, "Bind", {Bind = bindData})}
    profile.Bind.Triggered:Connect(function(down)
        if down and cakeware.Profile ~= value then
            cakeware:Save(value)
            cakeware:Load(true)
            refreshProfiles()
        end
    end)
    if bindData then profile.Bind:Load(bindData) end
    table.insert(self.List, profile)
    return profile
end

function componentMethods:Clean(item)
    if item ~= nil then table.insert(self._cleanups, item) end
    return item
end
function componentMethods:SetVisible(visible)
    self.Visible = visible ~= false
    if self.Object then self.Object.Visible = self.Visible end
end
function componentMethods:SetKeys(keys, hold)
    local bind = normalizeBind(type(keys) == "table" and {Keys = keys, Hold = hold} or keys)
    self.Keys = bind.Keys
    self.Hold = hold == true or bind.Hold
    refreshComponentUI(self)
    queueSave()
end
function componentMethods:SetBind(keys, hold) return self:SetKeys(keys, hold) end
function componentMethods:GetValue()
    if self.Type == "Toggle" or self.Type == "TargetsButton" then return self.Enabled end
    if self.Type == "TwoSlider" then return self.ValueMin, self.ValueMax end
    if self.Type == "TextList" or self.Type == "CategoryList" then return self.ListEnabled end
    return self.Value
end
function componentMethods:ChangeValue(value, enabled) return changeListValue(self, value, enabled) end
function componentMethods:Remove()
    if self.Object then self.Object:Destroy() end
    if self.Children then self.Children:Destroy() end
end
function componentMethods:Destroy() self:Remove() end
function componentMethods:Open() if self.Children then self.Children.Visible = true end end
function componentMethods:Close() if self.Children then self.Children.Visible = false end end
function componentMethods:Refresh() refreshComponentUI(self) end
function componentMethods:Color(...) refreshComponentUI(self) end
function componentMethods:AddHotbar(data)
    if self.Hotbars then table.insert(self.Hotbars, data or {}) self.Selected = #self.Hotbars end
end

local function roundedValue(component, value)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then return component.Value or component.Min or 0 end
    value = math.clamp(value, component.Min or 0, component.Max or 100)
    local decimal = component.Decimal or 1
    if decimal > 0 then value = math.floor(value * decimal + 0.5) / decimal end
    return value
end

local function syncTwoSlider(component)
    if component.ValueMin > component.ValueMax then component.ValueMin, component.ValueMax = component.ValueMax, component.ValueMin end
    component.Value = {component.ValueMin, component.ValueMax}
end

local function optionCallback(component, ...)
    if loadingProfile and not activatingProfile then return end
    local callback = component.Settings and component.Settings.Function
    if type(callback) == "function" then pcall(callback, ...) end
end

local function listName(entry)
    if type(entry) == "table" then return entry.Name or entry.ConfigName or tostring(entry) end
    return tostring(entry)
end

listIndex = function(list, name)
    for index, entry in ipairs(list or {}) do
        if listName(entry) == name then return index end
    end
    return nil
end

local function fireListChanged(component)
    if component.Changed then component.Changed:Fire(component.ListEnabled) end
    if component.Update and component.Update.Event then component.Update.Event:Fire() end
    if component.Owner and component.Owner.Update and component.Owner.Update.Event then component.Owner.Update.Event:Fire() end
    optionCallback(component, component.List)
    refreshComponentUI(component)
    queueSave()
end

changeListValue = function(component, value, enabled)
    if component.Type == "CategoryList" and component.Settings.Profiles then
        return changeProfileList(component, value, enabled)
    end
    if value == nil then
        fireListChanged(component)
        return component.ListEnabled
    end
    local name = listName(value)
    local index = listIndex(component.List, name)
    if index then
        if enabled == true then
            if not listIndex(component.ListEnabled, name) then table.insert(component.ListEnabled, value) end
        else
            table.remove(component.List, index)
            local enabledIndex = listIndex(component.ListEnabled, name)
            if enabledIndex then table.remove(component.ListEnabled, enabledIndex) end
        end
    else
        local entry = type(value) == "table" and value or name
        table.insert(component.List, entry)
        if enabled ~= false and not listIndex(component.ListEnabled, name) then table.insert(component.ListEnabled, entry) end
    end
    fireListChanged(component)
    return component.ListEnabled
end

toggleOption = function(component, force, silent)
    local enabled = force == nil and not component.Enabled or force == true
    if component.Enabled == enabled and component._initialized then return enabled end
    component.Enabled = enabled
    component.Value = enabled
    component._initialized = true
    if component.Bind then component.Bind.Enabled = enabled end
    optionCallback(component, enabled)
    if component.Changed then component.Changed:Fire(enabled) end
    refreshComponentUI(component)
    if not silent then queueSave() end
    return enabled
end

setContainerEnabled = function(container, enabled, silent)
    enabled = enabled == true
    if container.Enabled == enabled and container._initialized then return container.Enabled end
    local previous = container.Enabled
    container.Enabled = enabled
    container._initialized = true
    if container.Button and container.Button ~= container then
        container.Button.Enabled = enabled
        container.Button.Value = enabled
    end
    if container.Children then
        container.Children.Visible = enabled and (container.Type == "Overlay" or container.Type == "Module")
    end
    if container.Object and container.Type == "Overlay" then container.Object.Visible = enabled end
    runCleanups(container)
    if container.Function and (not loadingProfile or activatingProfile) then pcall(container.Function, enabled) end
    if container.Changed then container.Changed:Fire(enabled, previous) end
    refreshComponentUI(container)
    if not silent then queueSave() end
    return enabled
end

function componentMethods:Toggle(force, silent)
    if self.Type == "ColorSlider" then
        self.Rainbow = force == nil and not self.Rainbow or force == true
        if self.Rainbow then addUnique(cakeware.RainbowSliders, self)
        else
            for index = #cakeware.RainbowSliders, 1, -1 do
                if cakeware.RainbowSliders[index] == self then table.remove(cakeware.RainbowSliders, index) end
            end
        end
        refreshComponentUI(self)
        queueSave()
        return self.Rainbow
    elseif self.Type == "Button" then
        optionCallback(self)
        self.Triggered:Fire()
        return true
    elseif self.Type == "Toggle" or self.Type == "TargetsButton" then
        return toggleOption(self, force, silent)
    end
    return self.Enabled
end

function componentMethods:SetEnabled(force, silent) return self:Toggle(force, silent) end
function componentMethods:SetValue(...) return setComponentValue(self, ...) end
function componentMethods:GetRandomValue()
    if self.Type == "TwoSlider" then
        return self.ValueMin + math.random() * math.max(self.ValueMax - self.ValueMin, 0)
    end
    return self.Value or 0
end
-- These are the original methods captured by game scripts before they wrap
-- Save/Load (for example High hitreg).  Keep them free of override dispatch;
-- saveComponent/loadComponent below call overrides only from the public path.
function componentMethods:Save(target) return saveComponentBase(self, target) end
function componentMethods:Load(data) return loadComponentBase(self, data) end

setComponentValue = function(component, ...)
    local args = {...}
    local kind = component.Type
    if kind == "Toggle" or kind == "TargetsButton" then
        return toggleOption(component, args[1], loadingProfile)
    elseif kind == "Slider" then
        local value = roundedValue(component, args[1])
        component.Value = value
        component.Val = value
        optionCallback(component, value, args[3])
        component.Changed:Fire(value)
    elseif kind == "TwoSlider" then
        if type(args[1]) == "boolean" then
            local value = roundedValue(component, args[2])
            if args[1] then component.ValueMax = value else component.ValueMin = value end
        elseif type(args[1]) == "table" then
            component.ValueMin = roundedValue(component, args[1][1] or args[1].ValueMin or component.ValueMin)
            component.ValueMax = roundedValue(component, args[1][2] or args[1].ValueMax or component.ValueMax)
        elseif type(args[1]) == "number" then
            component.ValueMin = roundedValue(component, args[1])
            component.ValueMax = roundedValue(component, args[2] or component.ValueMax)
        end
        syncTwoSlider(component)
        optionCallback(component, component.ValueMin, component.ValueMax)
        component.Changed:Fire(component.ValueMin, component.ValueMax)
    elseif kind == "Dropdown" then
        local value = args[1]
        if value ~= nil and (type(component.List) ~= "table" or listIndex(component.List, tostring(value))) then
            component.Value = value
        elseif value == nil then
            component.Value = component.List[1] or component.Value
        end
        optionCallback(component, component.Value, args[2])
        component.Changed:Fire(component.Value)
    elseif kind == "TextBox" then
        component.Value = args[1] ~= nil and tostring(args[1]) or component.Value
        -- Legacy text boxes pass FocusLost's Enter flag as the first callback
        -- argument; the value remains available on the component itself.
        optionCallback(component, args[2], component.Value)
        component.Changed:Fire(component.Value)
    elseif kind == "Font" then
        if type(args[1]) == "string" then component.Value = fontFace(args[1]) end
        if args[1] ~= nil and type(args[1]) ~= "string" then component.Value = args[1] end
        optionCallback(component, component.Value)
        component.Changed:Fire(component.Value)
    elseif kind == "ColorSlider" then
        if type(args[1]) == "table" then
            local value = args[1]
            component.Hue = value.Hue or component.Hue
            component.Sat = value.Sat or component.Sat
            component.Value = value.Value or component.Value
            component.Opacity = value.Opacity or component.Opacity
        else
            component.Hue = args[1] or component.Hue
            component.Sat = args[2] or component.Sat
            component.Value = args[3] or component.Value
            component.Opacity = args[4] or component.Opacity
        end
        component.Hue = math.clamp(component.Hue, 0, 1)
        component.Sat = math.clamp(component.Sat, 0, 1)
        component.Value = math.clamp(component.Value, 0, 1)
        component.Opacity = math.clamp(component.Opacity, 0, 1)
        component.Val = component.Value
        optionCallback(component, component.Hue, component.Sat, component.Value, component.Opacity)
        component.Changed:Fire(component.Hue, component.Sat, component.Value, component.Opacity)
        if component.Owner and component.Owner.ColorUpdate and component.Owner.ColorUpdate.Event then component.Owner.ColorUpdate.Event:Fire() end
    elseif kind == "TextList" or kind == "CategoryList" then
        return changeListValue(component, args[1], args[2])
    elseif kind == "Bind" then
        component:SetKeys(args[1], args[2])
    elseif kind == "Button" then
        optionCallback(component)
        component.Triggered:Fire()
    end
    refreshComponentUI(component)
    queueSave()
    return component.Value
end

local function componentState(component)
    local kind = component.Type
    if kind == "Toggle" or kind == "TargetsButton" then
        return {Enabled = component.Enabled == true, Bind = component.Bind and saveBind(component.Bind) or nil}
    elseif kind == "Slider" then
        return {Value = component.Value, Max = component.Max}
    elseif kind == "TwoSlider" then
        return {ValueMin = component.ValueMin, ValueMax = component.ValueMax}
    elseif kind == "Dropdown" or kind == "TextBox" then
        return {Value = component.Value}
    elseif kind == "ColorSlider" then
        return {Hue = component.Hue, Sat = component.Sat, Value = component.Value, Opacity = component.Opacity, Rainbow = component.Rainbow == true}
    elseif kind == "TextList" or kind == "CategoryList" then
        return {List = copyTable(component.List or {}), ListEnabled = copyTable(component.ListEnabled or {})}
    elseif kind == "Targets" then
        return {
            Players = component.Players and component.Players.Enabled == true or false,
            NPCs = component.NPCs and component.NPCs.Enabled == true or false,
            Invisible = component.Invisible and component.Invisible.Enabled == true or false,
            Walls = component.Walls and component.Walls.Enabled == true or false,
            Priority = component.Priority and component.Priority.Value or "Players"
        }
    elseif kind == "Font" then
        return {Value = fontName(component.Value)}
    elseif kind == "Bind" then
        return saveBind(component)
    elseif kind == "HotbarList" then
        return {Selected = component.Selected or 1, Hotbars = copyTable(component.Hotbars or {})}
    end
    return {}
end

local function optionSaveKey(component)
    return component._saveKey or component._optionKey or component.Name
end

saveComponentBase = function(component, target)
    target = target or {}
    target[optionSaveKey(component)] = componentState(component)
    return target
end

saveComponent = function(component, target)
    target = target or {}
    local custom = rawget(component, "Save")
    if type(custom) ~= "function" then
        return saveComponentBase(component, target)
    end

    -- A game script may wrap the original method captured before its override.
    -- Give that wrapper a scratch table and merge its named output, rather than
    -- dispatching back to the wrapper through componentMethods:Save().
    local key = optionSaveKey(component)
    local scratch = {}
    local ok, result = pcall(custom, component, scratch)
    if not ok then
        return saveComponentBase(component, target)
    end
    if next(scratch) then
        for name, value in pairs(scratch) do target[name] = value end
    elseif type(result) == "table" then
        if result[key] ~= nil or result.HotbarList ~= nil then
            for name, value in pairs(result) do target[name] = value end
        else
            target[key] = result
        end
    end
    return target
end

local function dataSchema(data, name)
    if type(data) ~= "table" then return nil end
    if type(data[name]) == "table" then data = data[name] end
    if type(data.Targets) == "table" then data = data.Targets end
    if type(data.HotbarList) == "table" then return "HotbarList" end
    if data.Players ~= nil or data.NPCs ~= nil or data.Invisible ~= nil or data.Walls ~= nil or data.Priority ~= nil then return "Targets" end
    if data.ValueMin ~= nil or data.ValueMax ~= nil then return "TwoSlider" end
    if data.Hue ~= nil or data.Sat ~= nil or data.Opacity ~= nil then return "ColorSlider" end
    if data.List ~= nil or data.ListEnabled ~= nil then return "TextList" end
    if data.Enabled ~= nil or data.Bind ~= nil then return "Toggle" end
    if data.Value ~= nil or data.Max ~= nil then return "Slider" end
    return nil
end

local function findNamedOption(owner, name, wantedType, data)
    if not owner then return nil end
    local candidates = {}
    for _, option in ipairs(owner.OptionList or {}) do
        if option.Name == name or option._saveKey == name or option._optionKey == name then
            table.insert(candidates, option)
        end
    end
    local byKey = owner.OptionBySaveKey and owner.OptionBySaveKey[name]
    if byKey and not wantedType then table.insert(candidates, byKey) end
    local direct = owner.Options and owner.Options[name]
    if direct then table.insert(candidates, direct) end

    local schema = dataSchema(data, name)
    if schema == "Targets" or name == "TargetsFilter" or name:find("^TargetsFilter__") then
        for _, option in ipairs(candidates) do
            if option.Type == "Targets" and (not wantedType or option.Type == wantedType) then return option end
        end
    elseif schema then
        for _, option in ipairs(candidates) do
            if option.Type == schema and (not wantedType or option.Type == wantedType) then return option end
        end
        -- A numeric Targets value is a slider even when the filter was the
        -- first registration with that name.
        if schema == "Slider" then
            for _, option in ipairs(candidates) do
                if option.Type == "Slider" and (not wantedType or option.Type == wantedType) then return option end
            end
        end
    end
    if byKey and (not wantedType or byKey.Type == wantedType) then return byKey end
    if #candidates == 1 and (not wantedType or candidates[1].Type == wantedType) then return candidates[1] end
    if direct and (not wantedType or direct.Type == wantedType) and not schema then return direct end
    return nil
end

loadOptions = function(owner, data)
    if not owner or type(data) ~= "table" then return owner end
    owner._savedOptions = owner._savedOptions or {}
    for name, value in pairs(data) do
        local option = findNamedOption(owner, name, nil, value)
        if option then
            owner._savedOptions[name] = nil
            loadComponent(option, value)
        else
            owner._savedOptions[name] = copyTable(value)
        end
    end
    return owner
end

local function saveOptions(owner)
    local result = {}
    local seen = {}
    for _, option in ipairs(owner.OptionList or {}) do
        if option and not seen[option] then
            saveComponent(option, result)
            seen[option] = true
        end
    end
    -- Include components installed directly by custom constructors as well.
    for _, option in pairs(owner.Options or {}) do
        if type(option) == "table" and option.Name and not seen[option] then
            saveComponent(option, result)
            seen[option] = true
        end
    end
    for name, value in pairs(owner._savedOptions or {}) do
        local known = false
        for _, option in ipairs(owner.OptionList or {}) do
            if option.Name == name or option._saveKey == name or option._optionKey == name then known = true break end
        end
        if not known and result[name] == nil then result[name] = copyTable(value) end
    end
    return result
end

local function unwrapComponentData(component, data)
    if type(data) ~= "table" then return {} end
    local name = component.Name
    if name and type(data[name]) == "table" and data.Value == nil and data.Enabled == nil and data.List == nil and data.Hue == nil then
        return data[name]
    end
    if component.Type == "Targets" and type(data.Targets) == "table" then return data.Targets end
    if component.Type == "HotbarList" and type(data.HotbarList) == "table" then return data.HotbarList end
    return data
end

loadComponentBase = function(component, data)
    data = unwrapComponentData(component, data)
    local kind = component.Type
    if kind == "Toggle" or kind == "TargetsButton" then
        component.Enabled = data.Enabled == true
        component.Value = component.Enabled
        component._initialized = true
        if data.Bind and component.Bind then component.Bind = loadComponent(component.Bind, data.Bind) end
    elseif kind == "Slider" then
        local oldMax = component.Max
        component.Max = tonumber(data.Max) or component.Max
        local value = data.Value
        if value == data.Max and data.Max ~= nil and data.Max ~= oldMax then value = component.Max end
        component.Value = roundedValue(component, value ~= nil and value or component.Value)
        component.Val = component.Value
    elseif kind == "TwoSlider" then
        local low = data.ValueMin
        local high = data.ValueMax
        if type(data.Value) == "table" then low = data.Value[1] or low; high = data.Value[2] or high
        elseif type(data.Value) == "number" then low = data.Value; high = data.Value end
        component.ValueMin = roundedValue(component, low ~= nil and low or component.ValueMin)
        component.ValueMax = roundedValue(component, high ~= nil and high or component.ValueMax)
        syncTwoSlider(component)
    elseif kind == "Dropdown" then
        if data.Value ~= nil and listIndex(component.List, tostring(data.Value)) then component.Value = data.Value end
    elseif kind == "TextBox" then
        if data.Value ~= nil then component.Value = tostring(data.Value) end
    elseif kind == "ColorSlider" then
        component.Hue = data.Hue or component.Hue
        component.Sat = data.Sat or component.Sat
        component.Value = data.Value or component.Value
        component.Opacity = data.Opacity or component.Opacity
        component.Rainbow = data.Rainbow == true
        component.Val = component.Value
        if component.Rainbow then addUnique(cakeware.RainbowSliders, component) end
    elseif kind == "TextList" or kind == "CategoryList" then
        component.List = copyTable(data.List or {})
        component.ListEnabled = copyTable(data.ListEnabled or {})
    elseif kind == "Targets" then
        if data.Targets and data.Value == nil and data.Max == nil then
            data = unwrapComponentData(component, data.Targets)
        end
        if type(data.Value) == "table" and data.Value.ListEnabled ~= nil then data = data.Value end
        if component.Players then
            component.Players.Enabled = data.Players == true
            component.Players.Value = component.Players.Enabled
        end
        if component.NPCs then
            component.NPCs.Enabled = data.NPCs == true
            component.NPCs.Value = component.NPCs.Enabled
        end
        if component.Walls then
            component.Walls.Enabled = data.Walls == true
            component.Walls.Value = component.Walls.Enabled
        end
        if component.Invisible then
            component.Invisible.Enabled = data.Invisible == true
            component.Invisible.Value = component.Invisible.Enabled
        end
        if component.Priority and type(data.Priority) == "string" then component.Priority.Value = data.Priority end
        if data.Value ~= nil then component.Value = data.Value end
        if data.Max ~= nil then component.Max = data.Max end
    elseif kind == "Font" then
        if data.Value ~= nil then component.Value = fontFace(data.Value) end
    elseif kind == "Bind" then
        local bind = normalizeBind(data)
        component.Keys = bind.Keys
        component.Hold = bind.Hold
    elseif kind == "HotbarList" then
        component.Hotbars = copyTable(data.Hotbars or {})
        component.Selected = data.Selected or 1
    end
    refreshComponentUI(component)
    return component
end

loadComponent = function(component, data)
    data = unwrapComponentData(component, data)
    local custom = rawget(component, "Load")
    if type(custom) == "function" then
        local ok, err = pcall(custom, component, data)
        if not ok then warn("could not load " .. tostring(component.Name) .. ": " .. tostring(err)) end
        refreshComponentUI(component)
        return component
    end
    return loadComponentBase(component, data)
end

local function positionOffset(value)
    if value == nil then return nil end
    if type(value) == "number" then return value end
    local ok, offset = pcall(function() return value.Offset end)
    if ok and type(offset) == "number" then return offset end
    return nil
end

local function positionOffsets(position)
    if position == nil then return nil end
    local ok, x, y = pcall(function()
        return positionOffset(position.X), positionOffset(position.Y)
    end)
    if ok and type(x) == "number" and type(y) == "number" then
        return x, y
    end
    return nil
end

local function positionState(position, fallback)
    local x, y = positionOffsets(position)
    if x ~= nil and y ~= nil then return {X = x, Y = y} end
    if type(position) == "table" then
        x, y = positionOffset(position.X), positionOffset(position.Y)
        if type(x) == "number" and type(y) == "number" then return {X = x, Y = y} end
    end
    return copyTable(fallback or {X = 12, Y = 12})
end

local function positionFromData(position, fallback)
    local x, y = positionOffsets(position)
    if x ~= nil and y ~= nil then return UDim2.fromOffset(x, y) end
    if type(position) == "table" then
        x, y = positionOffset(position.X), positionOffset(position.Y)
        if type(x) == "number" and type(y) == "number" then return UDim2.fromOffset(x, y) end
    end
    return fallback
end

local function containerState(container)
    local objectPosition = container.Object and container.Object.Position or nil
    local state = {
        Enabled = container.Enabled == true,
        Visible = container.Visible ~= false,
        Options = saveOptions(container),
        Bind = container.Bind and saveBind(container.Bind) or nil,
        Pinned = container.Pinned == true,
        Position = positionState(objectPosition or container.Position),
        Expanded = container.Expanded ~= false,
        Standalone = container.Standalone == true
    }
    if container.Type == "CategoryList" then
        state.ListEnabled = copyTable(container.ListEnabled or {})
        if container.Settings and container.Settings.Profiles then
            local profiles = {}
            for _, profile in ipairs(container.List or {}) do
                local entry = {Name = listName(profile)}
                if profile and profile.Bind then entry.Bind = saveBind(profile.Bind) end
                table.insert(profiles, entry)
            end
            state.List = profiles
        else
            state.List = copyTable(container.List or {})
        end
    end
    if container.Type == "Main" then
        state.Settings = {}
        for name, pane in pairs(cakeware.Settings) do
            if pane and pane.Type == "SettingsPane" then
                state.Settings[name] = saveOptions(pane)
            end
        end
    end
    return state
end

saveContainerBase = function(container, target)
    local state = containerState(container)
    if target then target[container.Name] = state return target end
    return state
end

saveContainer = function(container, target)
    local custom = rawget(container, "Save")
    if type(custom) ~= "function" then
        return saveContainerBase(container, target)
    end
    target = target or {}
    local ok, result = pcall(custom, container, target)
    if not ok then
        return saveContainerBase(container, target)
    end
    -- Custom containers normally write target[Name] themselves.  Also accept
    -- a returned state for small clean-room/third-party components.
    if type(result) == "table" and result ~= target then
        if result[container.Name] ~= nil then
            for name, value in pairs(result) do target[name] = value end
        else
            target[container.Name] = result
        end
    end
    return target
end

loadContainerBase = function(container, data)
    if type(data) ~= "table" then return container end
    local wrapped = data[container.Name]
    if type(wrapped) == "table" and data.Enabled == nil and (data.Options == nil or wrapped.Options ~= nil) then
        data = wrapped
    end
    container._savedOptions = container._savedOptions or {}
    loadOptions(container, data.Options)
    if data.Bind then container.Bind = loadComponent(container.Bind or newComponent(container, "Bind", {}), data.Bind) end
    if data.Visible ~= nil then container.Visible = data.Visible == true end
    if data.Enabled ~= nil then container.Enabled = data.Enabled == true end
    if data.Pinned ~= nil then container.Pinned = data.Pinned == true end
    if data.Expanded ~= nil then container.Expanded = data.Expanded == true end
    if data.Standalone ~= nil then container.Standalone = data.Standalone == true end
    if data.Position then container.Position = positionFromData(data.Position, container.Position) end
    if container.Type == "CategoryList" then
        if container.Settings.Profiles then
            for _, entry in ipairs(data.List or {}) do
                local name = listName(entry)
                local index = listIndex(container.List, name)
                if not index then
                    container:CreateProfile(name, type(entry) == "table" and entry.Bind or nil)
                else
                    local profile = container.List[index]
                    local bindData = type(entry) == "table" and (entry.Bind or entry) or nil
                    if profile and profile.Bind and bindData then loadComponent(profile.Bind, bindData) end
                end
            end
        elseif data.List ~= nil then
            container.List = copyTable(data.List)
        end
        if data.ListEnabled ~= nil then container.ListEnabled = copyTable(data.ListEnabled) end
    end
    if container.Type == "Main" and type(data.Settings) == "table" then
        for name, paneData in pairs(data.Settings) do
            local pane = cakeware.Settings[name]
            if pane and paneData then loadOptions(pane, paneData) end
        end
    end
    if container.Button and container.Button ~= container then
        container.Button.Enabled = container.Enabled == true
        container.Button.Value = container.Button.Enabled
    end
    if container.Object then
        container.Object.Visible = container.Visible ~= false and (container.Type ~= "Overlay" or container.Enabled == true)
        if data.Position then container.Object.Position = container.Position end
    end
    if container.Children then container.Children.Visible = container.Type == "Overlay" and container.Enabled == true end
    refreshComponentUI(container)
    return container
end


loadContainer = function(container, data)
    if type(data) == "table" then
        local wrapped = data[container.Name]
        if type(wrapped) == "table" and data.Enabled == nil and (data.Options == nil or wrapped.Options ~= nil) then
            data = wrapped
        end
    end
    local custom = rawget(container, "Load")
    if type(custom) == "function" then
        local ok, err = pcall(custom, container, data)
        if not ok then warn("could not load " .. tostring(container.Name) .. ": " .. tostring(err)) end
        return container
    end
    return loadContainerBase(container, data)
end

function cakeware:SaveOptions(owner) return saveOptions(owner) end
function cakeware:LoadOptions(owner, data) return loadOptions(owner, data) end

function cakeware:CreateCategory(properties)
    properties = properties or {}
    local name = properties.Name or "Category"
    if cakeware.Categories[name] then return cakeware.Categories[name] end
    local category = newContainer("Category", properties, nil, false)
    category.Name = name
    category.Type = "Category"
    category.Icon = properties.Icon
    category.Size = properties.Size
    category.Expanded = properties.Expanded ~= false
    category.Update = {Event = makeSignal()}
    category.ColorUpdate = {Event = makeSignal()}
    cakeware.Categories[name] = category
    addUnique(allContainers, category)
    return category
end

function cakeware:CreateCategoryList(properties)
    properties = properties or {}
    properties.Profiles = properties.Profiles == true
    local name = properties.Name or "List"
    if cakeware.Categories[name] then return cakeware.Categories[name] end
    local category = newContainer("CategoryList", properties, nil, false)
    category.Name = name
    category.Type = "CategoryList"
    category.List = copyTable(properties.Default or properties.List or {})
    category.ListEnabled = copyTable(properties.DefaultEnabled or {})
    category.Update = {Event = makeSignal()}
    category.ColorUpdate = {Event = makeSignal()}
    cakeware.Categories[name] = category
    addUnique(allContainers, category)
    return category
end

createOverlay = function(properties)
    properties = properties or {}
    local name = properties.Name or "Overlay"
    local existing = cakeware.Overlays.Options[name]
    if existing then return existing end
    local overlay = newContainer("Overlay", properties, nil, false)
    overlay.Name = name
    overlay.Type = "Overlay"
    overlay.Function = properties.Function
    overlay.Tooltip = properties.Tooltip or ""
    overlay.Icon = properties.Icon
    overlay.Position = properties.Position or UDim2.fromOffset(12, 12)
    overlay.Object.Position = overlay.Position
    overlay.Object.Size = properties.CategorySize and UDim2.fromOffset(properties.CategorySize, 200) or UDim2.fromOffset(240, 200)
    overlay.Object.Visible = false
    overlay.Children.Parent = overlay.Object
    overlay.Children.Visible = false
    overlay.Button = newComponent(overlay, "Toggle", {Name = "Enabled", Default = false, NoBind = true})
    overlay.Button.Object.Visible = true
    overlay.Button.Settings.Function = function(enabled) setContainerEnabled(overlay, enabled) end
    overlay.Button.Owner = overlay
    cakeware.Overlays.Options[name] = overlay
    addUnique(cakeware.Overlays.List, overlay)
    cakeware.Categories[name] = overlay
    addUnique(allContainers, overlay)
    addUnique(allComponents, overlay.Button)
    return overlay
end

function cakeware:CreateOverlay(properties) return createOverlay(properties) end

function cakeware:Remove(name)
    local container = cakeware.Modules[name] or cakeware.Legit.Modules[name]
    if not container then return end
    setContainerEnabled(container, false, true)
    runCleanups(container)
    cakeware.Modules[name] = nil
    cakeware.Legit.Modules[name] = nil
    for _, category in pairs(cakeware.Categories) do
        if category.ModuleMap then
            category.ModuleMap[name] = nil
            removeByName(category.ModuleList, name)
        end
    end
    if container.Object then container.Object:Destroy() end
    if container.Children then pcall(function() container.Children:Destroy() end) end
end

function changeProfileList(category, value, enabled)
    if value == nil then
        refreshProfiles()
        fireListChanged(category)
        return category.List
    end
    local name = listName(value)
    if name == "" then return category.List end
    local index = listIndex(category.List, name)
    local shouldRemove = enabled == false or (enabled == nil and index ~= nil)
    if shouldRemove and index then
        if name ~= "default" then
            local entry = category.List[index]
            if entry and entry.Bind and entry.Bind.Destroy then pcall(function() entry.Bind:Destroy() end) end
            table.remove(category.List, index)
            local enabledIndex = listIndex(category.ListEnabled, name)
            if enabledIndex then table.remove(category.ListEnabled, enabledIndex) end
            if delfile then pcall(delfile, cakeware.Directory .. "/profiles/" .. name .. cakeware.Place .. ".txt") end
        end
    elseif not index then
        category:CreateProfile(name)
        table.insert(category.ListEnabled, name)
    elseif enabled == true and not listIndex(category.ListEnabled, name) then
        table.insert(category.ListEnabled, name)
    end
    fireListChanged(category)
    return category.List
end

refreshProfiles = function()
    local profiles = cakeware.Categories.Profiles
    if not profiles then return end
    local names = {default = true, legit = true, silent = true}
    if listfiles then
        local ok, files = pcall(listfiles, cakeware.Directory .. "/profiles")
        if ok and type(files) == "table" then
            for _, path in ipairs(files) do
                local name = tostring(path):match("([^/\\]+)" .. tostring(cakeware.Place) .. "%.txt$")
                if name and name:sub(-8) ~= ".gui.txt" then names[name] = true end
            end
        end
    end
    for name in pairs(names) do
        if not listIndex(profiles.List, name) then profiles:CreateProfile(name) end
    end
end

local function detachRendered()
    for object in pairs(renderedObjects) do
        if object and object.Parent then object.Parent = componentStore end
    end
    clearTable(renderedObjects)
end

local function claim(object, parent)
    if not object then return nil end
    object.Parent = parent
    renderedObjects[object] = true
    return object
end

local function ensureView(object)
    local view = object:FindFirstChild("CakewareView")
    if not view then view = makeFrame(object, "CakewareView", UDim2.fromScale(1, 1), Palette.Card, 1, 0) end
    view.BackgroundTransparency = 1
    view.Active = false
    for _, child in ipairs(view:GetChildren()) do child:Destroy() end
    return view
end

local function paintSwitch(component, switch, knob)
    if not switch or not knob then return end
    local enabled = component.Enabled == true or component.Rainbow == true
    switch.BackgroundColor3 = enabled and accentColor() or Palette.Outline
    switch.BackgroundTransparency = enabled and 0 or 0.25
    knob.Position = UDim2.fromOffset(enabled and 17 or 2, 2)
    knob.BackgroundColor3 = enabled and Color3.new(1, 1, 1) or Palette.Muted
end

local function makeSwitch(parent, component, position)
    local switch = makeButton(parent, "Switch", "", UDim2.fromOffset(34, 18), position)
    switch.BackgroundColor3 = Palette.Outline
    switch.BackgroundTransparency = 0.25
    addCorner(switch, UDim.new(1, 0))
    local knob = makeFrame(switch, "Knob", UDim2.fromOffset(14, 14), Palette.Muted, 0, 7)
    knob.Position = UDim2.fromOffset(2, 2)
    switch.MouseButton1Click:Connect(function() component:Toggle() end)
    paintSwitch(component, switch, knob)
    return switch, knob
end

local function valueText(component)
    if component.Type == "Slider" then
        local suffix = component.Settings.Suffix
        local suffixText = ""
        if type(suffix) == "function" then
            local ok, result = pcall(suffix, component.Value)
            if ok then suffixText = " " .. tostring(result) end
        elseif type(suffix) == "string" then suffixText = " " .. suffix end
        return tostring(component.Value) .. suffixText
    elseif component.Type == "TwoSlider" then
        return tostring(component.ValueMin) .. " – " .. tostring(component.ValueMax)
    elseif component.Type == "Dropdown" or component.Type == "TextBox" then
        return tostring(component.Value or "")
    elseif component.Type == "ColorSlider" then
        return ColorLibrary.Format(Color3.fromHSV(component.Hue, component.Sat, component.Value))
    elseif component.Type == "TextList" or component.Type == "CategoryList" then
        return tostring(#component.ListEnabled) .. " / " .. tostring(#component.List)
    elseif component.Type == "Font" then
        return fontName(component.Value)
    elseif component.Type == "Bind" then
        return #component.Keys > 0 and table.concat(component.Keys, " + ") or "Bind"
    end
    return ""
end

local function openChoicePopup(component)
    if not component.Object then return end
    local old = scaledGui:FindFirstChild("ChoicePopup")
    if old then old:Destroy() end
    local list = component.List or {}
    local popup = makeFrame(scaledGui, "ChoicePopup", UDim2.fromOffset(210, math.max(80, #list * 30 + 12)), Palette.Panel, 0.04, 8)
    popup.Position = UDim2.fromOffset(math.min(component.Object.AbsolutePosition.X, 1000), math.min(component.Object.AbsolutePosition.Y + 36, 700))
    addStroke(popup, Palette.Outline, 1)
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 3)
    layout.Parent = popup
    addPadding(popup, 6, 6, 6, 6)
    for _, entry in ipairs(list) do
        local name = listName(entry)
        local button = makeButton(popup, "Choice", name, UDim2.new(1, 0, 0, 26))
        button.TextXAlignment = Enum.TextXAlignment.Left
        button.BackgroundTransparency = name == tostring(component.Value) and 0.05 or 0.25
        button.MouseButton1Click:Connect(function()
            component:SetValue(entry)
            popup:Destroy()
        end)
    end
    return popup
end

local function openTextListEditor(component)
    if not component.Object then return end
    local old = scaledGui:FindFirstChild("ListEditor")
    if old then old:Destroy() end
    local popup = makeFrame(scaledGui, "ListEditor", UDim2.fromOffset(330, 390), Palette.Panel, 0.04, 10)
    popup.Position = UDim2.fromOffset(math.min(component.Object.AbsolutePosition.X, 900), math.min(component.Object.AbsolutePosition.Y + 30, 500))
    addStroke(popup, Palette.Outline, 1)
    makeLabel(popup, "Title", component.Name, 15, Palette.Text, UDim2.fromOffset(12, 10), UDim2.fromOffset(250, 24))
    local close = makeButton(popup, "Close", "×", UDim2.fromOffset(28, 26), UDim2.new(1, -40, 0, 8))
    close.MouseButton1Click:Connect(function() popup:Destroy() end)
    local input = makeTextBox(popup, "NewEntry", component.Settings.Placeholder or "Add entry", UDim2.fromOffset(12, 44), UDim2.fromOffset(230, 30))
    local add = makeButton(popup, "Add", "Add", UDim2.fromOffset(66, 30), UDim2.fromOffset(250, 44))
    local scroll = makeScroll(popup, "Entries", UDim2.fromOffset(12, 84), UDim2.fromOffset(306, 292))
    local function refresh()
        for _, child in ipairs(scroll:GetChildren()) do
            if not child:IsA("UIListLayout") then child:Destroy() end
        end
        for _, entry in ipairs(component.List) do
            local name = listName(entry)
            local row = makeFrame(scroll, "Entry", UDim2.new(1, 0, 0, 30), Palette.Input, 0.12, 5)
            local enabled = listIndex(component.ListEnabled, name) ~= nil
            makeLabel(row, "Name", name, 12, enabled and Palette.Text or Palette.Muted, UDim2.fromOffset(8, 0), UDim2.new(1, -76, 1, 0))
            local toggle = makeButton(row, "Enabled", enabled and "On" or "Off", UDim2.fromOffset(38, 22), UDim2.new(1, -68, 0, 4))
            toggle.MouseButton1Click:Connect(function()
                if enabled then
                    for index = #component.ListEnabled, 1, -1 do
                        if listName(component.ListEnabled[index]) == name then table.remove(component.ListEnabled, index) end
                    end
                else table.insert(component.ListEnabled, entry) end
                component:ChangeValue()
                refresh()
            end)
            local remove = makeButton(row, "Remove", "×", UDim2.fromOffset(26, 22), UDim2.new(1, -28, 0, 4))
            remove.MouseButton1Click:Connect(function()
                component:ChangeValue(name)
                refresh()
            end)
        end
    end
    add.MouseButton1Click:Connect(function()
        if input.Text ~= "" then component:ChangeValue(input.Text) input.Text = "" end
        refresh()
    end)
    input.FocusLost:Connect(function(enter) if enter and input.Text ~= "" then component:ChangeValue(input.Text) input.Text = "" refresh() end end)
    refresh()
    return popup
end

local function openColorPopup(component)
    if not component.Object then return end
    local old = scaledGui:FindFirstChild("ColorPopup")
    if old then old:Destroy() end
    local popup = makeFrame(scaledGui, "ColorPopup", UDim2.fromOffset(270, 330), Palette.Panel, 0.03, 10)
    popup.Position = UDim2.fromOffset(math.min(component.Object.AbsolutePosition.X - 220, 1100), math.min(component.Object.AbsolutePosition.Y + 20, 650))
    addStroke(popup, accentColor(), 1)
    makeLabel(popup, "Title", "Color", 15, Palette.Text, UDim2.fromOffset(12, 10), UDim2.fromOffset(160, 24))
    local close = makeButton(popup, "Close", "×", UDim2.fromOffset(28, 26), UDim2.new(1, -40, 0, 8))
    close.MouseButton1Click:Connect(function() popup:Destroy() end)
    local preview = makeFrame(popup, "Preview", UDim2.fromOffset(246, 92), Color3.fromHSV(component.Hue, component.Sat, component.Value), 0, 6)
    preview.Position = UDim2.fromOffset(12, 42)
    local hex = makeTextBox(popup, "Hex", "#RRGGBB", UDim2.fromOffset(12, 146), UDim2.fromOffset(246, 30))
    hex.Text = ColorLibrary.Format(Color3.fromHSV(component.Hue, component.Sat, component.Value))
    local function update()
        preview.BackgroundColor3 = Color3.fromHSV(component.Hue, component.Sat, component.Value)
        hex.Text = ColorLibrary.Format(preview.BackgroundColor3)
        component:SetValue(component.Hue, component.Sat, component.Value, component.Opacity)
    end
    local function sliderRow(y, label, get, set)
        makeLabel(popup, "Label" .. y, label, 11, Palette.Muted, UDim2.fromOffset(12, y), UDim2.fromOffset(70, 18))
        local track = makeFrame(popup, "Track" .. y, UDim2.fromOffset(150, 5), Palette.Outline, 0.2, 3)
        track.Position = UDim2.fromOffset(106, y + 7)
        local fill = makeFrame(track, "Fill", UDim2.fromScale(0, 1), accentColor(), 0, 3)
        local function paint()
            local value = math.clamp(get(), 0, 1)
            fill.Size = UDim2.fromScale(value, 1)
        end
        track.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
            local function move(position)
                local ratio = math.clamp((position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
                set(ratio)
                paint()
                update()
            end
            move(input.Position)
            local connection
            connection = input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.Change then move(input.Position)
                elseif input.UserInputState == Enum.UserInputState.End then connection:Disconnect() end
            end)
        end)
        paint()
    end
    sliderRow(184, "Hue", function() return component.Hue end, function(value) component.Hue = value end)
    sliderRow(214, "Sat", function() return component.Sat end, function(value) component.Sat = value end)
    sliderRow(244, "Value", function() return component.Value end, function(value) component.Value = value end)
    sliderRow(274, "Alpha", function() return component.Opacity end, function(value) component.Opacity = value end)
    hex.FocusLost:Connect(function(enter)
        if not enter then return end
        local color = ColorLibrary.Parse(hex.Text)
        if color then
            local h, s, v = Color3.toHSV(color)
            component.Hue, component.Sat, component.Value = h, s, v
            update()
        end
    end)
    return popup
end

local function addRangeTrack(parent, component, isMax, y)
    local track = makeFrame(parent, isMax and "MaxTrack" or "MinTrack", UDim2.fromOffset(250, 5), Palette.Outline, 0.2, 3)
    track.Position = UDim2.fromOffset(12, y)
    local fill = makeFrame(track, "Fill", UDim2.fromScale(0.5, 1), accentColor(), 0, 3)
    local function paint()
        local low = (component.ValueMin - component.Min) / math.max(component.Max - component.Min, 0.0001)
        local high = (component.ValueMax - component.Min) / math.max(component.Max - component.Min, 0.0001)
        fill.Position = UDim2.fromScale(isMax and low or 0, 0)
        fill.Size = UDim2.fromScale(isMax and 1 - low or high, 1)
    end
    track.InputBegan:Connect(function(input)
        if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
        local ratio = math.clamp((input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
        component:SetValue(isMax, component.Min + ratio * (component.Max - component.Min))
        paint()
    end)
    paint()
    return track
end

ensureComponentUI = function(component, parent)
    if not component or not component.Object then return end
    parent = parent or component.Object.Parent
    claim(component.Object, parent)
    component._viewMode = "option"
    component._viewParent = parent
    component.Object.Visible = component.Visible ~= false
    component.Object.BackgroundColor3 = Palette.Input
    component.Object.BackgroundTransparency = 0.12
    component.Object.Size = component.Type == "TwoSlider" and UDim2.new(1, 0, 0, 58) or component.Type == "Targets" and UDim2.new(1, 0, 0, 82) or UDim2.new(1, 0, 0, 44)
    if component.Type == "HotbarList" and rawget(component, "AddHotbar") then return end
    local view = ensureView(component.Object)
    local title = makeLabel(view, "Title", component.Name, 12, Palette.Text, UDim2.fromOffset(10, 5), UDim2.new(1, -120, 0, 18))
    local value = makeLabel(view, "Value", valueText(component), 11, Palette.Muted, UDim2.new(1, -118, 0, 5), UDim2.fromOffset(108, 18))
    value.TextXAlignment = Enum.TextXAlignment.Right
    if component.Type == "Toggle" or component.Type == "TargetsButton" then
        local switch, knob = makeSwitch(view, component, UDim2.new(1, -44, 0, 12))
        component._switch, component._knob = switch, knob
        component.Object.MouseButton1Click:Connect(function() if not component._optionConnected then component:Toggle() end end)
    elseif component.Type == "Slider" then
        local track = makeFrame(view, "Track", UDim2.fromOffset(250, 5), Palette.Outline, 0.2, 3)
        track.Position = UDim2.fromOffset(10, 31)
        local fill = makeFrame(track, "Fill", UDim2.fromScale(0, 1), accentColor(), 0, 3)
        local function paint()
            fill.Size = UDim2.fromScale(math.clamp((component.Value - component.Min) / math.max(component.Max - component.Min, 0.0001), 0, 1), 1)
        end
        track.InputBegan:Connect(function(input)
            if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
            local ratio = math.clamp((input.Position.X - track.AbsolutePosition.X) / math.max(track.AbsoluteSize.X, 1), 0, 1)
            component:SetValue(component.Min + ratio * (component.Max - component.Min), nil, true)
            paint()
        end)
        paint()
        component._fill = fill
    elseif component.Type == "TwoSlider" then
        title.Size = UDim2.new(1, -120, 0, 18)
        addRangeTrack(view, component, false, 27)
        addRangeTrack(view, component, true, 43)
    elseif component.Type == "Dropdown" or component.Type == "Font" then
        local button = makeButton(view, "Choice", valueText(component), UDim2.fromOffset(126, 27), UDim2.new(1, -136, 0, 8))
        button.MouseButton1Click:Connect(function() openChoicePopup(component) end)
    elseif component.Type == "ColorSlider" then
        local swatch = makeButton(view, "Color", "", UDim2.fromOffset(54, 27), UDim2.new(1, -64, 0, 8))
        swatch.BackgroundColor3 = Color3.fromHSV(component.Hue, component.Sat, component.Value)
        swatch.MouseButton1Click:Connect(function() openColorPopup(component) end)
        component._swatch = swatch
    elseif component.Type == "TextBox" then
        local input = makeTextBox(view, "Input", component.Placeholder or component.Name, UDim2.new(1, -156, 0, 7), UDim2.fromOffset(146, 29))
        input.Text = tostring(component.Value or "")
        input.FocusLost:Connect(function(enter) component:SetValue(input.Text, enter) end)
    elseif component.Type == "TextList" or component.Type == "CategoryList" then
        local button = makeButton(view, "List", valueText(component), UDim2.fromOffset(126, 27), UDim2.new(1, -136, 0, 8))
        button.MouseButton1Click:Connect(function() openTextListEditor(component) end)
    elseif component.Type == "Bind" then
        local button = makeButton(view, "Bind", valueText(component), UDim2.fromOffset(126, 27), UDim2.new(1, -136, 0, 8))
        button.MouseButton1Click:Connect(function()
            listeningBind = component
            button.Text = "Press a key…"
        end)
    elseif component.Type == "Button" then
        title.Position = UDim2.fromScale(0, 0)
        title.Size = UDim2.fromScale(1, 1)
        title.TextXAlignment = Enum.TextXAlignment.Center
        value.Visible = false
        component.Object.MouseButton1Click:Connect(function() component:Toggle() end)
    elseif component.Type == "Targets" then
        value.Visible = false
        title.Size = UDim2.new(1, -20, 0, 18)
        local names = {"Players", "NPCs", "Walls", "Invisible"}
        for index, name in ipairs(names) do
            local child = component[name]
            if child then
                local button = makeButton(view, name, name:sub(1, 1), UDim2.fromOffset(42, 25), UDim2.fromOffset(10 + (index - 1) * 48, 30))
                button.BackgroundColor3 = child.Enabled and accentColor() or Palette.Outline
                button.MouseButton1Click:Connect(function()
                    child:Toggle()
                    button.BackgroundColor3 = child.Enabled and accentColor() or Palette.Outline
                end)
            end
        end
        if component.Priority then
            local priority = makeButton(view, "Priority", component.Priority.Value, UDim2.fromOffset(100, 25), UDim2.fromOffset(210, 30))
            priority.MouseButton1Click:Connect(function()
                local list = component.Priority.List
                local index = listIndex(list, tostring(component.Priority.Value)) or 1
                component.Priority:SetValue(list[index % #list + 1])
                priority.Text = component.Priority.Value
            end)
        end
    end
    component._uiBuilt = true
end

ensureContainerUI = function(container, parent, mode)
    if not container or not container.Object then return end
    parent = parent or container.Object.Parent
    mode = mode or "module"
    if mode ~= "nav" then claim(container.Object, parent) end
    container.Object.Parent = parent
    container._viewMode = mode
    container._viewParent = parent
    container.Object.Visible = container.Visible ~= false
    container.Object.Size = mode == "nav" and UDim2.fromOffset(76, 32) or UDim2.new(1, 0, 0, 54)
    container.Object.BackgroundColor3 = container.Enabled and Palette.Card or Palette.Input
    container.Object.BackgroundTransparency = mode == "nav" and (currentCategory == container and 0.04 or 0.35) or 0.12
    local view = ensureView(container.Object)
    if mode == "nav" then
        makeLabel(view, "Title", displayNames[container.Name] or container.Name, 11, currentCategory == container and accentColor() or Palette.Muted, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
        if not container._navConnected then
            container._navConnected = true
            container.Object.MouseButton1Click:Connect(function() selectCategory(container.Name) end)
        end
    elseif mode == "module" then
        makeLabel(view, "Title", container.Name, 13, container.Enabled and Palette.Text or Palette.Muted, UDim2.fromOffset(12, 7), UDim2.new(1, -92, 0, 20))
        makeLabel(view, "Tooltip", tostring(container.Tooltip or ""):sub(1, 58), 10, Palette.Muted, UDim2.fromOffset(12, 29), UDim2.new(1, -92, 0, 16))
        local switch, knob = makeSwitch(view, container, UDim2.new(1, -46, 0, 17))
        container._switch, container._knob = switch, knob
        if container.Bind then
            local bind = makeButton(view, "Bind", #container.Bind.Keys > 0 and table.concat(container.Bind.Keys, "+") or "Bind", UDim2.fromOffset(48, 20), UDim2.new(1, -100, 0, 16))
            bind.BackgroundTransparency = 0.5
            bind.MouseButton1Click:Connect(function() listeningBind = container.Bind end)
        end
        if not container._cardConnected then
            container._cardConnected = true
            container.Object.MouseButton1Click:Connect(function()
                selectedModule = container
                currentCategory = container.CategoryRef
                renderCategory()
            end)
        end
    end
    container._uiBuilt = true
end

refreshComponentUI = function(component)
    if not component or not component.Object then return end
    if component._viewMode and component.Object.Parent and component.Object.Parent ~= componentStore then
        if component.Type == "Module" or component.Type == "Category" or component.Type == "CategoryList" or component.Type == "SettingsPane" or component.Type == "Legit" then
            ensureContainerUI(component, component.Object.Parent, component._viewMode)
        else ensureComponentUI(component, component.Object.Parent) end
    elseif component._switch and component._knob then paintSwitch(component, component._switch, component._knob) end
end

local function makePanel(parent, name, position, size)
    local panel = makeFrame(parent, name, size, Palette.Panel, 0.06, 9)
    panel.Position = position
    addStroke(panel, Palette.Outline, 1)
    return panel
end

local function scrollCanvas(scroll, layout)
    pcall(function() scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y end)
    layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
        scroll.CanvasSize = UDim2.fromOffset(0, layout.AbsoluteContentSize.Y)
    end)
end

local function newBody()
    detachRendered()
    if bodyRoot then bodyRoot:Destroy() end
    bodyRoot = makeFrame(clickGui, "Body", UDim2.fromOffset(680, 700), Palette.Shell, 1, 0)
    bodyRoot.Position = UDim2.fromOffset(0, 110)
    return bodyRoot
end

local function filteredModules(modules)
    local result = {}
    local query = searchText:lower()
    for _, module in ipairs(modules or {}) do
        if module.Visible ~= false and (query == "" or module.Name:lower():find(query, 1, true) or tostring(module.Tooltip or ""):lower():find(query, 1, true)) then
            table.insert(result, module)
        end
    end
    table.sort(result, function(a, b) return a.Name < b.Name end)
    return result
end

local function renderModuleBrowser(body, category, modules, title)
    local left = makePanel(body, "Modules", UDim2.fromOffset(12, 12), UDim2.fromOffset(300, 676))
    makeLabel(left, "Heading", title or displayNames[category.Name] or category.Name, 16, Palette.Text, UDim2.fromOffset(14, 12), UDim2.fromOffset(220, 24))
    makeLabel(left, "Count", tostring(#modules) .. " modules", 10, Palette.Muted, UDim2.fromOffset(14, 36), UDim2.fromOffset(200, 16))
    local list, layout = makeScroll(left, "ModuleList", UDim2.fromOffset(10, 60), UDim2.fromOffset(280, 604))
    scrollCanvas(list, layout)
    modules = filteredModules(modules)
    if #modules == 0 then makeLabel(list, "Empty", "No modules found", 12, Palette.Muted, UDim2.fromOffset(12, 20), UDim2.fromOffset(240, 30)) end
    local visible = {}
    for index, module in ipairs(modules) do
        module.Object.LayoutOrder = index
        ensureContainerUI(module, list, "module")
        table.insert(visible, module)
    end
    if selectedModule and not table.find(visible, selectedModule) then selectedModule = nil end
    if not selectedModule and #visible > 0 then selectedModule = visible[1] end
    local right = makePanel(body, "Options", UDim2.fromOffset(324, 12), UDim2.fromOffset(344, 676))
    if not selectedModule then
        makeLabel(right, "Empty", "Select a module", 14, Palette.Muted, UDim2.fromOffset(18, 20), UDim2.fromOffset(300, 30))
        return
    end
    makeLabel(right, "ModuleTitle", selectedModule.Name, 18, Palette.Text, UDim2.fromOffset(16, 14), UDim2.fromOffset(310, 26))
    makeLabel(right, "ModuleTooltip", tostring(selectedModule.Tooltip or ""), 11, Palette.Muted, UDim2.fromOffset(16, 44), UDim2.new(1, -32, 0, 48))
    local options, optionLayout = makeScroll(right, "OptionsList", UDim2.fromOffset(10, 102), UDim2.fromOffset(324, 562))
    scrollCanvas(options, optionLayout)
    for index, option in ipairs(selectedModule.OptionList) do
        option.Object.LayoutOrder = index
        ensureComponentUI(option, options)
    end
    if #selectedModule.OptionList == 0 then makeLabel(options, "Empty", "No settings", 12, Palette.Muted, UDim2.fromOffset(12, 20), UDim2.fromOffset(280, 30)) end
end

local function renderListCategory(body, category)
    local left = makePanel(body, "List", UDim2.fromOffset(12, 12), UDim2.fromOffset(400, 676))
    makeLabel(left, "Heading", displayNames[category.Name] or category.Name, 17, Palette.Text, UDim2.fromOffset(14, 12), UDim2.fromOffset(250, 24))
    local input = makeTextBox(left, "NewEntry", category.Name == "Profiles" and "Profile name" or "Add name", UDim2.fromOffset(14, 48), UDim2.fromOffset(280, 32))
    local add = makeButton(left, "Add", "Add", UDim2.fromOffset(82, 32), UDim2.fromOffset(302, 48))
    local function addEntry()
        if input.Text == "" then return end
        category:ChangeValue(input.Text)
        input.Text = ""
        renderCategory()
    end
    add.MouseButton1Click:Connect(addEntry)
    input.FocusLost:Connect(function(enter) if enter then addEntry() end end)
    if category.Name == "Friends" or category.Name == "Targets" then
        local players = makeButton(left, "Online", "Add online player", UDim2.fromOffset(150, 32), UDim2.fromOffset(14, 88))
        players.MouseButton1Click:Connect(openPlayerList)
    end
    local scroll, layout = makeScroll(left, "Entries", UDim2.fromOffset(12, 132), UDim2.fromOffset(376, 526))
    scrollCanvas(scroll, layout)
    for index, entry in ipairs(category.List) do
        local name = listName(entry)
        local row = makeFrame(scroll, "Entry", UDim2.new(1, 0, 0, 38), Palette.Input, 0.12, 6)
        row.LayoutOrder = index
        local enabled = listIndex(category.ListEnabled, name) ~= nil
        makeLabel(row, "Name", name, 12, enabled and Palette.Text or Palette.Muted, UDim2.fromOffset(10, 0), UDim2.new(1, -100, 1, 0))
        local toggle = makeButton(row, "Toggle", enabled and "On" or "Off", UDim2.fromOffset(48, 24), UDim2.new(1, -112, 0, 7))
        toggle.MouseButton1Click:Connect(function()
            if enabled then
                for i = #category.ListEnabled, 1, -1 do if listName(category.ListEnabled[i]) == name then table.remove(category.ListEnabled, i) end end
            else table.insert(category.ListEnabled, entry) end
            category:ChangeValue()
            renderCategory()
        end)
        local open = makeButton(row, "Open", category.Name == "Profiles" and "Use" or "Edit", UDim2.fromOffset(48, 24), UDim2.new(1, -58, 0, 7))
        open.MouseButton1Click:Connect(function()
            if category.Name == "Profiles" then
                cakeware:Save(name)
                cakeware:Load(true)
                refreshProfiles()
            else openTextListEditor(category) end
        end)
        local remove = makeButton(row, "Remove", "×", UDim2.fromOffset(26, 24), UDim2.new(1, -32, 0, 7))
        remove.MouseButton1Click:Connect(function() category:ChangeValue(name) renderCategory() end)
    end
    local right = makePanel(body, "Options", UDim2.fromOffset(424, 12), UDim2.fromOffset(244, 676))
    makeLabel(right, "Heading", "Options", 16, Palette.Text, UDim2.fromOffset(14, 12), UDim2.fromOffset(200, 24))
    local options, optionLayout = makeScroll(right, "OptionsList", UDim2.fromOffset(10, 48), UDim2.fromOffset(224, 610))
    scrollCanvas(options, optionLayout)
    for _, option in ipairs(category.OptionList) do ensureComponentUI(option, options) end
end

local function renderMain(body)
    local main = cakeware.Categories.Main
    if not main then return end
    local left = makePanel(body, "Panes", UDim2.fromOffset(12, 12), UDim2.fromOffset(210, 676))
    makeLabel(left, "Heading", "Interface", 17, Palette.Text, UDim2.fromOffset(14, 12), UDim2.fromOffset(180, 24))
    local names = {"Modules", "GUI", "Settings", "Notifications", "General"}
    for index, name in ipairs(names) do
        if cakeware.Settings[name] then
            local button = makeButton(left, name, name, UDim2.new(1, -28, 0, 36), UDim2.fromOffset(14, 52 + (index - 1) * 44))
            button.BackgroundColor3 = main.Active == name and accentColor() or Palette.Input
            button.TextColor3 = main.Active == name and textColorFor(accentColor()) or Palette.Text
            button.MouseButton1Click:Connect(function() main.Active = name renderCategory() end)
        end
    end
    local right = makePanel(body, "Settings", UDim2.fromOffset(234, 12), UDim2.fromOffset(434, 676))
    local active = main.Active or "Settings"
    local pane = cakeware.Settings[active] or cakeware.Settings.Settings
    makeLabel(right, "Heading", active, 18, Palette.Text, UDim2.fromOffset(16, 14), UDim2.fromOffset(380, 26))
    if pane then
        local scroll, layout = makeScroll(right, "SettingsList", UDim2.fromOffset(12, 54), UDim2.fromOffset(410, 606))
        scrollCanvas(scroll, layout)
        for _, option in ipairs(pane.OptionList) do ensureComponentUI(option, scroll) end
    end
end

renderCategory = function()
    if not guiBuilt then return end
    if currentLegacy == "Legit" then renderLegit() return end
    local category = type(currentCategory) == "table" and currentCategory or cakeware.Categories[currentCategory or currentPage]
    if not category then category = cakeware.Categories.Main end
    currentCategory = category
    currentPage = category and category.Name or "Main"
    local body = newBody()
    if not category then return end
    if category.Name == "Main" then renderMain(body)
    elseif category.Type == "CategoryList" then renderListCategory(body, category)
    else
        local modules = category.ModuleList
        if category.Name == "Favorites" then
            modules = {}
            for _, module in pairs(cakeware.Modules) do if module.Favorited then table.insert(modules, module) end end
            for _, module in pairs(cakeware.Legit.Modules) do if module.Favorited then table.insert(modules, module) end end
        end
        renderModuleBrowser(body, category, modules, displayNames[category.Name] or category.Name)
    end
    renderNavigation()
end
showCategory = renderCategory

selectCategory = function(name)
    local category = cakeware.Categories[name]
    if not category then return end
    currentCategory = category
    currentPage = name
    currentLegacy = nil
    selectedModule = nil
    if legitWindow then legitWindow.Visible = false end
    clickGui.Visible = true
    cakeware.ClickGuiOpen = true
    renderCategory()
end

renderNavigation = function()
    if not navRoot then return end
    local index = 0
    for _, name in ipairs(categoryOrder) do
        local category = cakeware.Categories[name]
        if category and category.Type ~= "Overlay" then
            index += 1
            category.Object.LayoutOrder = index
            ensureContainerUI(category, navRoot, "nav")
            category.Object.Visible = category.Enabled ~= false
        end
    end
end

local function ensureLegitWindow()
    if legitWindow then return end
    legitWindow = makeFrame(scaledGui, "LegitGUI", UDim2.fromOffset(680, 840), Palette.Shell, 0.08, 14)
    legitWindow.AnchorPoint = Vector2.new(0.5, 0.5)
    legitWindow.Position = UDim2.fromScale(0.5, 0.5)
    legitWindow.Visible = false
    addStroke(legitWindow, Palette.Outline, 1)
    local header = makeFrame(legitWindow, "Header", UDim2.new(1, 0, 0, 62), Palette.Panel, 0.04, 0)
    makeLabel(header, "Title", "Legit mode", 19, Palette.Text, UDim2.fromOffset(18, 16), UDim2.fromOffset(250, 28))
    local back = makeButton(header, "Back", "← Blatant", UDim2.fromOffset(100, 30), UDim2.new(1, -116, 0, 16))
    back.MouseButton1Click:Connect(function() cakeware.Legit:Close() end)
    legitContent = makeFrame(legitWindow, "Content", UDim2.fromOffset(680, 778), Palette.Shell, 1, 0)
    legitContent.Position = UDim2.fromOffset(0, 62)
    cakeware.Legit.Window = legitWindow
    cakeware.Legit.Object = legitWindow
    cakeware.Legit.Children = legitContent
end

renderLegit = function()
    ensureLegitWindow()
    detachRendered()
    for _, child in ipairs(legitContent:GetChildren()) do child:Destroy() end
    local left = makePanel(legitContent, "LegitModules", UDim2.fromOffset(12, 12), UDim2.fromOffset(300, 754))
    makeLabel(left, "Heading", "Legit modules", 16, Palette.Text, UDim2.fromOffset(14, 12), UDim2.fromOffset(250, 24))
    local list, layout = makeScroll(left, "List", UDim2.fromOffset(10, 50), UDim2.fromOffset(280, 690))
    scrollCanvas(list, layout)
    local modules = filteredModules(cakeware.Legit.ModuleList)
    for index, module in ipairs(modules) do
        module.Object.LayoutOrder = index
        ensureContainerUI(module, list, "module")
    end
    if not selectedModule or not cakeware.Legit.Modules[selectedModule.Name] then selectedModule = modules[1] end
    local right = makePanel(legitContent, "LegitOptions", UDim2.fromOffset(324, 12), UDim2.fromOffset(344, 754))
    if selectedModule then
        makeLabel(right, "Title", selectedModule.Name, 18, Palette.Text, UDim2.fromOffset(16, 14), UDim2.fromOffset(300, 26))
        local options, optionLayout = makeScroll(right, "Options", UDim2.fromOffset(10, 54), UDim2.fromOffset(324, 686))
        scrollCanvas(options, optionLayout)
        for _, option in ipairs(selectedModule.OptionList) do ensureComponentUI(option, options) end
    else makeLabel(right, "Empty", "No Legit modules", 12, Palette.Muted, UDim2.fromOffset(16, 20), UDim2.fromOffset(280, 30)) end
end

function cakeware.Legit:Open(name)
    ensureLegitWindow()
    setGuiVisible(true)
    currentLegacy = "Legit"
    clickGui.Visible = false
    legitWindow.Visible = true
    if name and cakeware.Legit.Modules[name] then selectedModule = cakeware.Legit.Modules[name] end
    renderLegit()
end
function cakeware.Legit:Close()
    if legitWindow then legitWindow.Visible = false end
    currentLegacy = nil
    clickGui.Visible = true
    cakeware.ClickGuiOpen = true
    renderCategory()
end

function cakeware.Legit:CreateModule(properties) return createModule(self, properties, true) end


-- ---------------------------------------------------------------------------
-- Lifecycle, persistence, and the small executor-facing helpers used by the
-- game/library chunks.  These are deliberately kept independent of the UI
-- renderer so registrations can happen before the first menu is painted.
-- ---------------------------------------------------------------------------

local notificationList, notificationCache = {}, {}
local stagedBuilds, windowsMounted = {}, false
local loadGeneration = 0
local loadCalled = false
local deferredLoads = 0
local canSave = true

local function stageBuild(callback)
    if type(callback) ~= "function" then return end
    if windowsMounted then
        local ok, err = pcall(callback)
        if not ok then warn("[cakeware] staged GUI callback failed: " .. tostring(err)) end
    else
        table.insert(stagedBuilds, callback)
    end
end

local function mountWindows()
    if windowsMounted then return end
    windowsMounted = true
    while #stagedBuilds > 0 do
        local callback = table.remove(stagedBuilds, 1)
        local ok, err = pcall(callback)
        if not ok then warn("[cakeware] staged GUI callback failed: " .. tostring(err)) end
    end
end

local function readJSON(path)
    if not path or not isfile or not isfile(path) or not readfile then return nil end
    local ok, result = pcall(function()
        local text = readfile(path)
        if type(text) ~= "string" or text == "" then return nil end
        return HttpService:JSONDecode(text)
    end)
    if ok and type(result) == "table" then return result end
    return nil
end

local function writeJSON(path, data)
    if not path or not writefile then return false, "file writing is unavailable" end
    local ok, encoded = pcall(HttpService.JSONEncode, HttpService, data)
    if not ok then return false, encoded end
    return pcall(writefile, path, encoded)
end

local function profileFile(profile)
    return cakeware.Directory .. "/profiles/" .. tostring(profile or cakeware.Profile) .. tostring(cakeware.Place) .. ".txt"
end

local function guiFile()
    return cakeware.Directory .. "/profiles/" .. tostring(game.GameId or game.PlaceId or cakeware.Place) .. ".gui.txt"
end

local function notificationsAreEnabled()
    local notifications = cakeware.Notifications
    if type(notifications) == "table" then return notifications.Enabled ~= false end
    return true
end

createNotification = function(self, title, text, duration, kind, reuse)
    if not notificationsAreEnabled() or not notificationRoot then return nil end
    local entry = reuse and notificationCache[reuse] or nil
    if not entry or not entry.Object or not entry.Object.Parent then
        local object = makeFrame(notificationRoot, "Notification", UDim2.fromOffset(300, 58), Palette.Panel, 0.08, 9)
        object.Position = UDim2.new(1, -314, 1, -70)
        object.Visible = false
        addStroke(object, Palette.Outline, 1)
        local titleLabel = makeLabel(object, "Title", "", 13, Palette.Text, UDim2.fromOffset(12, 7), UDim2.new(1, -24, 0, 18))
        local textLabel = makeLabel(object, "Text", "", 11, Palette.Muted, UDim2.fromOffset(12, 27), UDim2.new(1, -24, 0, 24))
        textLabel.TextWrapped = true
        entry = {Object = object, Title = titleLabel, Text = textLabel}
        table.insert(notificationList, entry)
        if reuse then notificationCache[reuse] = entry end
    end
    entry.Title.Text = tostring(title or "")
    entry.Text.Text = tostring(text or "")
    entry.Object.Visible = true
    entry.Object.Position = UDim2.new(1, -314, 1, -70)
    if duration and duration > 0 and task and task.delay then
        task.delay(duration, function()
            if entry.Object and entry.Object.Parent then entry.Object:Destroy() end
            for index = #notificationList, 1, -1 do
                if notificationList[index] == entry then table.remove(notificationList, index) end
            end
        end)
    end
    return entry
end

function cakeware:CreateNotification(...)
    return createNotification(self, ...)
end

queueSave = function()
    saveGeneration += 1
    local generation = saveGeneration
    if not cakeware.Loaded or not task or not task.delay then return end
    task.delay(0.2, function()
        if generation == saveGeneration and cakeware.Loaded then pcall(function() cakeware:Save() end) end
    end)
end

function cakeware:QueueSave() return queueSave() end

local function collectConfig(guiData, mainData)
    for name, category in pairs(cakeware.Categories) do
        if category and category.Type == "Assistant" then
            local scratch = {}
            if rawget(category, "Save") then
                local ok = pcall(category.Save, category, scratch)
                if ok then guiData.Categories.Assistant = scratch.Assistant or scratch end
            else
                guiData.Categories.Assistant = {
                    Collapsed = category.Collapsed == true,
                    Position = category.Position and {X = category.Position.X.Offset, Y = category.Position.Y.Offset} or nil
                }
            end
        elseif category.Type == "Overlay" then
            saveContainer(category, mainData.Categories)
        else
            saveContainer(category, guiData.Categories)
        end
    end
    for name, module in pairs(cakeware.Modules) do saveContainer(module, mainData.Modules) end
    for name, module in pairs(cakeware.Legit.Modules) do saveContainer(module, mainData.Legit) end
end

function cakeware:Save(newProfile)
    if not self.Loaded then return false end
    local destination = newProfile or self.Profile or "default"
    local guiData = {Categories = {}, Profile = destination, v = 1}
    local mainData = {Modules = {}, Categories = {}, Legit = {}, v = 1}
    local ok, err = pcall(collectConfig, guiData, mainData)
    if not ok then
        self:CreateNotification("cakeware", "could not save your config: " .. tostring(err), 10, "alert")
        return false, err
    end
    local guiOK, guiErr = writeJSON(guiFile(), guiData)
    local mainOK, mainErr = writeJSON(profileFile(destination), mainData)
    if not guiOK or not mainOK then
        self:CreateNotification("cakeware", "could not save your config: " .. tostring(guiErr or mainErr), 10, "alert")
        return false, guiErr or mainErr
    end
    self.SaveFailed = nil
    return true
end

local function loadNamed(container, data)
    if not container or type(data) ~= "table" then return end
    local ok, err = pcall(loadContainer, container, data)
    if not ok then warn("[cakeware] could not load " .. tostring(container.Name) .. ": " .. tostring(err)) end
end

local function applyLoadedState(previous)
    local function apply(container, desired)
        if not container then return end
        local wasEnabled = previous[container] == true
        if desired or wasEnabled then
            container._initialized = nil
            setContainerEnabled(container, desired == true, true)
        else
            container.Enabled = false
            container.Value = false
            if container.Children then container.Children.Visible = false end
            if container.Object and container.Type == "Overlay" then container.Object.Visible = false end
        end
    end
    for name, module in pairs(cakeware.Modules) do apply(module, module.Enabled == true) end
    for name, module in pairs(cakeware.Legit.Modules) do apply(module, module.Enabled == true) end
    for name, overlay in pairs(cakeware.Overlays.Options) do apply(overlay, overlay.Enabled == true) end
end

function cakeware:Load(skipGui, profile)
    loadGeneration += 1
    local generation = loadGeneration
    canSave = true
    self.Loaded = false
    loadingProfile = true
    activatingProfile = false

    local guiData = readJSON(guiFile()) or {Categories = {}}
    guiData.Categories = type(guiData.Categories) == "table" and guiData.Categories or {}
    local selectedProfile = profile or guiData.Profile or self.Profile or "default"
    self.Profile = selectedProfile
    local mainData = readJSON(profileFile(selectedProfile)) or {Modules = {}, Categories = {}, Legit = {}}
    mainData.Modules = type(mainData.Modules) == "table" and mainData.Modules or {}
    mainData.Categories = type(mainData.Categories) == "table" and mainData.Categories or {}
    mainData.Legit = type(mainData.Legit) == "table" and mainData.Legit or {}

    local previous = setmetatable({}, {__mode = "k"})
    for _, module in pairs(self.Modules) do previous[module] = module.Enabled == true end
    for _, module in pairs(self.Legit.Modules) do previous[module] = module.Enabled == true end
    for _, overlay in pairs(self.Overlays.Options) do previous[overlay] = overlay.Enabled == true end

    if not skipGui then
        for name, data in pairs(guiData.Categories) do
            if name ~= "Assistant" then loadNamed(self.Categories[name], data) end
        end
    end
    for name, data in pairs(mainData.Categories) do loadNamed(self.Categories[name], data) end
    for name, data in pairs(mainData.Modules) do
        local module = self.Modules[name]
        if module then loadNamed(module, data) else canSave = false end
    end
    for name, data in pairs(mainData.Legit) do
        local module = self.Legit.Modules[name]
        if module then loadNamed(module, data) else canSave = false end
    end

    loadingProfile = false
    activatingProfile = true
    applyLoadedState(previous)
    activatingProfile = false
    loadCalled = true
    self.Loaded = canSave and deferredLoads == 0

    -- Assistant and other staged windows are mounted only after all game
    -- registrations have finished.  Restore its saved state after mounting.
    mountWindows()
    local assistant = self.Categories.Assistant
    local assistantData = guiData.Categories.Assistant
    if assistant and assistantData and rawget(assistant, "Load") then
        if type(assistantData.Assistant) == "table" then assistantData = assistantData.Assistant end
        local ok, err = pcall(assistant.Load, assistant, assistantData)
        if not ok then warn("[cakeware] could not load assistant: " .. tostring(err)) end
    end

    if generation == loadGeneration then
        if refreshGUIScale then refreshGUIScale() end
        refreshProfiles()
        if guiBuilt then
            renderNavigation()
            renderCategory()
        end
    end
    return self.Loaded
end

function cakeware:SortCategories(immediate)
    if guiBuilt then renderNavigation() end
end

function cakeware:LoadOptions(owner, data) return loadOptions(owner, data) end

function cakeware:SaveOptions(owner) return saveOptions(owner) end

function cakeware:UpdateGUI(hue, sat, value, default)
    if type(hue) == "number" then cakeware.GUIColor.Hue = hue end
    if type(sat) == "number" then cakeware.GUIColor.Sat = sat end
    if type(value) == "number" then cakeware.GUIColor.Value = value end
    if guiBuilt then refreshComponentUI(cakeware.GUIColor) end
end

function cakeware:Color(hue)
    hue = tonumber(hue) or 0.92
    local sat = 0.74 + 0.26 * math.min(hue / 0.045, 1)
    if hue > 0.577 then sat = 1 - 0.48 * math.min((hue - 0.577) / 0.088, 1) end
    if hue > 0.674 then sat = 0.52 + 0.48 * math.min((hue - 0.674) / 0.149, 1) end
    if hue > 0.869 then sat = 0.26 + 0.74 * math.min((hue - 0.869) / 0.131, 1) end
    return hue, math.clamp(sat, 0, 1), 1
end

function cakeware:TextColor(hue, sat, value)
    if value >= 0.7 and (sat < 0.6 or (hue > 0.04 and hue < 0.56)) then return Color3.fromRGB(25, 25, 30) end
    return Color3.fromRGB(255, 255, 255)
end

function cakeware:UpdateCakewareButton() end
function cakeware:BlurCheck() end
function cakeware:UpdateTextGUI(...) end

function cakeware:ExportConfig()
    local guiData = {Categories = {}, Profile = self.Profile, v = 1}
    local mainData = {Modules = {}, Categories = {}, Legit = {}, v = 1}
    local ok, err = pcall(collectConfig, guiData, mainData)
    if not ok then return nil, err end
    return HttpService:JSONEncode({v = 1, Place = self.Place, Profile = self.Profile, Main = mainData, GUI = guiData})
end

function cakeware:ImportConfig(text)
    local ok, blob = pcall(HttpService.JSONDecode, HttpService, tostring(text or ""))
    if not ok or type(blob) ~= "table" or type(blob.Main) ~= "table" then return false, "that is not a cakeware config" end
    for name, data in pairs(blob.Main.Modules or {}) do loadNamed(self.Modules[name], data) end
    for name, data in pairs(blob.Main.Legit or {}) do loadNamed(self.Legit.Modules[name], data) end
    for name, data in pairs(blob.Main.Categories or {}) do loadNamed(self.Categories[name], data) end
    queueSave()
    return true, self.Profile
end

function cakeware:Uninject()
    self:Save()
    for _, module in pairs(self.Modules) do if module.Enabled then pcall(module.Toggle, module, false, true) end end
    for _, module in pairs(self.Legit.Modules) do if module.Enabled then pcall(module.Toggle, module, false, true) end end
    for _, item in ipairs(globalCleanups) do cleanItem(item) end
    globalCleanups = {}
    if gui then pcall(gui.Destroy, gui) end
    shared.cakeware = nil
    shared.cakewarereload = nil
end

-- ---------------------------------------------------------------------------
-- Base categories and settings.  Game chunks expect these objects to exist
-- while they are being registered, before cakeware:Load() is called.
-- ---------------------------------------------------------------------------

local function makeSearchBar()
    local object = makeButton(clickGui, "SearchBar", "", UDim2.fromOffset(360, 38), UDim2.fromOffset(170, 58))
    local input = makeTextBox(object, "TextBox", "Search modules and settings", UDim2.fromOffset(10, 5), UDim2.new(1, -20, 1, -10))
    input.Text = ""
    local legit = makeButton(object, "Legit", "Legit", UDim2.fromOffset(58, 28), UDim2.new(1, -66, 0, 5))
    local searchBar = {
        Object = object,
        TextBox = input,
        LegitReturn = legit,
        Hidden = false,
        Style = "Floating"
    }
    function searchBar:Refresh() end
    function searchBar:ShowLegit(visible) legit.Visible = visible ~= false end
    function searchBar:SetStyle(style) self.Style = style end
    return searchBar
end

local function makeOverlayManager()
    local manager = cakeware.Overlays
    manager.Object = makeFrame(clickGui, "Overlays", UDim2.fromOffset(680, 700), Palette.Shell, 1, 0)
    manager.Object.Visible = false
    manager.Button = newComponent(manager, "Toggle", {Name = "Overlays", Default = false, NoBind = true})
    manager.Button.Owner = manager
    function manager:Open()
        setGuiVisible(true)
        self.Object.Visible = true
        clickGui.Visible = false
        self.Button.Enabled = true
        self.Button.Value = true
    end
    function manager:Close()
        self.Object.Visible = false
        self.Button.Enabled = false
        self.Button.Value = false
        clickGui.Visible = true
    end
    function manager:CreateImageToggle(properties) return registerOption(self, "Toggle", properties) end
    return manager
end

refreshGUIScale = function(auto)
    if not cakeware.guiscale then return end
    if auto == nil then auto = cakeware.Scale and cakeware.Scale.Enabled end
    local value
    if auto then
        local size = gui.AbsoluteSize
        local width = type(size) == "table" and size.X or 1920
        value = math.max((tonumber(width) or 1920) / 1920, 0.4)
    else
        value = cakeware.ScaleSlider and cakeware.ScaleSlider.Value or 1
    end
    local maximum = cakeware.MaxSize and tonumber(cakeware.MaxSize.Value) or 2
    cakeware.guiscale.Scale = math.clamp(tonumber(value) or 1, 0.1, maximum or 2)
end

local function bootstrap()
    local main = cakeware:CreateCategory({Name = "Main"})
    main.Type = "Main"
    main.Settings = main:CreateSettingsPane({Name = "Settings", Main = true})

    for _, name in ipairs({"Combat", "Blatant", "Render", "Utility", "World", "Inventory", "Kits", "Favorites"}) do
        cakeware:CreateCategory({Name = name})
    end

    local friends = cakeware:CreateCategoryList({
        Name = "Friends", Placeholder = "Roblox username", Color = Color3.fromRGB(5, 134, 105)
    })
    friends:CreateToggle({Name = "Recolor visuals", Default = true})
    friends:CreateColorSlider({Name = "Friends color", DefaultHue = 0.44, DefaultSat = 1, DefaultValue = 1})
    friends:CreateToggle({Name = "Use friends", Default = true})

    local targets = cakeware:CreateCategoryList({Name = "Targets", Placeholder = "Roblox username"})
    targets.Update = {Event = makeSignal()}

    local profiles = cakeware:CreateCategoryList({Name = "Profiles", Profiles = true, Placeholder = "Type name"})
    profiles:CreateProfile("default")
    profiles:CreateProfile("legit")
    profiles:CreateProfile("silent")
    profiles:CreateButton({Name = "Sync to current profile", Function = function() cakeware:Save() end})
    profiles:CreateButton({Name = "Reset current profile", Function = function()
        if delfile then pcall(delfile, profileFile(cakeware.Profile)) end
        cakeware:Load(true, "default")
    end})
    profiles:CreateButton({Name = "Export config", Function = function()
        local text, err = cakeware:ExportConfig()
        if text and writefile then pcall(writefile, cakeware.Directory .. "/profiles/export.txt", text) end
        if setclipboard and text then pcall(setclipboard, text) end
        if not text then cakeware:CreateNotification("cakeware", tostring(err), 10, "alert") end
    end})
    local importConfig = profiles:CreateTextBox({Name = "Import config", Placeholder = "Paste config here"})
    importConfig.Settings.Function = function(enter)
        if not enter or importConfig.Value == "" then return end
        local text = importConfig.Value
        importConfig:SetValue("")
        local ok, result = cakeware:ImportConfig(text)
        cakeware:CreateNotification("Config " .. (ok and "imported" or "failed"), tostring(result), 5, ok and "info" or "alert")
    end

    local general = main.Settings:CreateSettingsPane({Name = "General"})
    general:CreateToggle({Name = "Enable Multi-Keybinding"})
    general:CreateToggle({Name = "Allow setting keybinds"})
    general:CreateButton({Name = "Self destruct", Function = function() cakeware:Uninject() end})
    general:CreateButton({Name = "Reinject", Function = function()
        shared.cakewarereload = true
        if isfile and readfile and loadstring then
            local source = isfile(cakeware.Directory .. "/init.lua") and readfile(cakeware.Directory .. "/init.lua") or nil
            if source then pcall(loadstring(source, "init"), License) end
        end
    end})

    local modules = main.Settings:CreateSettingsPane({Name = "Modules"})
    modules:CreateToggle({Name = "Teams by server", Default = true})
    modules:CreateToggle({Name = "Use team color", Default = true})

    local guiPane = main.Settings:CreateSettingsPane({Name = "GUI"})
    cakeware.Blur = guiPane:CreateToggle({Name = "Blur background", Default = true})
    cakeware.BlurIntensity = guiPane:CreateSlider({Name = "Blur intensity", Min = 1, Max = 56, Default = 38})
    cakeware.HUDBlur = guiPane:CreateToggle({Name = "HUD blur", Default = true})
    guiPane:CreateToggle({Name = "GUI bind indicator", Default = true})
    guiPane:CreateToggle({Name = "Show tooltips", Default = true})
    guiPane:CreateToggle({Name = "Show legit mode", Default = true})
    cakeware.Scale = guiPane:CreateToggle({Name = "Auto rescale", Default = true})
    cakeware.MaxSize = guiPane:CreateSlider({Name = "Max size", Min = 0.5, Max = 2, Decimal = 10, Default = 2, Suffix = "x"})
    cakeware.ScaleSlider = guiPane:CreateSlider({Name = "Scale", Min = 0.1, Max = 2, Decimal = 10, Default = 1, Visible = false})
    cakeware.RainbowSpeed = guiPane:CreateSlider({Name = "Rainbow speed", Min = 0.1, Max = 10, Decimal = 10, Default = 1})
    cakeware.RainbowUpdateSpeed = guiPane:CreateSlider({Name = "Rainbow update rate", Min = 1, Max = 144, Default = 60, Suffix = "hz"})
    guiPane:CreateToggle({Name = "hide cakeware button"})
    guiPane:CreateDropdown({Name = "Search bar style", List = {"Floating", "None"}, Default = "Floating"})
    cakeware.RainbowMode = guiPane:CreateDropdown({Name = "Rainbow Mode", List = {"Normal", "Gradient", "Retro"}, Default = "Normal"})
    guiPane:CreateButton({Name = "Reset GUI positions", Function = function() end})
    guiPane:CreateButton({Name = "Sort GUI", Function = function() cakeware:SortCategories(true) end})
    guiPane:CreateToggle({Name = "Assistant chat", Default = true})
    guiPane:CreateButton({Name = "Forget assistant choices", Function = function()
        local assistant = cakeware.Categories.Assistant
        if assistant and assistant.Forget then pcall(assistant.Forget, assistant) end
    end})

    local notificationPane = main.Settings:CreateSettingsPane({Name = "Notifications"})
    cakeware.Notifications = notificationPane:CreateToggle({Name = "Notifications", Default = true})
    cakeware.ToggleNotifications = notificationPane:CreateToggle({Name = "Toggle alert", Default = true})
    cakeware.SettingToggleNotifications = notificationPane:CreateToggle({Name = "Setting toggle alert", Default = true})
    cakeware.Notifications.Object = notificationRoot

    cakeware.GUIColor = main.Settings:CreateColorSlider({
        Name = "GUI Theme", DefaultHue = 0.92, DefaultSat = 0.72, DefaultValue = 1, Rainbow = true
    })
    cakeware.GUIBind = main.Settings:CreateBind({Name = "Rebind GUI", Default = {"RightShift"}, NoRemove = true})

    cakeware.Scale.Settings.Function = function(enabled)
        if cakeware.ScaleSlider and cakeware.ScaleSlider.Object then
            cakeware.ScaleSlider.Object.Visible = not enabled
        end
        refreshGUIScale(enabled)
    end
    cakeware.ScaleSlider.Settings.Function = function(_, final)
        if final and cakeware.Scale and not cakeware.Scale.Enabled then refreshGUIScale(false) end
    end
    cakeware.MaxSize.Settings.Function = function() refreshGUIScale() end
    refreshGUIScale(true)

    cakeware.SearchBar = makeSearchBar()
    makeOverlayManager()

    local textGUI = cakeware:CreateOverlay({Name = "Text GUI", Position = UDim2.fromOffset(12, 14)})
    textGUI:CreateDropdown({Name = "Sort", List = {"Alphabetical", "Length"}, Default = "Alphabetical"})
    textGUI:CreateFont({Name = "Font", Default = "Inter"})
    textGUI:CreateDropdown({Name = "Color Mode", List = {"Match GUI color", "Custom color"}, Default = "Match GUI color"})
    textGUI:CreateColorSlider({Name = "Text GUI color"})
    textGUI:CreateSlider({Name = "Scale", Min = 0, Max = 2, Decimal = 10, Default = 1})
    textGUI:CreateToggle({Name = "Shadow", Default = true})

    local targetOverlay = cakeware:CreateOverlay({Name = "Target Info", CategorySize = 240, Position = UDim2.fromOffset(12, 14)})
    targetOverlay.Function = function(enabled)
        if enabled and RunService and RunService.RenderStepped then
            targetOverlay:Clean(RunService.RenderStepped:Connect(function() TargetInfo:Update() end))
        end
    end
    TargetInfo.Object = targetOverlay.Object
    TargetInfo.Children = targetOverlay.Children

    local placeholder = {
        Name = "Assistant", Type = "Assistant", Collapsed = false,
        Object = makeFrame(clickGui, "AssistantPlaceholder", UDim2.fromOffset(1, 1), Palette.Shell, 1, 0),
        Position = UDim2.fromOffset(12, 12)
    }
    placeholder.Object.Visible = false
    function placeholder:Load(data)
        if type(data) == "table" and type(data.Assistant) == "table" then data = data.Assistant end
        self._saved = data
        if type(data) == "table" then
            self.Collapsed = data.Collapsed == true
            if data.Position then self.Position = positionFromData(data.Position, self.Position) end
        end
    end
    function placeholder:Save(data) data.Assistant = self._saved or {Collapsed = self.Collapsed} end
    cakeware.Categories.Assistant = placeholder

    stageBuild(function()
        if type(loadstring) ~= "function" then return end
        local path = cakeware.Directory .. "/libraries/assistant.lua"
        local source
        if isfile and isfile(path) and readfile then source = readfile(path)
        elseif isfile and isfile("src/libraries/assistant.lua") and readfile then source = readfile("src/libraries/assistant.lua") end
        if type(source) ~= "string" or source == "" then return end
        local chunk, err = loadstring(source, "assistant")
        if not chunk then warn("[cakeware] assistant failed to compile: " .. tostring(err)) return end
        local scale = cakeware.guiscale
        local scaleOK, isScale = pcall(function()
            return scale and scale.IsA and scale:IsA("UIScale")
        end)
        if not scaleOK or not isScale then
            local object = scale and scale.Object or nil
            if not object then
                object = Instance.new("UIScale")
                object.Scale = scale and scale.Scale or 1
                object.Parent = scaledGui
            end
            cakeware.guiscale = object
            scale = object
        end
        local ok, result = pcall(chunk, {
            cakeware = cakeware,
            AddBlur = function(parent) return makeFrame(parent, "Blur", UDim2.fromScale(1, 1), Palette.Panel, 1, 0) end,
            AddCorner = addCorner,
            AddDragHandler = function() end,
            AddTooltip = function() end,
            ClickGUI = clickGui,
            Color = ColorLibrary,
            GetFeatureTag = function() return nil end,
            GetFontBounds = getTextBounds,
            GetTableSize = getTableSize,
            GetCakewareAsset = getAsset,
            GUI = gui,
            IsRendered = isRendered,
            LoadJSON = readJSON,
            RemoveTags = removeTags,
            Scale = scale,
            StageWindow = function(object, parent) if object then object.Parent = parent or clickGui end end,
            Tween = TweenLibrary,
            UIPallet = UIPallet,
            WriteJSON = writeJSON
        })
        if not ok then warn("[cakeware] assistant failed to start: " .. tostring(result)) end
    end)
end

-- ---------------------------------------------------------------------------
-- Deferred premium registration.  A premium chunk can ask for a deferred
-- callback through the second value returned by RunPremium.  Existing
-- components keep their current state; only newly registered containers are
-- hydrated from the active profile after the callback finishes.
-- ---------------------------------------------------------------------------

local function snapshotContainers()
    local existing = {}
    for _, container in pairs(cakeware.Modules) do existing[container] = true end
    for _, container in pairs(cakeware.Legit.Modules) do existing[container] = true end
    for _, container in pairs(cakeware.Categories) do existing[container] = true end
    return existing
end

local function loadDeferredContainers(existing)
    -- If the initial Load has not run yet, its normal profile pass will see
    -- these registrations.  Do not apply the profile twice in that case.
    if not loadCalled then return end
    local data = readJSON(profileFile(cakeware.Profile))
    if type(data) ~= "table" then return end

    local function loadNew(container, saved)
        if type(container) ~= "table" or type(saved) ~= "table" then return end
        for name, component in pairs(container) do
            if component and not existing[component] then
                local entry = saved[name] or saved[component.ConfigName]
                if type(entry) == "table" then
                    local ok, err = pcall(function()
                        loadContainer(component, entry)
                        if component.Type == "Module" or component.Type == "Overlay" then
                            setContainerEnabled(component, component.Enabled == true, true)
                        end
                    end)
                    if not ok then warn("[cakeware] could not load deferred settings: " .. tostring(err)) end
                end
            end
        end
    end

    loadNew(cakeware.Modules, data.Modules)
    loadNew(cakeware.Legit.Modules, data.Legit)
    loadNew(cakeware.Categories, data.Categories)
end

local function deferLoad(callback)
    if type(callback) ~= "function" then return end
    deferredLoads += 1
    if loadCalled then cakeware.Loaded = false end

    local function run()
        local existing = snapshotContainers()
        local ok, err = pcall(callback)
        if not ok then warn("[cakeware] failed to run deferred load: " .. tostring(err)) end
        local loadOK, loadErr = pcall(loadDeferredContainers, existing)
        if not loadOK then warn("[cakeware] failed to load deferred settings: " .. tostring(loadErr)) end
        deferredLoads -= 1
        if deferredLoads == 0 and loadCalled then
            cakeware.Loaded = canSave
            if refreshGUIScale then refreshGUIScale() end
            if guiBuilt then
                renderNavigation()
                renderCategory()
            end
        end
    end

    if task and task.spawn then task.spawn(run) else run() end
end

-- ---------------------------------------------------------------------------
-- Input, menu visibility, and the public chunk return value.
-- ---------------------------------------------------------------------------

setGuiVisible = function(visible)
    visible = visible == true
    clickGui.Visible = visible
    cakeware.ClickGuiOpen = visible
    if visible then renderCategory() else if legitWindow then legitWindow.Visible = false end end
end

attachGui = function()
    local player = Players and Players.LocalPlayer
    if not player then return end
    local playerGui = player:FindFirstChild("PlayerGui") or player.PlayerGui
    if playerGui and gui.Parent ~= playerGui then gui.Parent = playerGui end
end
attachGui()

local function inputKey(input)
    if not input then return "" end
    local code = input.KeyCode or input.Key or input
    if type(code) == "string" then return code end
    if code and code.Name then return tostring(code.Name) end
    return keyName(code)
end

local function bindHasKey(bind, key)
    for _, expected in ipairs(bind.Keys or {}) do
        if keyName(expected) == key then return true end
    end
    return false
end

if UserInputService and UserInputService.InputBegan then
    UserInputService.InputBegan:Connect(function(input)
        local key = inputKey(input)
        if listeningBind then
            listeningBind:SetKeys({key})
            listeningBind = nil
            return
        end
        if key == "RightShift" and cakeware.GUIBind and bindHasKey(cakeware.GUIBind, key) then
            setGuiVisible(not clickGui.Visible)
        end
        for _, bind in ipairs(allBinds) do
            if bind and bind.Keys and bindHasKey(bind, key) then
                bind.Enabled = true
                bind.Triggered:Fire(true)
                cakeware.HeldKeybinds[bind] = true
            end
        end
    end)
end
if UserInputService and UserInputService.InputChanged then
    UserInputService.InputChanged:Connect(function(input)
        local key = inputKey(input)
        local state = input.UserInputState
        local ended = (type(state) == "table" and state.Name == "End") or state == Enum.UserInputState.End
        if ended then
            for _, bind in ipairs(allBinds) do
                if bind and bind.Keys and bindHasKey(bind, key) and cakeware.HeldKeybinds[bind] then
                    cakeware.HeldKeybinds[bind] = nil
                    bind.Enabled = false
                    bind.Triggered:Fire(false)
                end
            end
        end
    end)
end

-- Build the static shell without opening it.  Category buttons and module
-- cards are claimed from the component store as the user navigates.
renderShell = function()
    if guiBuilt then return end
    shell = makeFrame(clickGui, "Shell", UDim2.fromScale(1, 1), Palette.Shell, 1, 0)
    navRoot = makeFrame(clickGui, "Navigation", UDim2.fromOffset(76, 700), Palette.Panel, 0.04, 0)
    navRoot.Position = UDim2.fromOffset(0, 110)
    bodyRoot = makeFrame(clickGui, "Body", UDim2.fromOffset(680, 700), Palette.Shell, 1, 0)
    bodyRoot.Position = UDim2.fromOffset(76, 110)
    guiBuilt = true
    renderNavigation()
    currentCategory = cakeware.Categories.Main
    currentPage = "Main"
    renderCategory()
    clickGui.Visible = false
    cakeware.ClickGuiOpen = false
end

function cakeware:Open()
    setGuiVisible(true)
end
function cakeware:Close()
    setGuiVisible(false)
end

bootstrap()
renderShell()

local deferHandout = deferLoad
local function runPremium(source, license)
    if type(loadstring) ~= "function" then error("loadstring is unavailable") end
    local chunk, err = loadstring(source, "premium")
    if not chunk then error(err or "unknown premium chunk error") end
    local claim = deferHandout
    deferHandout = nil
    return chunk(license, claim)
end

return cakeware, runPremium
