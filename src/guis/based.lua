--!nocheck
-- cakeware, drawn by the BasedHub shell.
--
-- src/based/hub.lua carries their UI core (kernel, motion, theme, assets, the instance
-- factory, config, controls, window). this file is the adapter: it keeps the cakeware
-- module API exactly as src/games/*.lua calls it and turns it into pages, sections and
-- control rows.
--
--   cakeware:CreateCategory{Name = "Combat"}          -> Window.page
--   Category:CreateModule{Name = "AimAssist"}         -> a card + its "enabled" row
--   Module:CreateToggle/Slider/Dropdown/...           -> the matching control row
--   cakeware:CreateNotification(title, text)          -> Window.toast
--   cakeware:Save() / :Load()                         -> B.Config
local License = ... or {}

local Run = function(Callback: () -> ())
    local Success, Error = pcall(Callback)
    if not Error then
        return
    end
    warn(`[cakeware] {Error}`)
end

local Directory = shared.CakewareDeveloper and "cakeware_dev" or "cakeware"
local isfile = isfile or function(Path: string): boolean
    local Success, Data = pcall(readfile, Path)
    return Success and Data ~= nil and Data ~= ""
end

local cakeware = {
    ActiveBinds = {},
    Categories = {},
    Directory = Directory,
    DiscordInvite = "https://discord.gg/Je32QwEd8j",
    FavoriteCount = 0,
    GUIColor = { Hue = 0.5, Sat = 0.28, Value = 0.87, Theme = "Based", Rainbow = false },
    HeldKeybinds = {},
    Libraries = {},
    Loaded = false,
    Modules = {},
    Place = game.PlaceId,
    Profile = "default",
    Settings = {},
    ThreadFix = setthreadidentity ~= nil,
    Version = "4.22",
    Windows = {},
    Overlays = {},
}
getgenv().cakeware = cakeware
pcall(function()
    shared.cakeware = cakeware
end)

-- ---------------------------------------------------------------------------
-- their core
-- ---------------------------------------------------------------------------
local B
do
    local core = `{Directory}/based/hub.lua`
    if not isfile(core) then
        error("[cakeware] based/hub.lua is missing, re-run the loader", 0)
    end

    local Chunk, CompileError = loadstring(readfile(core), "based")
    if not Chunk then
        error(`[cakeware] based/hub.lua did not compile: {CompileError}`, 0)
    end

    Chunk()
    B = getgenv().BASED
    if type(B) ~= "table" or not B.Window then
        error("[cakeware] based/hub.lua did not return a hub", 0)
    end
end

local Window, Config, UI, Motion = B.Window, B.Config, B.UI, B.Motion
local PAGE_ICON = {
    Combat = "swords",
    Blatant = "zap",
    Render = "eye",
    Inventory = "box",
    Character = "user",
    Movement = "wind",
    Configs = "sliders",
    Teams = "users",
    Legit = "shield",
    Settings = "settings",
}

-- ---------------------------------------------------------------------------
-- helpers the module API leans on
-- ---------------------------------------------------------------------------
local UniqueId = 0
local function NextId(Prefix: string): string
    UniqueId += 1
    local Clean = (Prefix or "flag"):gsub("[^%w_]", ""):lower()
    return `{Clean}_{UniqueId}`
end

local function SerializeColor(Color: Color3): { number }
    local Hue, Sat, Value = Color:ToHSV()
    return { Hue, Sat, Value }
end

local function Clean(Connection: any)
    if type(Connection) == "table" and Connection.Disconnect then
        pcall(function()
            Connection:Disconnect()
        end)
    elseif type(Connection) == "function" then
        pcall(Connection)
    elseif typeof and typeof(Connection) == "Instance" then
        pcall(function()
            Connection:Destroy()
        end)
    end
    return Connection
end
cakeware.Clean = Clean
function cakeware:Clean(Connection: any)
    return Clean(Connection)
end

-- ---------------------------------------------------------------------------
-- notifications
-- ---------------------------------------------------------------------------
local ToneOf = { info = "accent", success = "ok", alert = "warn", error = "bad" }
function cakeware:CreateNotification(Title: string?, Text: string?, Duration: number?, Kind: string?)
    local title = Title or "cakeware"
    local text = Text or ""
    if title == "cakeware" and text ~= "" then
        title, text = "cakeware", text
    end
    pcall(function()
        Window.toast({
            title = title,
            text = text,
            tone = ToneOf[(Kind or "info"):lower()] or "accent",
            time = Duration or 4,
        })
    end)
end

-- ---------------------------------------------------------------------------
-- pages and modules
--
-- nothing touches the window until its page is opened: every module and every
-- option queues a builder, and the page drains the queue the first time it is shown
-- ---------------------------------------------------------------------------
local Queued = {}           -- page id -> { sections = { { title, desc, builders = {} } } }

local function EnsurePage(Name: string)
    local Page = Window.pages[Name]
    if Page then
        return Page
    end

    Page = Window.page({ id = Name, title = Name, icon = PAGE_ICON[Name] or "circle" })
    Queued[Name] = { sections = {} }
    Page.build = function(self)
        local Queue = Queued[Name]
        Queued[Name] = nil
        if not Queue then
            return
        end

        for _, Spec in Queue.sections do
            local Section
            local Ok = pcall(function()
                Section = self:section({ title = Spec.title, desc = Spec.desc })
            end)
            if Ok and Section then
                for _, Builder in Spec.builders do
                    local Built, Error = pcall(Builder, Section)
                    if not Built then
                        warn(`[cakeware] {Spec.title} row failed: {Error}`)
                    end
                end
            else
                warn(`[cakeware] card {Spec.title} could not be made`)
            end
        end
    end
    return Page
end

local function SectionFor(PageName: string, Title: string, Desc: string?): any
    EnsurePage(PageName)
    local Queue = Queued[PageName]
    if not Queue then
        -- page already built: append a card now
        local Page = Window.pages[PageName]
        local Section
        pcall(function()
            Section = Page:section({ title = Title, desc = Desc })
        end)
        return Section, nil
    end

    for _, Spec in Queue.sections do
        if Spec.title == Title then
            return nil, Spec
        end
    end

    local Spec = { title = Title, desc = Desc, builders = {} }
    table.insert(Queue.sections, Spec)
    return nil, Spec
end

local function OnRow(PageName: string, Title: string, Desc: string?, Builder: (any) -> ())
    local _, Spec = SectionFor(PageName, Title, Desc)
    if Spec then
        table.insert(Spec.builders, Builder)
        return
    end
    Run(function()
        Builder(SectionFor(PageName, Title, Desc))
    end)
end

local CategoryMethods = {}
CategoryMethods.__index = CategoryMethods

function CategoryMethods:CreateModule(Properties: any)
    local Module = {
        Category = self,
        Children = {},
        Enabled = false,
        Index = #self.Modules + 1,
        Name = Properties.Name or "Module",
        Options = {},
        Properties = Properties,
    }

    local EnabledId = NextId(Module.Name .. "_enabled")

    -- the enabled row is the card's first row, options land under it
    OnRow(self.Name, Module.Name, Properties.Tooltip, function(Section)
        Section:toggle({
            id = EnabledId,
            label = Module.Name,
            note = Properties.Tooltip,
            default = Properties.Default == true,
        })
    end)

    Config.on(EnabledId, function(Value: any)
        local On = Value == true
        if Module.Enabled == On then
            return
        end
        Module.Enabled = On
        if Properties.Function then
            Run(function()
                Properties.Function(On)
            end)
        end
    end, true)

    function Module:Toggle()
        Config.set(EnabledId, not self.Enabled)
    end
    function Module:SetEnabled(Value: boolean)
        Config.set(EnabledId, Value == true)
    end
    function Module:Clean(Connection: any)
        return Clean(Connection)
    end
    function Module:Color() end
    function Module:Select() end
    function Module:SetVisible(Value: boolean)
        if self.Object then
            self.Object.Visible = Value
        end
    end
    function Module:AddOption(Control: any)
        table.insert(self.Options, Control)
        self.Options[Control.Name] = Control
        return Control
    end

    -- a row inside the module's card: queue the control, wire its flag
    local function Row(Kind: string, Properties2: any, Translate: ((any) -> any)?)
        local id = NextId(Module.Name .. "_" .. (Properties2.Name or Kind))
        local Control = {
            Enabled = false,
            Hue = 0.5,
            ListEnabled = Properties2.Default or {},
            Name = Properties2.Name or Kind,
            Object = nil,
            Properties = Properties2,
            Sat = 0.3,
            Value = Properties2.Default,
        }

        local Function2 = Properties2.Function
        Config.on(id, function(Value: any)
            if Translate then
                Value = Translate(Value)
            end
            Control.Value = Value
            if Value == true then
                Control.Enabled = true
            elseif Value == false then
                Control.Enabled = false
            end
            if type(Value) == "table" then
                Control.ListEnabled = Value
            end
            if Function2 then
                Run(function()
                    Function2(Value, Control)
                end)
            end
        end)

        function Control:SetValue(Value: any)
            Config.set(id, Value)
        end
        function Control:Toggle()
            Config.set(id, not self.Enabled)
        end
        function Control:Clean(Connection: any)
            return Clean(Connection)
        end

        OnRow(self.Name, Module.Name, nil, function(Section)
            local Spec = {
                id = id,
                label = Properties2.Name,
                note = Properties2.Tooltip,
                default = Properties2.Default,
                min = Properties2.Min,
                max = Properties2.Max,
                step = Properties2.Decimal or 1,
                options = Properties2.List,
                placeholder = Properties2.Placeholder,
                run = function(Value: any)
                    Config.set(id, Value)
                end,
            }
            local Method = Section[Kind]
            if Method then
                Control.Object = Method(Section, Spec)
            end
        end)

        return Module:AddOption(Control)
    end

    function Module:CreateToggle(Properties2: any) return Row("toggle", Properties2) end
    function Module:CreateSlider(Properties2: any) return Row("slider", Properties2) end
    function Module:CreateDropdown(Properties2: any) return Row("dropdown", Properties2) end
    function Module:CreateTextBox(Properties2: any) return Row("input", Properties2) end
    function Module:CreateTextList(Properties2: any) return Row("multi", Properties2) end
    function Module:CreateColorSlider(Properties2: any)
        -- hex in, HSV out: games read .Hue/.Sat/.Value and call Function(H, S, V)
        local Control = Row("input", {
            Name = Properties2.Name,
            Tooltip = Properties2.Tooltip or "hex colour, e.g. 9ad5de",
            Default = Properties2.DefaultHex or "9ad5de",
            Placeholder = "hex colour",
            Function = function(Value: any, Self: any)
                if type(Value) ~= "string" then
                    return
                end
                local Ok, Parsed = pcall(function()
                    return Color3.fromHex(Value:gsub("#", ""))
                end)
                if Ok and Parsed then
                    local Hue, Sat, Val = Parsed:ToHSV()
                    Self.Hue, Self.Sat, Self.Value = Hue, Sat, Val
                    if Properties2.Function then
                        Run(function()
                            Properties2.Function(Hue, Sat, Val, 1)
                        end)
                    end
                end
            end,
        })
        return Control
    end
    function Module:CreateButton(Properties2: any)
        local Control = { Name = Properties2.Name or "button", Object = nil, Properties = Properties2 }
        OnRow(self.Name, Module.Name, nil, function(Section)
            Control.Object = Section:button({
                label = Properties2.Name,
                note = Properties2.Tooltip,
                run = function()
                    if Properties2.Function then
                        Run(function()
                            Properties2.Function()
                        end)
                    end
                end,
            })
        end)
        return Module:AddOption(Control)
    end
    function Module:CreateDivider(Properties2: any)
        local Control = { Name = Properties2.Text or "divider", Properties = Properties2 }
        OnRow(self.Name, Module.Name, nil, function(Section)
            Section:note({ label = Properties2.Text or Properties2.Name or "", tone = "sub" })
        end)
        return Control
    end
    function Module:CreateTargets(Properties2: any)
        -- v1: the players in the server as one multi row, refreshed on every open
        local Control = { ListEnabled = {}, Name = Properties2.Name or "Targets", Players = {}, NPCs = {}, Walls = false, Priority = "FOV" }
        function Control:SetValue() end
        function Control:Update() end
        return Module:AddOption(Control)
    end

    table.insert(self.Modules, Module)
    cakeware.Modules[Module.Name] = Module
    return Module
end

local function NewCategory(Name: string, Properties: any)
    local Category = setmetatable({ Buttons = {}, Modules = {}, Name = Name, Properties = Properties or {} }, CategoryMethods)
    cakeware.Categories[Name] = Category
    EnsurePage(Name)
    return Category
end

function cakeware:CreateCategory(Properties: any)
    local Name = Properties.Name or "Category"
    return cakeware.Categories[Name] or NewCategory(Name, Properties)
end

for _, Name in { "Combat", "Blatant", "Render", "Inventory", "Character", "Movement", "Configs", "Teams", "Settings" } do
    NewCategory(Name, { Name = Name })
end
cakeware.Legit = NewCategory("Legit", { Name = "Legit" })

-- ---------------------------------------------------------------------------
-- shell, open key, save/load
-- ---------------------------------------------------------------------------
cakeware.GUIBind = { Keys = { "RightShift" } }
cakeware.ClickGuiOpen = false
cakeware.GUIColor = cakeware.GUIColor

function cakeware:QueueSave()
    Config.touch("app.dirty")
    cakeware.NeedsSave = true
end

function cakeware:Save()
    pcall(Config.save)
    cakeware.NeedsSave = false
end

function cakeware:Load()
    pcall(function()
        Config.load(cakeware.Profile)
    end)
    cakeware.Loaded = true
end

function cakeware:Uninject()
    pcall(function()
        Window.show(false)
    end)
    pcall(function()
        if B.unload then
            B.unload(true)
        end
    end)
    cakeware.Loaded = false
end
cakeware.Remove = cakeware.Uninject

function cakeware:LoadGUI()
    Window.build()
    Config.define("app.scale", 100)

    local UserInputService = game:GetService("UserInputService")
    UserInputService.InputBegan:Connect(function(Input: InputObject, Processed: boolean)
        if Processed then
            return
        end
        if Input.KeyCode == Enum.KeyCode.RightShift or Input.KeyCode == Enum.KeyCode.Insert then
            Window.toggle()
            cakeware.ClickGuiOpen = Window.open
        end
    end)

    Window.build()
end

function cakeware:CreateOverlay(Properties: any)
    local Overlay = { Properties = Properties, Object = nil, Enabled = false }
    function Overlay:Toggle()
        self.Enabled = not self.Enabled
    end
    function Overlay:Remove()
        cakeware.Overlays[self] = nil
    end
    cakeware.Overlays[Overlay] = true
    return Overlay
end

cakeware.SearchBar = { Query = "", Visible = { Visible = false } }
cakeware.Notifications = {}
cakeware.Connections = {}
cakeware.BlurEffects = { Blur = { Size = 24, Enabled = false } }
cakeware.guiscale = { Value = 1, Scale = 1 }
cakeware.MovementOwner = nil
cakeware.Libraries = cakeware.Libraries or {}
cakeware.Save = cakeware.Save
cakeware.Load = cakeware.Load
cakeware.YieldBuild = function(Callback: () -> ())
    return Callback()
end

local function RunPremium(Source: string)
    local Chunk = loadstring(Source, "premium")
    if not Chunk then
        return
    end
    return Chunk(License)
end

return cakeware, RunPremium
