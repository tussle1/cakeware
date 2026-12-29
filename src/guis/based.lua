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
local RunService = game:GetService("RunService")

local Run = function(Callback: () -> ())
    local Success, Error = pcall(Callback)
    if not Error then
        return
    end
    warn(`[cakeware] {Error}`)
end

-- if the menu cannot come up, say why in the console and on screen instead of
-- dying quietly inside the executor
local function Report(Message: string)
    local Text = `[cakeware] {Message}`
    pcall(function()
        getgenv().cakewareerror = Text
    end)
    warn(Text)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "cakeware",
            Text = Message,
            Duration = 20,
        })
    end)
    return Text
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
    Connections = {},
    RainbowSliders = {},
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
-- the runtime half of the old menu
--
-- tween, colour helpers, text measuring, the palette and asset lookup all live in
-- libraries/runtime.lua now; src/games/*.lua reads them off cakeware.Libraries
-- ---------------------------------------------------------------------------
do
    local path = `{Directory}/libraries/runtime.lua`
    if isfile(path) then
        local Chunk, CompileError = loadstring(readfile(path), "runtime")
        if Chunk then
            local Ok, Error = pcall(Chunk, cakeware)
            if not Ok then
                warn(`[cakeware] runtime.lua failed: {Error}`)
            end
        else
            warn(`[cakeware] runtime.lua did not compile: {CompileError}`)
        end
    else
        warn("[cakeware] libraries/runtime.lua is missing, re-run the loader")
    end
end

-- bits of the old menu that a few feature files still poke at
cakeware.Components = cakeware.Components or {}
-- Feature files can register a component after their modules have been created.
-- The legacy GUI installed Create<Component> on modules both at assignment time
-- and when a module was constructed. Keep standard option methods authoritative.
local function LegacyComponentMethod(Owner, Name, Callback)
    if type(Owner) ~= "table" or type(Callback) ~= "function" then
        return
    end
    local Method = `Create{Name}`
    local Tracked = Owner._legacyComponentMethods
    if rawget(Owner, Method) ~= nil and not (Tracked and Tracked[Method]) then
        return
    end
    rawset(Owner, Method, function(_, Properties)
        Properties = Properties or {}
        if not Properties.Module and Owner.OptionSpecs then
            table.insert(Owner.OptionSpecs, {Type = Name, Settings = Properties})
        end
        return Callback(Properties, Owner.Children, Owner)
    end)
    Owner._legacyComponentMethods = Owner._legacyComponentMethods or {}
    Owner._legacyComponentMethods[Method] = true
end

local function LegacyInstallComponents(Owner)
    for Name, Callback in pairs(cakeware.Components) do
        LegacyComponentMethod(Owner, Name, Callback)
    end
end

local function LegacyInstallComponentMethods(Name, Callback)
    for _, Module in pairs(cakeware.Modules or {}) do
        LegacyComponentMethod(Module, Name, Callback)
    end
    for _, Category in pairs(cakeware.Categories or {}) do
        for _, Module in pairs(Category.Modules or {}) do
            LegacyComponentMethod(Module, Name, Callback)
        end
    end
    for _, Module in pairs(cakeware.Legit and cakeware.Legit.Modules or {}) do
        LegacyComponentMethod(Module, Name, Callback)
    end
end

setmetatable(cakeware.Components, {
    __newindex = function(Components, Name, Callback)
        rawset(Components, Name, Callback)
        LegacyInstallComponentMethods(Name, Callback)
    end,
})
cakeware.PaintFavorites = cakeware.PaintFavorites or function() end
cakeware.PublicProfiles = cakeware.PublicProfiles or { Window = { Position = UDim2.new(), Visible = false } }

-- categories hand out an Update signal the feature files connect to
local function NewSignal()
    local Handlers = {}
    local Event = {}
    function Event:Connect(Callback: (...any) -> ())
        table.insert(Handlers, Callback)
        local Connection = {}
        function Connection:Disconnect()
            local At = table.find(Handlers, Callback)
            if At then
                table.remove(Handlers, At)
            end
        end
        return Connection
    end
    function Event:Once(Callback)
        local Connection
        Connection = self:Connect(function(...)
            Connection:Disconnect()
            Callback(...)
        end)
        return Connection
    end
    function Event:Fire(...)
        local Args = table.pack(...)
        for _, Callback in table.clone(Handlers) do
            Run(function()
                Callback(table.unpack(Args, 1, Args.n))
            end)
        end
    end
    return Event
end

-- the target info panel the feature files hang stats on
cakeware.Libraries = cakeware.Libraries or {}
cakeware.Libraries = cakeware.Libraries
do
    local TargetInfo = {
        LastTarget = nil,
        Object = nil,
        Stats = {},
        TargetChanged = NewSignal(),
        Targets = {},
    }

    function TargetInfo:CreateStat(Properties2: any)
        local Stat = { Enabled = Properties2.Default == true, Name = Properties2.Name, Properties2 = Properties2 }
        table.insert(self.Stats, Stat)
        self.Stats[Properties2.Name] = Stat
        return Stat
    end
    function TargetInfo:SetStat(Name: string, Value: any)
        local Stat = self.Stats[Name]
        if Stat then
            Stat.Enabled = Value
        end
    end
    function TargetInfo:Update() end
    function TargetInfo:Clear() end
    cakeware.Libraries.targetinfo = TargetInfo
end

-- ---------------------------------------------------------------------------
-- their core
-- ---------------------------------------------------------------------------
local B
do
    local core = `{Directory}/based/hub.lua`
    if not isfile(core) then
        error(Report("based/hub.lua is missing, re-run the loader"), 0)
    end

    local Chunk, CompileError = loadstring(readfile(core), "based")
    if not Chunk then
        error(Report(`the menu core did not compile: {CompileError}`), 0)
    end

    local Loaded, LoadError = pcall(Chunk)
    if not Loaded then
        error(Report(`the menu core crashed while loading: {LoadError}`), 0)
    end
    B = getgenv().BASED
    if type(B) ~= "table" or not B.Window then
        error(Report("the menu core did not hand back a window"), 0)
    end
end

-- ---------------------------------------------------------------------------
-- the overlay screengui the old menu handed out
--
-- feature files parent their own ESP frames to cakeware.gui, put windows under
-- cakeware.gui.ScaledGui and read ClickGui.Visible / AbsoluteSize to know whether
-- the menu is up, so the shape has to survive
-- ---------------------------------------------------------------------------
local GuiOk, GuiError = pcall(function()
    local gui = B.screen(9999998, "cakeware")
    cakeware.gui = gui

    local Scaled = Instance.new("Frame")
    Scaled.Name = "ScaledGui"
    Scaled.BackgroundTransparency = 1
    Scaled.Size = UDim2.fromScale(1, 1)
    Scaled.Parent = gui

    local Click = Instance.new("Frame")
    Click.Name = "ClickGui"
    Click.BackgroundTransparency = 1
    Click.BorderSizePixel = 0
    Click.Size = UDim2.fromScale(1, 1)
    Click.Visible = false
    Click.Parent = Scaled

    -- mirrors the BASED window: games read this to know whether to swallow their keys
    RunService.RenderStepped:Connect(function()
        local Open = B.Window.open == true
        if Click.Visible ~= Open then
            Click.Visible = Open
        end
    end)
end)
if not GuiOk then
    Report(`the overlay container failed: {GuiError}`)
    cakeware.gui = cakeware.gui or { AbsoluteSize = Vector2.new(1920, 1080), ScaledGui = { ClickGui = { Visible = false } } }
end

-- the core registers its fonts, icons and sounds from disk here; without this the
-- first TextLabel gets a nil FontFace and the whole window fails to build
do
    -- the core reads its letters from BasedHub/fonts on disk; we ship Inter under
    -- assets/new, so put a copy where it looks before it registers them
    local FontFiles = {
        ["fonts/Inter-Regular.ttf"] = "inter.ttf",
        ["fonts/Inter-Medium.ttf"] = "intersb.ttf",
        ["fonts/Inter-SemiBold.ttf"] = "intersb.ttf",
        ["fonts/Inter-Bold.ttf"] = "interbd.ttf",
    }
    pcall(function()
        if isfolder and makefolder and writefile and readfile then
            if not isfolder("BasedHub") then
                makefolder("BasedHub")
            end
            if not isfolder("BasedHub/fonts") then
                makefolder("BasedHub/fonts")
            end
            for Target, Source in FontFiles do
                local Path = `BasedHub/{Target}`
                if not isfile(Path) then
                    local Ok, Data = pcall(readfile, `{Directory}/assets/new/{Source}`)
                    if Ok and type(Data) == "string" and #Data > 0 then
                        pcall(writefile, Path, Data)
                    end
                end
            end
        end
    end)

    local Ready, BootError = pcall(function()
        if not B.Assets.ready then
            B.Assets.init()
        end
    end)
    if not Ready then
        Report(`the assets did not load: {BootError}`)
    end

    local Keys = {
        "text400", "text500", "text600", "text700",
        "mono400", "mono500",
        "serif", "serifItalic",
        "wideBold", "wideBlack",
        "craft", "proggy", "proggyTiny",
    }
    local Fallback = Font.fromEnum(Enum.Font.Gotham)
    for _, Key in Keys do
        if B.F[Key] == nil then
            B.F[Key] = Fallback
        end
    end
end

local Window, Config, UI, Motion = B.Window, B.Config, B.UI, B.Motion
-- Config.init loads prefs and the active profile before any feature option is
-- defined.  Without this, Config.define starts with an empty bucket and a
-- restart forgets the profile that was on disk.
pcall(Config.init)
cakeware.Profile = Config.profile or cakeware.Profile

-- ---------------------------------------------------------------------------
-- the way in and out: the cakeware logo in the corner. click toggles the menu,
-- drag it anywhere, and it remembers where you left it across sessions
-- ---------------------------------------------------------------------------
local IconOk, IconError = pcall(function()
    local Icon = Instance.new("ImageButton")
    Icon.Name = "cakewareToggle"
    Icon.Size = UDim2.fromOffset(46, 46)
    Icon.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
    Icon.BackgroundTransparency = 0.12
    Icon.BorderSizePixel = 0
    Icon.AutoButtonColor = false
    Icon.ScaleType = Enum.ScaleType.Fit
    Icon.ImageColor3 = Color3.fromRGB(245, 245, 248)
    Icon.ZIndex = 5

    local Logo
    pcall(function()
        if cakeware.Libraries and cakeware.Libraries.getcakewareasset then
            Logo = cakeware.Libraries.getcakewareasset(`{Directory}/assets/new/cakeware.png`)
        end
    end)
    Icon.Image = Logo or ""
    if Icon.Image == "" then
        -- no asset api (or no png): a letter beats an empty circle
        local Letter = Instance.new("TextLabel")
        Letter.Name = "Fallback"
        Letter.BackgroundTransparency = 1
        Letter.Size = UDim2.fromScale(1, 1)
        Letter.Font = Enum.Font.GothamBold
        Letter.Text = "c"
        Letter.TextColor3 = Color3.fromRGB(245, 245, 248)
        Letter.TextScaled = true
        Letter.Parent = Icon
    end

    local Corner = Instance.new("UICorner")
    Corner.CornerRadius = UDim.new(1, 0)
    Corner.Parent = Icon

    local Stroke = Instance.new("UIStroke")
    Stroke.Color = Color3.fromRGB(52, 52, 60)
    Stroke.Thickness = 1
    Stroke.Parent = Icon

    Icon.Parent = cakeware.gui

    -- where it was last dropped, as "x,y"
    Config.define("app.iconPos", "14,300")
    local Saved = tostring(Config.get("app.iconPos") or "14,300")
    local X, Y = Saved:match("^%s*(-?%d+)%s*,%s*(-?%d+)%s*$")
    Icon.Position = UDim2.fromOffset(tonumber(X) or 14, tonumber(Y) or 300)

    local UserInputService = game:GetService("UserInputService")
    local Dragging, DragStart, StartPosition = false, nil, nil

    Icon.InputBegan:Connect(function(Input: InputObject)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
            Dragging = true
            DragStart = Input.Position
            StartPosition = Icon.Position
        end
    end)

    UserInputService.InputChanged:Connect(function(Input: InputObject)
        if not Dragging then
            return
        end
        if Input.UserInputType == Enum.UserInputType.MouseMovement or Input.UserInputType == Enum.UserInputType.Touch then
            local Delta = Input.Position - DragStart
            Icon.Position = UDim2.fromOffset(
                StartPosition.X.Offset + Delta.X,
                StartPosition.Y.Offset + Delta.Y
            )
        end
    end)

    UserInputService.InputEnded:Connect(function(Input: InputObject)
        if not Dragging then
            return
        end
        if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
            Dragging = false
            Config.set("app.iconPos", `{math.round(Icon.Position.X.Offset)},{math.round(Icon.Position.Y.Offset)}`)
        end
    end)

    -- a click (not a drag) opens and closes the menu, like the old icon did
    Icon.Activated:Connect(function()
        if StartPosition and (Icon.Position.X.Offset - StartPosition.X.Offset) ^ 2 + (Icon.Position.Y.Offset - StartPosition.Y.Offset) ^ 2 > 36 then
            DragStart = nil
            return
        end
        Window.toggle()
        cakeware.ClickGuiOpen = Window.open == true
    end)

    -- fade back while the menu is up so it never fights the window for attention
    Window.onShow:connect(function(Open: boolean)
        Icon.BackgroundTransparency = Open and 0.62 or 0.12
        Icon.ImageTransparency = Open and 0.35 or 0
    end)

    cakeware.ToggleIcon = Icon
end)
if not IconOk then
    Report(`the cakeware icon did not come up: {IconError}`)
end

local PAGE_ICON = {
    Main = "home",
    Combat = "swords",
    Utility = "wrench",
    World = "globe",
    Kits = "package",
    Friends = "users",
    Targets = "crosshair",
    Minigames = "gamepad-2",
    Profiles = "save",
    Favorites = "star",
    Assistant = "bot",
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
-- Configuration ids must not depend on the order in which feature files happen
-- to register.  A counter appended to every id makes a profile written by one
-- injection load into a different option after the next injection.  Keep a
-- suffix only for genuine duplicate names within the same owner path.
local IdCounts = {}
local function NextId(Prefix: string): string
    -- Encode separators instead of deleting them: Category/Option and
    -- CategoryOption are different owners, and case is significant in feature
    -- names.  The result is stable regardless of unrelated registration order.
    local Base = tostring(Prefix or "flag"):gsub("([^%w_])", function(Char)
        return string.format("_%02x", string.byte(Char))
    end)
    local Count = (IdCounts[Base] or 0) + 1
    IdCounts[Base] = Count
    if Count == 1 then
        return Base
    end
    return `{Base}_{Count}`
end

local function SerializeColor(Color: Color3): { number }
    local Hue, Sat, Value = Color:ToHSV()
    return { Hue, Sat, Value }
end

-- The legacy API's Clean method *registers* cleanup; it does not run the
-- callback now.  Feature files call it while they are still being loaded, long
-- before Uninject.  Keep the low-level disconnect helper separate so module
-- owners can use the same rules for their own connection lists.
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
    elseif type(Connection) == "thread" and coroutine.status(Connection) ~= "dead" then
        pcall(task.cancel, Connection)
    end
    return Connection
end

local function TrackGlobalCleanup(Connection: any)
    if Connection == nil then
        return Connection
    end
    cakeware.Connections = cakeware.Connections or {}
    table.insert(cakeware.Connections, Connection)
    return Connection
end
cakeware.Clean = TrackGlobalCleanup
function cakeware:Clean(Connection: any)
    return TrackGlobalCleanup(Connection)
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
local BuiltSections = {}    -- page id -> module name -> the one card for that module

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

        local Built = BuiltSections[Name] or {}
        BuiltSections[Name] = Built
        for _, Spec in Queue.sections do
            local Section
            local Ok = pcall(function()
                Section = self:section({ title = Spec.title, desc = Spec.desc })
            end)
            if Ok and Section then
                Built[Spec.title] = Section
                for _, Builder in Spec.builders do
                    local OkRow, Error = pcall(Builder, Section)
                    if not OkRow then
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
        -- A built page keeps one card per module. Every option in that module must
        -- reuse it, including modules registered after the tab was opened.
        local Built = BuiltSections[PageName] or {}
        BuiltSections[PageName] = Built
        if Built[Title] then
            return Built[Title], nil
        end

        local Page = Window.pages[PageName]
        local Section
        local Ok = pcall(function()
            Section = Page:section({ title = Title, desc = Desc })
        end)
        if Ok and Section then
            Built[Title] = Section
        else
            warn(`[cakeware] card {Title} could not be made`)
        end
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
    local Section, Spec = SectionFor(PageName, Title, Desc)
    if Spec then
        table.insert(Spec.builders, Builder)
        return
    end
    if Section then
        Run(function()
            Builder(Section)
        end)
    end
end

-- a feature file is one long unprotected script: the first error in a Run(function() ... end)
-- block takes every feature after it with it, so nothing we hand back may throw
local function Safe(What: string, Fallback: any, Callback: (...any) -> any, ...: any): any
    local Ok, Result = pcall(Callback, ...)
    if Ok then
        return Result
    end
    warn(`[cakeware] {What} failed: {Result}`)
    return Fallback
end

local function DummyObject()
    return Safe("the stand-in frame", nil, function()
        local Frame = Instance.new("Frame")
        Frame.BackgroundTransparency = 1
        Frame.Size = UDim2.fromOffset(0, 0)
        return Frame
    end)
end

local function DummyControl(Properties: any)
    local Control = {
        Enabled = false,
        Hue = 0.5,
        ListEnabled = {},
        Name = Properties and Properties.Name or "option",
        Object = DummyObject(),
        Properties = Properties,
        Sat = 0.3,
        Value = Properties and Properties.Default,
        Triggered = { Event = { Connect = function() return { Disconnect = function() end } end } },
    }
    Control.Triggered = NewSignal()
    function Control:SetValue() end
    function Control:Toggle() end
    function Control:Clean(Connection: any)
        return Connection
    end
    return Control
end

-- ---------------------------------------------------------------------------
-- legacy option/state compatibility
-- BasedHub owns the visible rows and Config owns persistence. The tables below
-- keep the field and method contracts used by the game files; they are not a
-- second, deferred copy of the old GUI.
-- ---------------------------------------------------------------------------
local function LegacyClone(Value, Seen)
    local Kind = typeof(Value)
    if Kind == "Color3" or Kind == "Font" or Kind == "Instance" or Kind == "Vector2" or Kind == "Vector3" or Kind == "UDim2" then
        return Value
    end
    if type(Value) ~= "table" then
        return Value
    end
    Seen = Seen or {}
    if Seen[Value] then
        return Seen[Value]
    end
    local Out = {}
    Seen[Value] = Out
    for Key, Item in Value do
        Out[LegacyClone(Key, Seen)] = LegacyClone(Item, Seen)
    end
    return Out
end

local function LegacyContains(List, Value)
    return type(List) == "table" and table.find(List, Value) ~= nil
end

local function LegacyRemove(List, Value)
    if type(List) ~= "table" then
        return
    end
    local Index = table.find(List, Value)
    if Index then
        table.remove(List, Index)
    end
end

local function LegacyFinite(Value)
    return type(Value) == "number" and Value == Value and Value ~= math.huge and Value ~= -math.huge
end

local function LegacyData(Data)
    return type(Data) == "table" and Data or {}
end

local function LegacySave(Data, Name, Value)
    Data = type(Data) == "table" and Data or {}
    Data[Name] = Value
    return Data
end

local function LegacyAddCleanup(Owner, Connection)
    if Connection == nil then
        return Connection
    end
    Owner.Connections = Owner.Connections or {}
    table.insert(Owner.Connections, Connection)
    return Connection
end

local function LegacyDisconnect(Connection)
    if Connection == nil then
        return
    end
    if type(Connection) == "function" then
        pcall(Connection)
    elseif type(Connection) == "thread" then
        if coroutine.status(Connection) ~= "dead" then
            pcall(task.cancel, Connection)
        end
    elseif typeof(Connection) == "Instance" then
        pcall(function()
            Connection:Destroy()
        end)
    elseif type(Connection) == "table" then
        if Connection.Disconnect then
            pcall(function()
                Connection:Disconnect()
            end)
        elseif Connection.Destroy then
            pcall(function()
                Connection:Destroy()
            end)
        end
    end
end

local function LegacyDisconnectAll(Owner)
    local Connections = Owner and Owner.Connections or {}
    if Owner then
        Owner.Connections = {}
    end
    for Index = #Connections, 1, -1 do
        LegacyDisconnect(Connections[Index])
    end
end

local function LegacyInstallCleanup(Owner)
    Owner.Connections = Owner.Connections or {}
    function Owner:Clean(Connection)
        return LegacyAddCleanup(self, Connection)
    end
    function Owner:DisconnectAll()
        LegacyDisconnectAll(self)
    end
    return Owner
end

local function LegacyMakeObject(Owner, Name)
    local Ok, Object = pcall(function()
        local Frame = Instance.new("Frame")
        Frame.Name = Name or "Option"
        Frame.BackgroundTransparency = 1
        Frame.Size = UDim2.fromOffset(0, 0)
        local Parent = Owner and Owner.Children or (cakeware.gui and cakeware.gui.ScaledGui)
        Frame.Parent = Parent
        return Frame
    end)
    if Ok and Object then
        return Object
    end
    -- The harness and a few executors do not expose Instance.new. Keep the API
    -- usable there; real Roblox takes the branch above.
    return {Name = Name or "Option", Visible = true, Parent = nil}
end

local function LegacySignal()
    local Signal = NewSignal()
    Signal.Event = Signal
    return Signal
end

local function LegacyOwnerPath(Owner)
    if Owner.Category and Owner.Category.Name then
        return `{Owner.Category.Name}/{Owner.Name or "module"}`
    end
    if Owner.PageName then
        return `{Owner.PageName}/{Owner.Name or "container"}`
    end
    return Owner.Name or "option"
end

local function LegacyRegister(Owner, Control, Props)
    Owner.Options = Owner.Options or {}
    -- A module's own bind is registered separately as Owner.Bind. It must not
    -- consume an Options index or appear in the dual numeric/name-indexed list.
    if Props.Module then
        Owner.Bind = Control
        return Control
    end
    Owner._optionCount = (Owner._optionCount or 0) + 1
    Control.Index = Owner._optionCount
    Owner.Options[Control.Index] = Control
    Owner.Options[Control.Name] = Control
    -- The legacy Targets constructor ignores Props.Name and publishes itself as
    -- Options.Targets.  Keep that lookup (and the display alias) on the adapter.
    if Control.Type == "Targets" then
        Owner.Options.Targets = Control
    end
    if Owner.OptionSpecs then
        table.insert(Owner.OptionSpecs, {Type = Control.Type, Settings = Props})
    end
    return Control
end

-- Initial callbacks are queued until the constructor has returned. A setter that
-- happens first supersedes them, so a feature never receives a stale default
-- after it has already received a real change.
local function LegacyEmit(Control, ...)
    Control._initial = nil
    local Feature = Control.Properties and Control.Properties.Function
    if not Feature then
        return
    end
    local Args = table.pack(...)
    Run(function()
        Feature(table.unpack(Args, 1, Args.n))
    end)
end

local function LegacyInitial(Control, ...)
    if not (Control.Properties and Control.Properties.Function) then
        return
    end
    local Initial = Control._initial
    if not Initial then
        Initial = {Items = {}, Scheduled = false}
        Control._initial = Initial
    end
    table.insert(Initial.Items, table.pack(...))
    if Initial.Scheduled then
        return
    end
    Initial.Scheduled = true
    task.defer(function()
        if Control._initial ~= Initial then
            return
        end
        Control._initial = nil
        for _, Args in Initial.Items do
            Run(function()
                Control.Properties.Function(table.unpack(Args, 1, Args.n))
            end)
        end
    end)
end

-- Write a flag without letting our own Config listener emit a second feature
-- callback. BasedHub's own listeners still run and repaint the row.
local function LegacyWrite(Control, Id, Value, Apply)
    local Previous = Control._syncing
    Control._syncing = true
    if Apply then
        Apply(Value)
    end
    Config.set(Id, Value)
    Control._syncing = Previous
end

local function LegacyWatch(Control, Id, Default, Apply, Notify)
    local Value = Config.define(Id, Default)
    Apply(Value)
    Config.on(Id, function(Next)
        if Control._syncing then
            return
        end
        Apply(Next)
        if (Control._batch or 0) == 0 and Notify then
            Notify(Next)
        end
    end)
    return Value
end

local function LegacyBatch(Control, Callback)
    Control._batch = (Control._batch or 0) + 1
    local Ok, Error = pcall(Callback)
    Control._batch -= 1
    if not Ok then
        error(Error, 0)
    end
end

local function LegacyAttach(Control, Result)
    if not Result then
        return
    end
    Control.Control = Result
    local Row = Result.row or Result
    local Object = Row and (Row.frame or Row.Object) or Result.frame or Result.Object
    if typeof(Object) == "Instance" and Object ~= Control.Object then
        local Old = Control.Object
        if Old and Old.GetChildren then
            for _, Child in Old:GetChildren() do
                pcall(function()
                    Child.Parent = Object
                end)
            end
        end
        Control.Object = Object
        if Old and Old.Destroy then
            pcall(function()
                Old:Destroy()
            end)
        end
    end
    Control._rowMounted = true
    Control.Deferred = false
    if Control._visible ~= nil and Control.Object then
        Control.Object.Visible = Control._visible
    end
    local Callbacks = Control._mountCallbacks or {}
    Control._mountCallbacks = {}
    for _, Callback in Callbacks do
        Run(function()
            Callback(Control)
        end)
    end
end

local function LegacyInstallControl(Control, Owner, Kind, Props, PageName, CardName, Id)
    Control.Name = Control.Name or Props.Name or Kind
    Control.Type = Kind
    Control.Properties = Props
    Control.Deferred = true
    Control.Object = Control.Object or LegacyMakeObject(Owner, Control.Name)
    Control._mountCallbacks = Control._mountCallbacks or {}
    Control._pageName = PageName or Owner.Name
    Control._cardName = CardName or Owner.Name
    LegacyInstallCleanup(Control)

    function Control:Mount()
        if self.Control then
            return self.Control
        end
        if not self._noRow and Queued[self._pageName] then
            local Page = Window.pages[self._pageName]
            if Page then
                pcall(Page.build, Page)
            end
        end
        if not self._rowMounted and self._noRow then
            self._rowMounted = true
            self.Deferred = false
            local Callbacks = self._mountCallbacks or {}
            self._mountCallbacks = {}
            for _, Callback in Callbacks do
                Run(function()
                    Callback(self)
                end)
            end
        end
        return self.Control or self.Object
    end

    function Control:OnMount(Callback)
        if self._rowMounted or self._noRow then
            Run(function()
                Callback(self)
            end)
        else
            table.insert(self._mountCallbacks, Callback)
        end
    end

    function Control:Color(Hue, Sat, Value, IsRainbow)
        if self.Control and self.Control.Color then
            pcall(function()
                self.Control:Color(Hue, Sat, Value, IsRainbow)
            end)
        end
        self.Hue, self.Sat, self.ColorValue = Hue, Sat, Value
        self.IsRainbow = IsRainbow == true
    end

    function Control:SetColor(Color)
        self._bindColor = Color
        if self.Control and self.Control.SetColor then
            pcall(function()
                self.Control:SetColor(Color)
            end)
        end
    end

    function Control:SetVisible(Visible)
        self._visible = Visible == true or (self.Keys and #self.Keys > 0) or false
        if self.Object then
            self.Object.Visible = self._visible
        end
    end

    function Control:SetParent(Parent)
        if self.Object then
            self.Object.Parent = Parent
        end
    end

    function Control:Destroy()
        self._destroyed = true
        LegacyRemove(cakeware.ActiveBinds, self)
        LegacyDisconnectAll(self)
        if self.Object and self.Object.Destroy then
            pcall(function()
                self.Object:Destroy()
            end)
        end
        if self.Triggered and self.Triggered.Connections then
            table.clear(self.Triggered.Connections)
        end
    end

    Control._queueRow = function()
        if Props.NoRow or Props.Module and Kind ~= "Bind" then
            Control._noRow = true
            return
        end
        OnRow(Control._pageName, Control._cardName, Props.Tooltip, function(Section)
            Control._section = Section
            local Spec = {
                id = Id,
                label = Control.Name,
                note = Props.Tooltip,
                default = Control.Default,
            }
            local Result
            if Kind == "Toggle" or Kind == "Stat" then
                Spec.default = Control.Enabled == true
                Result = Section:toggle(Spec)
            elseif Kind == "Slider" then
                Spec.min, Spec.max, Spec.step = Control.Min, Control.Max, Control.Decimal
                Spec.default = Control.Value
                if type(Control.Suffix) == "function" then
                    -- Legacy suffixes are callbacks returning "studs", "%", etc.
                    -- BasedHub accepts a formatter for the complete value label.
                    Spec.format = function(Value)
                        local Suffix = Control.Suffix(Value)
                        return tostring(Value) .. (Suffix and ` {Suffix}` or "")
                    end
                else
                    Spec.suffix = Control.Suffix
                end
                Result = Section:slider(Spec)
            elseif Kind == "Dropdown" or Kind == "Font" then
                Spec.options = Control.List
                Spec.default = Control._selected or Control.Value
                Result = Section:dropdown(Spec)
                Control._dropdown = Result
            elseif Kind == "TwoSlider" then
                Section:slider({id = Id .. "_min", label = `{Control.Name} min`, min = Control.Min, max = Control.Max, step = Control.Decimal, default = Control.ValueMin})
                Result = Section:slider({id = Id .. "_max", label = `{Control.Name} max`, min = Control.Min, max = Control.Max, step = Control.Decimal, default = Control.ValueMax})
            elseif Kind == "TextBox" then
                Spec.placeholder = Props.Placeholder
                Spec.default = Control.Value
                Result = Section:input(Spec)
            elseif Kind == "TextList" then
                Spec.id = Id .. "_enabled"
                Spec.options = Control.List
                Spec.default = Control.ListEnabled
                Result = Section:multi(Spec)
                Control._multi = Result
                if Props.AllowAdd ~= false then
                    local AddResult
                    AddResult = Section:input({label = `{Control.Name} add`, placeholder = Props.Placeholder or "Add entry...", changed = function(Text)
                        if Text and Text ~= "" then
                            Control:ChangeValue(Text)
                        end
                        if AddResult and AddResult.box then
                            AddResult.box.Text = ""
                        end
                    end})
                end
            elseif Kind == "ColorSlider" or Kind == "GUISlider" then
                Spec.default = Control._color or Color3.fromHSV(Control.Hue, Control.Sat, Control.Value)
                Result = Section:color(Spec)
            elseif Kind == "Targets" then
                Spec.id = Id .. "_selected"
                Spec.options = {"Players", "NPCs", "Invisible", "Walls"}
                Spec.default = Control.ListEnabled
                Result = Section:multi(Spec)
                Control._multi = Result
                Section:dropdown({id = Id .. "_priority", label = `{Control.Name} priority`, options = Control.Priority.List, default = Control.Priority.Value})
            elseif Kind == "Bind" then
                Spec.id = Id .. "_key"
                Spec.default = Control.Keys[1] or "None"
                Result = Section:keybind(Spec)
            elseif Kind == "Button" then
                Result = Section:button({label = Control.Name, note = Props.Tooltip, run = function()
                    Control:Run()
                end})
            elseif Kind == "Divider" then
                Result = Section:note({text = Props.Text or Control.Name, tone = "sub"})
            end
            if Result then
                LegacyAttach(Control, Result)
            elseif Kind == "Divider" then
                Control._rowMounted = true
                Control.Deferred = false
            end
        end)
    end
end

local LegacyOptionMethods = {
    CreateToggle = "Toggle",
    CreateSlider = "Slider",
    CreateDropdown = "Dropdown",
    CreateTwoSlider = "TwoSlider",
    CreateTextBox = "TextBox",
    CreateTextList = "TextList",
    CreateColorSlider = "ColorSlider",
    CreateButton = "Button",
    CreateDivider = "Divider",
    CreateTargets = "Targets",
    CreateFont = "Font",
    CreateBind = "Bind",
    CreateStat = "Stat",
}

local LegacyCreateOption

local function LegacyInstallOptionMethods(Owner, PageName, CardName)
    for Method, Kind in LegacyOptionMethods do
        Owner[Method] = function(Self, Props)
            return LegacyCreateOption(Self, Kind, Props, PageName or Self.Name, CardName or Self.Name)
        end
    end
    LegacyInstallComponents(Owner)
    return Owner
end

local LegacyInstallBindDispatcher


LegacyCreateOption = function(Owner, Kind, Props, PageName, CardName)
    Props = Props or {}
    Kind = Kind or "Toggle"
    local Name = Props.Name or (Kind == "Bind" and "Bind" or Kind)
    local Id = NextId(`{LegacyOwnerPath(Owner)}_{Name}`)
    local Control = {
        Name = Name,
        Type = Kind,
        Properties = Props,
        Connections = {},
        Enabled = false,
    }
    LegacyInstallControl(Control, Owner, Kind, Props, PageName, CardName, Id)

    local function Touch()
        cakeware:QueueSave()
    end

    if Kind == "Toggle" or Kind == "Stat" then
        local Default = Props.Default == true
        Control.Default = Default
        Control.Type = Kind == "Stat" and "Stat" or "Toggle"
        local function Apply(Value)
            Control.Enabled = Value == true
            Control.Value = Control.Enabled
        end
        LegacyWatch(Control, Id, Default, Apply, function(Value)
            LegacyEmit(Control, Value == true)
        end)
        function Control:Toggle()
            local Next = not self.Enabled
            LegacyWrite(self, Id, Next, function(Value)
                self.Enabled = Value == true
                self.Value = self.Enabled
            end)
            LegacyEmit(self, self.Enabled)
            Touch()
            return self.Enabled
        end
        function Control:SetValue(Value)
            local Next = Value == true
            if self.Enabled == Next then
                return
            end
            LegacyWrite(self, Id, Next, function(Value)
                self.Enabled = Value == true
                self.Value = self.Enabled
            end)
            LegacyEmit(self, self.Enabled)
            Touch()
        end
        function Control:Load(Data)
            Data = LegacyData(Data)
            self:SetValue(Data.Enabled == true)
            if self.Bind and Data.Bind then
                self.Bind:Load(Data.Bind)
            end
        end
        function Control:Save(Data)
            Data = LegacySave(Data, self.Name, {Enabled = self.Enabled})
            if self.Bind then
                self.Bind:Save(Data[self.Name])
            end
            return Data
        end
        if Default then
            LegacyInitial(Control, Control.Enabled)
        end

    elseif Kind == "Slider" then
        Control.Decimal = Props.Decimal or 1
        Control.Min = Props.Min or 0
        Control.Max = Props.Max or 100
        Control.Default = Props.Default or Control.Min
        Control.Suffix = Props.Suffix
        local function Apply(Value)
            if LegacyFinite(Value) then
                Control.Value = math.clamp(Value, Control.Min, Control.Max)
            end
        end
        LegacyWatch(Control, Id, Control.Default, Apply, function(Value)
            LegacyEmit(Control, Control.Value, Control._released == true)
        end)
        function Control:SetValue(Value, _, WasReleased)
            if not LegacyFinite(Value) then
                return
            end
            Value = math.clamp(Value, self.Min, self.Max)
            self._released = WasReleased == true
            local Previous = self.Value
            LegacyWrite(self, Id, Value, function(Next)
                self.Value = math.clamp(Next, self.Min, self.Max)
            end)
            self._released = nil
            if Previous == self.Value and not WasReleased then
                return
            end
            LegacyEmit(self, self.Value, WasReleased == true)
            Touch()
        end
        function Control:Load(Data)
            Data = LegacyData(Data)
            local Value = Data.Value
            if Value == Data.Max and Data.Max ~= self.Max then
                Value = self.Max
            end
            if LegacyFinite(Value) then
                self:SetValue(Value, nil, true)
            end
        end
        function Control:Save(Data)
            return LegacySave(Data, self.Name, {Value = self.Value, Max = self.Max})
        end

    elseif Kind == "Dropdown" or Kind == "Font" then
        local Faces = {"Gotham", "GothamMedium", "GothamBold", "SourceSans", "SourceSansBold", "Roboto", "RobotoBold", "Code", "Ubuntu", "Arial", "ArialBold", "Custom"}
        local List = Kind == "Font" and LegacyClone(Faces) or LegacyClone(Props.List or {})
        if #List == 0 then
            List = {"None"}
        end
        local Default = Kind == "Font" and (Props.Default or Props.Blacklist or "Gotham") or (Props.Default or List[1] or "None")
        if not LegacyContains(List, Default) then
            table.insert(List, 1, Default)
        end
        Control.List = List
        Control.Default = Default
        Control._selected = Default
        local function FontFor(Value)
            if typeof(Value) == "Font" then
                return Value
            end
            local Ok, Result = pcall(function()
                return Font.fromEnum(Enum.Font[Value] or Enum.Font.Gotham)
            end)
            if Ok and Result then
                return Result
            end
            local OkNew, NewResult = pcall(function()
                return Font.new(Value or "Gotham", Enum.FontWeight.Regular)
            end)
            return OkNew and NewResult or Font.fromEnum(Enum.Font.Gotham)
        end
        local function Apply(Value)
            if not LegacyContains(List, Value) then
                Value = List[1] or "None"
            end
            Control._selected = Value
            if Kind == "Font" then
                Control.Value = Control._fontObject and Value == "Custom" and Control._fontObject or FontFor(Value)
                Control.Font = Control.Value
            else
                Control.Value = Value
            end
        end
        Apply(Config.define(Id, Default))
        Config.on(Id, function(Value)
            if Control._syncing then
                return
            end
            Control._fontObject = nil
            Apply(Value)
            if Kind == "Font" then
                LegacyEmit(Control, Control.Value)
            else
                LegacyEmit(Control, Control.Value, false)
            end
        end)
        function Control:SetValue(Value, IsClick)
            if Kind == "Font" and typeof(Value) == "Font" then
                self._fontObject = Value
                LegacyWrite(self, Id, "Custom", function()
                    self._selected = "Custom"
                    self.Value = Value
                    self.Font = Value
                end)
                LegacyEmit(self, Value)
                Touch()
                return
            end
            if not LegacyContains(self.List, Value) then
                Value = self.List[1] or "None"
            end
            self._fontObject = nil
            LegacyWrite(self, Id, Value, function(Next)
                Apply(Next)
            end)
            if Kind == "Font" then
                LegacyEmit(self, self.Value)
            else
                LegacyEmit(self, self.Value, IsClick == true)
            end
            if self._dropdown and self._dropdown.options then
                self._dropdown.options(self.List)
            end
            Touch()
        end
        function Control:Change(List2)
            self.List = LegacyClone(List2 or {})
            if #self.List == 0 then
                self.List = {"None"}
            end
            Props.List = self.List
            if not LegacyContains(self.List, self._selected) then
                self:SetValue(self._selected)
            end
            if self._dropdown and self._dropdown.options then
                self._dropdown.options(self.List)
            end
        end
        function Control:Load(Data)
            Data = LegacyData(Data)
            if Data.Value ~= nil then
                self:SetValue(Data.Value)
            elseif Data.Selected ~= nil then
                self:SetValue(Data.Selected)
            end
        end
        function Control:Save(Data)
            return LegacySave(Data, self.Name, {Value = self._selected})
        end

    elseif Kind == "TwoSlider" then
        local LowId, HighId = Id .. "_min", Id .. "_max"
        Control.Decimal = Props.Decimal or 1
        Control.Min = Props.Min or 0
        Control.Max = Props.Max or 100
        Control.DefaultMin = Props.DefaultMin or Control.Min
        Control.DefaultMax = Props.DefaultMax or 10
        Control.ValueMin = Config.define(LowId, Control.DefaultMin)
        Control.ValueMax = Config.define(HighId, Control.DefaultMax)
        if not LegacyFinite(Control.ValueMin) then
            Control.ValueMin = Control.DefaultMin
        end
        if not LegacyFinite(Control.ValueMax) then
            Control.ValueMax = Control.DefaultMax
        end
        local function ApplyLow(Value)
            if LegacyFinite(Value) then
                Control.ValueMin = Value
            end
        end
        local function ApplyHigh(Value)
            if LegacyFinite(Value) then
                Control.ValueMax = Value
            end
        end
        local function Changed()
            if (Control._batch or 0) == 0 then
                LegacyEmit(Control, Control.ValueMin, Control.ValueMax, Control)
            end
        end
        Config.on(LowId, function(Value)
            if Control._syncing then
                return
            end
            ApplyLow(Value)
            Changed()
        end)
        Config.on(HighId, function(Value)
            if Control._syncing then
                return
            end
            ApplyHigh(Value)
            Changed()
        end)
        function Control:SetValue(IsMax, Value, Other)
            if type(IsMax) == "number" and type(Value) == "number" then
                LegacyBatch(self, function()
                    LegacyWrite(self, LowId, IsMax, ApplyLow)
                    LegacyWrite(self, HighId, Value, ApplyHigh)
                end)
            elseif type(IsMax) == "boolean" and LegacyFinite(Value) then
                LegacyWrite(self, IsMax and HighId or LowId, Value, IsMax and ApplyHigh or ApplyLow)
            else
                return
            end
            LegacyEmit(self, self.ValueMin, self.ValueMax, self)
            Touch()
        end
        function Control:GetRandomValue()
            local Low, High = math.min(self.ValueMin, self.ValueMax), math.max(self.ValueMin, self.ValueMax)
            if Low == High then
                return Low
            end
            local Ok, Generator = pcall(function()
                return Random.new()
            end)
            if Ok and Generator and Generator.NextNumber then
                return Generator:NextNumber(Low, High)
            end
            return math.random() * (High - Low) + Low
        end
        function Control:Load(Data)
            Data = LegacyData(Data)
            local Low = Data.ValueMin or Data.Value or self.ValueMin
            local High = Data.ValueMax or Data.Value or self.ValueMax
            self:SetValue(Low, High)
        end
        function Control:Save(Data)
            return LegacySave(Data, self.Name, {ValueMin = self.ValueMin, ValueMax = self.ValueMax})
        end

    elseif Kind == "TextBox" then
        Control.Default = Props.Default or ""
        local function Apply(Value)
            Control.Value = tostring(Value or "")
        end
        LegacyWatch(Control, Id, Control.Default, Apply, function()
            LegacyEmit(Control, false)
        end)
        function Control:SetValue(Value, Enter)
            Value = tostring(Value or "")
            LegacyWrite(self, Id, Value, function(Next)
                self.Value = tostring(Next or "")
            end)
            if self.Control and self.Control.box and not self.Control.box:IsFocused() then
                self.Control.box.Text = self.Value
            end
            LegacyEmit(self, Enter == true)
            Touch()
        end
        function Control:Load(Data)
            Data = LegacyData(Data)
            if Data.Value ~= nil then
                self:SetValue(tostring(Data.Value))
            end
        end
        function Control:Save(Data)
            return LegacySave(Data, self.Name, {Value = self.Value})
        end


    elseif Kind == "TextList" then
        local Default = LegacyClone(Props.Default or {})
        local EnabledDefault = LegacyClone(Props.DefaultEnabled or Default)
        Control.Default = LegacyClone(Default)
        Control.List = LegacyClone(Default)
        Control.ListEnabled = LegacyClone(EnabledDefault)
        Control.Objects = Control.Objects or {}
        Control.Window = Control.Window or {Visible = false}
        local StateId, UiId = Id .. "_state", Id .. "_enabled"
        local function Snapshot()
            return {List = LegacyClone(Control.List), ListEnabled = LegacyClone(Control.ListEnabled)}
        end
        local function ApplyState(State)
            State = type(State) == "table" and State or {}
            Control.List = LegacyClone(State.List or Default)
            Control.ListEnabled = LegacyClone(State.ListEnabled or EnabledDefault)
        end
        ApplyState(Config.define(StateId, Snapshot()))
        Config.define(UiId, LegacyClone(Control.ListEnabled))
        local function RefreshMulti()
            if Control._multi and Control._multi.options then
                Control._multi.options(Control.List)
            end
        end
        local function Changed()
            RefreshMulti()
            LegacyEmit(Control, Control.List)
        end
        Config.on(StateId, function(State)
            if Control._syncing then
                return
            end
            ApplyState(State)
            LegacyWrite(Control, UiId, LegacyClone(Control.ListEnabled))
            if (Control._batch or 0) == 0 then
                Changed()
            end
        end)
        Config.on(UiId, function(Value)
            if Control._syncing then
                return
            end
            Control.ListEnabled = LegacyClone(type(Value) == "table" and Value or {})
            for _, Entry in Control.ListEnabled do
                if not LegacyContains(Control.List, Entry) then
                    table.insert(Control.List, Entry)
                end
            end
            LegacyWrite(Control, StateId, Snapshot())
            if (Control._batch or 0) == 0 then
                Changed()
            end
        end)
        function Control:ChangeValue(Value)
            LegacyBatch(self, function()
                if Value ~= nil and Value ~= "" then
                    if LegacyContains(self.List, Value) then
                        LegacyRemove(self.List, Value)
                        LegacyRemove(self.ListEnabled, Value)
                    else
                        table.insert(self.List, Value)
                        table.insert(self.ListEnabled, Value)
                    end
                end
                LegacyWrite(self, StateId, Snapshot())
                LegacyWrite(self, UiId, LegacyClone(self.ListEnabled))
            end)
            Changed()
            Touch()
        end
        function Control:SetValue(Value)
            if type(Value) == "table" then
                self.List = LegacyClone(Value.List or Value)
                self.ListEnabled = LegacyClone(Value.ListEnabled or Value)
                LegacyBatch(self, function()
                    LegacyWrite(self, StateId, Snapshot())
                    LegacyWrite(self, UiId, LegacyClone(self.ListEnabled))
                end)
                Changed()
                Touch()
            else
                self:ChangeValue(Value)
            end
        end
        function Control:Load(Data)
            Data = LegacyData(Data)
            self.List = LegacyClone(Data.List or {})
            self.ListEnabled = LegacyClone(Data.ListEnabled or {})
            LegacyBatch(self, function()
                LegacyWrite(self, StateId, Snapshot())
                LegacyWrite(self, UiId, LegacyClone(self.ListEnabled))
            end)
            Changed()
            Touch()
        end
        function Control:Save(Data)
            return LegacySave(Data, self.Name, {List = LegacyClone(self.List), ListEnabled = LegacyClone(self.ListEnabled)})
        end
        if Props.Default ~= nil then
            LegacyInitial(Control, Control.List)
        end

    elseif Kind == "ColorSlider" or Kind == "GUISlider" then
        local Hue = Props.DefaultHue or 0.44
        local Sat = Props.DefaultSat or 1
        local Value = Props.DefaultValue or 1
        local Opacity = Props.DefaultOpacity or 1
        if Props.DefaultHex then
            local Ok, Color = pcall(function()
                return Color3.fromHex(Props.DefaultHex)
            end)
            if Ok and Color then
                Hue, Sat, Value = Color:ToHSV()
            end
        end
        Control.Hue, Control.Sat, Control.Value, Control.Opacity = Hue, Sat, Value, Opacity
        Control.Rainbow = false
        Control.Theme = Props.Theme or "Based"
        local ColorId, OpacityId = Id .. "_color", Id .. "_opacity"
        local function ColorValue()
            return Color3.fromHSV(Control.Hue, Control.Sat, Control.Value)
        end
        Control._color = Config.define(ColorId, ColorValue())
        Control.Opacity = Config.define(OpacityId, Opacity)
        local function ApplyColor(Color)
            if typeof(Color) == "Color3" then
                Control._color = Color
                Control.Hue, Control.Sat, Control.Value = Color:ToHSV()
            end
        end
        local function ApplyOpacity(Value)
            if type(Value) == "number" then
                Control.Opacity = Value
            end
        end
        ApplyColor(Control._color)
        ApplyOpacity(Control.Opacity)
        local function Changed()
            if (Control._batch or 0) == 0 then
                LegacyEmit(Control, Control.Hue, Control.Sat, Control.Value, Control.Opacity)
            end
        end
        Config.on(ColorId, function(Value)
            if Control._syncing then
                return
            end
            ApplyColor(Value)
            Changed()
        end)
        Config.on(OpacityId, function(Value)
            if Control._syncing then
                return
            end
            ApplyOpacity(Value)
            Changed()
        end)
        function Control:SetValue(H, S, V, O)
            self.Hue = H or self.Hue
            self.Sat = S or self.Sat
            self.Value = V or self.Value
            self.Opacity = O or self.Opacity
            LegacyBatch(self, function()
                LegacyWrite(self, ColorId, Color3.fromHSV(self.Hue, self.Sat, self.Value), function(Color)
                    self._color = Color
                end)
                LegacyWrite(self, OpacityId, self.Opacity)
            end)
            if not self.Rainbow then
                Touch()
            end
            LegacyEmit(self, self.Hue, self.Sat, self.Value, self.Opacity)
        end
        function Control:Toggle()
            self.Rainbow = not self.Rainbow
            cakeware.RainbowSliders = cakeware.RainbowSliders or {}
            local Index = table.find(cakeware.RainbowSliders, self)
            if self.Rainbow and not Index then
                table.insert(cakeware.RainbowSliders, self)
            elseif not self.Rainbow and Index then
                table.remove(cakeware.RainbowSliders, Index)
            end
            Touch()
        end
        function Control:Load(Data)
            Data = LegacyData(Data)
            self.Rainbow = Data.Rainbow == true
            self:SetValue(Data.Hue, Data.Sat, Data.Value, Data.Opacity)
        end
        function Control:Save(Data)
            return LegacySave(Data, self.Name, {Hue = self.Hue, Sat = self.Sat, Value = self.Value, Opacity = self.Opacity, Rainbow = self.Rainbow, Theme = self.Theme})
        end

    elseif Kind == "Targets" then
        local Names = {"Players", "NPCs", "Invisible", "Walls"}
        Control.Default = {Players = Props.Players == true, NPCs = Props.NPCs == true, Invisible = Props.Invisible == true, Walls = Props.Walls == true, Priority = "Players"}
        Control.Objects = Control.Objects or {}
        Control.ListEnabled = {}
        local SelectedId, PriorityId = Id .. "_selected", Id .. "_priority"
        local function TargetButton(TargetName)
            local Button = {Enabled = false, Type = "TargetsButton", Name = TargetName}
            Button.Object = LegacyMakeObject(Owner, TargetName)
            function Button:Toggle()
                Control:SetTarget(TargetName, not self.Enabled)
                return self.Enabled
            end
            return Button
        end
        for _, TargetName in Names do
            Control[TargetName] = TargetButton(TargetName)
        end
        Control.Priority = {Default = "Players", List = {"Players", "NPCs", "None", "Closest", "Farthest", "Lowest health", "Highest health", "Crosshair"}, Type = "Dropdown", Value = "Players"}
        local function Selected()
            local Result = {}
            for _, TargetName in Names do
                if Control[TargetName].Enabled then
                    table.insert(Result, TargetName)
                end
            end
            return Result
        end
        local function ApplyTarget(TargetName, Value)
            Control[TargetName].Enabled = Value == true
        end
        local function ApplyPriority(Value)
            if LegacyContains(Control.Priority.List, Value) then
                Control.Priority.Value = Value
            end
        end
        for _, TargetName in Names do
            local TargetId = Id .. "_" .. TargetName
            ApplyTarget(TargetName, Config.define(TargetId, Control.Default[TargetName]))
            Config.on(TargetId, function(Value)
                if Control._syncing then
                    return
                end
                ApplyTarget(TargetName, Value)
                Control.ListEnabled = Selected()
                LegacyWrite(Control, SelectedId, LegacyClone(Control.ListEnabled))
                if (Control._batch or 0) == 0 then
                    if TargetName == "Players" or TargetName == "NPCs" then
                        LegacyEmit(Control, Value == true)
                    else
                        LegacyEmit(Control)
                    end
                end
            end)
        end
        ApplyPriority(Config.define(PriorityId, "Players"))
        Control.ListEnabled = Selected()
        Config.define(SelectedId, LegacyClone(Control.ListEnabled))
        Config.on(SelectedId, function(Value)
            if Control._syncing then
                return
            end
            LegacyBatch(Control, function()
                for _, TargetName in Names do
                    local Enabled = LegacyContains(Value, TargetName)
                    ApplyTarget(TargetName, Enabled)
                    LegacyWrite(Control, Id .. "_" .. TargetName, Enabled)
                end
            end)
            Control.ListEnabled = Selected()
            if (Control._batch or 0) == 0 then
                LegacyEmit(Control)
            end
        end)
        Config.on(PriorityId, function(Value)
            if Control._syncing then
                return
            end
            ApplyPriority(Value)
            if (Control._batch or 0) == 0 then
                LegacyEmit(Control, Control.Priority.Value, false)
            end
        end)
        function Control.Priority:SetValue(Value, IsClick)
            if not LegacyContains(self.List, Value) then
                Value = self.List[1] or "None"
            end
            LegacyWrite(Control, PriorityId, Value, function(Next)
                self.Value = Next
            end)
            LegacyEmit(Control, self.Value, IsClick == true)
            Touch()
        end
        function Control:SetTarget(TargetName, Enabled)
            if not Control[TargetName] then
                return
            end
            Enabled = Enabled == true
            LegacyBatch(self, function()
                ApplyTarget(TargetName, Enabled)
                LegacyWrite(self, Id .. "_" .. TargetName, Enabled)
                self.ListEnabled = Selected()
                LegacyWrite(self, SelectedId, LegacyClone(self.ListEnabled))
            end)
            if TargetName == "Players" or TargetName == "NPCs" then
                LegacyEmit(self, Enabled)
            else
                LegacyEmit(self)
            end
            Touch()
        end
        function Control:SetValue(Value)
            Value = type(Value) == "table" and Value or {}
            LegacyBatch(self, function()
                for _, TargetName in Names do
                    if Value[TargetName] ~= nil then
                        ApplyTarget(TargetName, Value[TargetName])
                        LegacyWrite(self, Id .. "_" .. TargetName, Value[TargetName] == true)
                    end
                end
                self.ListEnabled = Selected()
                LegacyWrite(self, SelectedId, LegacyClone(self.ListEnabled))
                if Value.Priority then
                    ApplyPriority(Value.Priority)
                    LegacyWrite(self, PriorityId, self.Priority.Value)
                end
            end)
            LegacyEmit(self)
            Touch()
        end
        function Control:Load(Data)
            Data = LegacyData(Data)
            if Data.Targets then
                Data = Data.Targets
            end
            self:SetValue(Data)
        end
        function Control:Save(Data)
            Data = Data or {}
            Data.Targets = {Players = self.Players.Enabled, NPCs = self.NPCs.Enabled, Invisible = self.Invisible.Enabled, Walls = self.Walls.Enabled, Priority = self.Priority.Value}
            return Data
        end
        function Control:Update()
        end
        function Control:Clear()
        end
        for _, TargetName in Names do
            if Control.Default[TargetName] then
                LegacyInitial(Control, TargetName == "Players" or TargetName == "NPCs" and true or nil)
            end
        end

    elseif Kind == "Bind" then
        Control.Hold = Props.Hold == true
        local DefaultKeys = Props.Default or {}
        if type(DefaultKeys) == "string" then
            DefaultKeys = {DefaultKeys}
        end
        Control.Keys = LegacyClone(DefaultKeys)
        Control.Triggered = LegacySignal()
        Control.Triggered.Event = Control.Triggered
        local StateId, UiId = Id .. "_state", Id .. "_key"
        local function Snapshot()
            return {Keys = LegacyClone(Control.Keys), Hold = Control.Hold == true}
        end
        local function Active()
            local Index = table.find(cakeware.ActiveBinds, Control)
            if #Control.Keys > 0 and not Index then
                table.insert(cakeware.ActiveBinds, Control)
            elseif #Control.Keys == 0 and Index then
                table.remove(cakeware.ActiveBinds, Index)
            end
        end
        local function ApplyState(State)
            State = type(State) == "table" and State or {}
            Control.Keys = LegacyClone(State.Keys or {})
            Control.Hold = State.Hold == true
            Active()
        end
        ApplyState(Config.define(StateId, Snapshot()))
        local StoredKey = Config.define(UiId, Control.Keys[1] or "None")
        if #Control.Keys == 0 and StoredKey and StoredKey ~= "None" then
            Control.Keys = {StoredKey}
            Active()
        end
        Config.on(StateId, function(Value)
            if Control._syncing then
                return
            end
            ApplyState(Value)
            LegacyWrite(Control, UiId, Control.Keys[1] or "None")
        end)
        Config.on(UiId, function(Value)
            if Control._syncing then
                return
            end
            if Value == nil or Value == "None" then
                Control.Keys = {}
            else
                Control.Keys = {Value}
            end
            LegacyWrite(Control, StateId, Snapshot())
            Active()
        end)
        function Control:SetBind(Keys, Mouse)
            Keys = LegacyClone(Keys or {})
            if self.Properties.NoRemove and #Keys == 0 then
                Keys = LegacyClone(self.Properties.Default or {})
            end
            self.Keys = Keys
            self.Binding = nil
            LegacyBatch(self, function()
                LegacyWrite(self, StateId, Snapshot())
                LegacyWrite(self, UiId, Keys[1] or "None")
            end)
            Active()
            Touch()
        end
        function Control:SetVisible(Visible)
            self._visible = Visible == true or #self.Keys > 0
            if self.Object then
                self.Object.Visible = self._visible
            end
        end
        function Control:CreateMobileButton(Position)
            self:DestroyMobileButton()
            local Ok, Button = pcall(function()
                local Object = Instance.new("TextButton")
                Object.Name = "MobileBind"
                Object.Text = self.Name or "Bind"
                Object.Position = UDim2.fromOffset(Position.X, Position.Y)
                Object.Size = UDim2.fromOffset(40, 40)
                Object.Parent = cakeware.gui
                Object.MouseButton1Click:Connect(function()
                    self.Triggered:Fire(true)
                end)
                return Object
            end)
            if Ok then
                self.Mobile = Button
                Touch()
            end
        end
        function Control:DestroyMobileButton()
            if self.Mobile then
                self.Mobile:Destroy()
                self.Mobile = nil
                Touch()
            end
        end
        function Control:Destroy()
            LegacyRemove(cakeware.ActiveBinds, self)
            self.Keys = {}
            self:DestroyMobileButton()
            if self.Object and self.Object.Destroy then
                pcall(function()
                    self.Object:Destroy()
                end)
            end
            if self.Triggered and self.Triggered.Connections then
                table.clear(self.Triggered.Connections)
            end
            self._destroyed = true
        end
        function Control:Load(Data)
            Data = LegacyData(Data)
            self.Hold = Data.Hold == nil and Props.Hold == true or Data.Hold == true
            self:SetBind(Data.Keys or {})
            if Data.Mobile then
                self:CreateMobileButton(Vector2.new(Data.Mobile.X, Data.Mobile.Y))
            end
        end
        function Control:Save(Data)
            local Entry = {Keys = LegacyClone(self.Keys), Hold = self.Hold}
            if self.Mobile then
                Entry.Mobile = {X = self.Mobile.Position.X.Offset, Y = self.Mobile.Position.Y.Offset}
            end
            return LegacySave(Data, self.Properties.Name or "Bind", Entry)
        end
        Active()

    elseif Kind == "Button" or Kind == "Divider" then
        Control.Type = Kind
        Control.Value = Props.Default
        Control._ready = true
        function Control:Run()
            if self.Properties.Function then
                Run(function()
                    self.Properties.Function()
                end)
            end
        end
        function Control:Toggle()
            self:Run()
        end
        function Control:Save(Data)
            return LegacySave(Data, self.Name, {Value = self.Value})
        end
        function Control:Load()
        end
    end

    if Kind == "Bind" and LegacyInstallBindDispatcher then
        LegacyInstallBindDispatcher()
    end
    if Control._queueRow then
        Control._queueRow()
    end
    return LegacyRegister(Owner, Control, Props)
end

LegacyInstallBindDispatcher = function()
    if cakeware._legacyBindDispatcher then
        return
    end
    cakeware._legacyBindDispatcher = true
    cakeware.HeldKeybinds = cakeware.HeldKeybinds or {}
    local UserInputService = game:GetService("UserInputService")
    local function KeyName(Input)
        if Config.keyName then
            local Ok, Key = pcall(Config.keyName, Input)
            if Ok and Key then
                return Key
            end
        end
        return Input.KeyCode and Input.KeyCode.Name or nil
    end
    local function CheckKeys(Held, Required)
        if type(Required) ~= "table" or #Required == 0 then
            return false
        end
        for _, Key in Required do
            if not LegacyContains(Held, Key) then
                return false
            end
        end
        return true
    end
    cakeware:Clean(UserInputService.InputBegan:Connect(function(Input)
        if UserInputService:GetFocusedTextBox() then
            return
        end
        local Key = KeyName(Input)
        if not Key or Key == "Unknown" then
            return
        end
        if not LegacyContains(cakeware.HeldKeybinds, Key) then
            table.insert(cakeware.HeldKeybinds, Key)
        end
        if cakeware.Binding then
            return
        end
        for _, Bind in table.clone(cakeware.ActiveBinds) do
            if CheckKeys(cakeware.HeldKeybinds, Bind.Keys) and LegacyContains(Bind.Keys, Key) then
                Bind.Triggered:Fire(true)
            end
        end
    end))
    cakeware:Clean(UserInputService.InputEnded:Connect(function(Input)
        local Key = KeyName(Input)
        if cakeware.Binding then
            cakeware.Binding:SetBind(cakeware.HeldKeybinds, true)
            cakeware.Binding = nil
        else
            for _, Bind in table.clone(cakeware.ActiveBinds) do
                if Bind.Hold and CheckKeys(cakeware.HeldKeybinds, Bind.Keys) and LegacyContains(Bind.Keys, Key) then
                    Bind.Triggered:Fire(false)
                end
            end
        end
        LegacyRemove(cakeware.HeldKeybinds, Key)
    end))
end


-- ---------------------------------------------------------------------------
-- modules, categories, category lists, and settings panes
-- ---------------------------------------------------------------------------
local CategoryMethods = {}
CategoryMethods.__index = CategoryMethods

local function LegacyTouch()
    cakeware:QueueSave()
end

-- Options are exposed both as an ordered array and as a name map for legacy
-- feature code.  Iterate the array first and de-duplicate the map aliases so a
-- save cannot write (or load) the same control twice.
local function LegacyOptionList(Owner)
    local Result, Seen = {}, {}
    local Options = Owner and Owner.Options
    if type(Options) ~= "table" then
        return Result
    end
    local function Add(Component)
        if Component ~= nil and not Seen[Component] then
            Seen[Component] = true
            table.insert(Result, Component)
        end
    end
    for Index = 1, #Options do
        Add(Options[Index])
    end
    for Key, Component in pairs(Options) do
        if type(Key) ~= "number" then
            Add(Component)
        end
    end
    return Result
end

function cakeware:SaveOptions(Object)
    local Data = {}
    for _, Component in LegacyOptionList(Object) do
        if type(Component) == "table" and type(Component.Save) == "function" then
            local Ok, Error = pcall(Component.Save, Component, Data)
            if not Ok then
                warn(`[cakeware] could not save {Component.Name or "option"}: {Error}`)
            end
        end
    end
    return Data
end

function cakeware:LoadOptions(Object, Data)
    Data = LegacyData(Data)
    for Name, Value in Data do
        local Options = Object and Object.Options
        local Component = Options and (Options[Name] or (Name == "Targets" and Options.Targets))
        if Component and type(Component.Load) == "function" then
            local Ok, Error = pcall(Component.Load, Component, Value)
            if not Ok then
                warn(`[cakeware] could not load {Name}: {Error}`)
            end
        end
    end
end

local function LegacyModuleSave(Module, Data)
    Data = Data or {}
    local Entry = {
        Enabled = Module.Enabled == true,
        Options = cakeware:SaveOptions(Module),
        Visible = Module.Visible ~= false,
        Favorited = Module.FavoriteIndex,
    }
    Data[Module.Name] = Entry
    if Module.Bind then
        Module.Bind:Save(Entry)
    end
    return Data
end

local function LegacyModuleLoad(Module, Data)
    Data = LegacyData(Data)
    cakeware:LoadOptions(Module, Data.Options)
    if Module.Bind then
        Module.Bind:Load(Data.Bind or {Keys = {}})
    end
    Module:SetEnabled(Data.Enabled == true)
    if Data.Visible ~= nil then
        Module:SetVisible(Data.Visible, true)
    end
    if Data.Favorited then
        Module:SetFavorite(Data.Favorited)
    end
end

function CategoryMethods:CreateModule(Properties)
    Properties = Properties or {}
    local Name = Properties.Name or "Module"
    local Module = {
        Category = self,
        CategoryName = self.Name,
        ConfigName = Properties.ConfigName or Name,
        Enabled = false,
        Favorited = false,
        Highlighted = false,
        Index = #self.Modules + 1,
        Name = Name,
        OptionSpecs = {},
        Options = {},
        Properties = Properties,
        Visible = true,
        Type = "Module",
    }
    Module.Children = LegacyMakeObject(Module, Name)
    Module.Object = LegacyMakeObject(Module, `{Name}Card`)
    LegacyInstallCleanup(Module)

    local EnabledId = NextId(self.Name .. "/" .. Name .. "_enabled")
    Module.EnabledId = EnabledId
    local InitialEnabled = Config.define(EnabledId, Properties.Default == true)
    Module.Enabled = InitialEnabled == true
    OnRow(self.Name, Name, Properties.Tooltip, function(Section)
        Section:toggle({id = EnabledId, label = Name, note = Properties.Tooltip, default = InitialEnabled})
    end)
    Config.on(EnabledId, function(Value)
        if Module._syncing then
            return
        end
        local On = Value == true
        if Module.Enabled == On then
            return
        end
        Module.Enabled = On
        if not On then
            LegacyDisconnectAll(Module)
        end
        if Properties.Function then
            Run(function()
                Properties.Function(On)
            end)
        end
    end)

    function Module:Toggle()
        local Next = not self.Enabled
        LegacyWrite(self, EnabledId, Next, function(Value)
            self.Enabled = Value == true
        end)
        if not Next then
            LegacyDisconnectAll(self)
        end
        if Properties.Function then
            Run(function()
                Properties.Function(self.Enabled)
            end)
        end
        LegacyTouch()
        return self.Enabled
    end
    function Module:SetEnabled(Value)
        Value = Value == true
        if self.Enabled == Value then
            return
        end
        LegacyWrite(self, EnabledId, Value, function(Next)
            self.Enabled = Next == true
        end)
        if not Value then
            LegacyDisconnectAll(self)
        end
        if Properties.Function then
            Run(function()
                Properties.Function(self.Enabled)
            end)
        end
        LegacyTouch()
    end
    function Module:SetExpanded(State)
        self.Expanded = State == true
        if self.Expanded then
            for _, Option in ipairs(self.Options) do
                if Option.Mount then
                    Option:Mount()
                end
            end
        end
        if self.Children then
            self.Children.Visible = self.Expanded
        end
    end
    function Module:SetFavorite(State)
        local Order = typeof(State) == "number" and State or nil
        self.Favorited = State and true or false
        self.FavoriteIndex = self.Favorited and (Order or (cakeware.FavoriteCount + 1)) or nil
        if self.FavoriteIndex then
            cakeware.FavoriteCount = math.max(cakeware.FavoriteCount, self.FavoriteIndex)
        end
        LegacyTouch()
    end
    function Module:SetHighlight(Order)
        self.Highlighted = Order ~= nil
        self.HighlightOrder = Order and (-1000 + Order * 2) or nil
    end
    function Module:SetVisible(Value, IsLoad)
        self.Visible = Value ~= false
        if self.Object then
            self.Object.Visible = self.Visible or not IsLoad
        end
        if self.Category and self.Category.UpdateHidden then
            self.Category:UpdateHidden()
        end
        LegacyTouch()
    end
    function Module:Color(Hue, Sat, Value, IsRainbow)
        if self.Bind then
            self.Bind:SetColor(Color3.fromHSV(Hue, Sat, Value))
        end
        for _, Option in ipairs(self.Options) do
            if Option.Color then
                Option:Color(Hue, Sat, Value, IsRainbow)
            end
        end
    end
    function Module:Select()
    end
    function Module:AddOption(Control)
        if Control and Control.Name and self.Options[Control.Name] ~= Control then
            return LegacyRegister(self, Control, Control.Properties or {})
        end
        return Control
    end
    function Module:Save(Data)
        return LegacyModuleSave(self, Data)
    end
    function Module:Load(Data)
        LegacyModuleLoad(self, Data)
    end
    function Module:Destroy()
        if self.Bind then
            self.Bind:Destroy()
        end
        for _, Option in ipairs(self.Options) do
            if Option.Type == "Bind" and Option.Destroy then
                Option:Destroy()
            end
        end
        LegacyDisconnectAll(self)
        if self.Object and self.Object.Destroy then
            self.Object:Destroy()
        end
        if self.Children and self.Children.Destroy then
            self.Children:Destroy()
        end
        cakeware.Modules[self.Name] = nil
        self.Category.Modules[self.Name] = nil
    end

    LegacyInstallOptionMethods(Module, self.Name, Name)

    -- Every module owns a bind from construction time. It is intentionally not
    -- added to Options: legacy code saves it as Module.Bind, separately from the
    -- module's ordinary options.
    local Bind = LegacyCreateOption(Module, "Bind", {Module = true, Name = "Bind", Default = {}}, self.Name, Name)
    Module.Bind = Bind
    Bind.Triggered:Connect(function(IsDown)
        if Bind.Hold then
            if Module.Enabled ~= (IsDown == true) then
                Module:Toggle()
            end
        else
            Module:Toggle()
        end
    end)

    table.insert(self.Modules, Module)
    self.Modules[Name] = Module
    cakeware.Modules[Name] = Module
    if self.Update and self.Update.Event then
        self.Update.Event:Fire()
    end
    if Module.Enabled then
        LegacyInitial(Module, true)
    end
    return Module
end

local function LegacyCategorySave(Category, Data)
    Data = Data or {}
    Data[Category.Name] = {
        Enabled = Category.Enabled == true,
        Expanded = Category.Expanded == true,
        Options = cakeware:SaveOptions(Category),
        -- Profile entries are objects with bind/UI references, not plain list
        -- values.  Category:Save replaces this with the serializable {Name,
        -- Bind} projection below; cloning the objects here would walk the GUI.
        List = Category.Properties and Category.Properties.Profiles and {} or LegacyClone(Category.List),
        ListEnabled = LegacyClone(Category.ListEnabled),
    }
    return Data
end

local function LegacyCategoryLoad(Category, Data)
    Data = LegacyData(Data)
    cakeware:LoadOptions(Category, Data.Options)
    if Data.List then
        Category.List = LegacyClone(Data.List)
        Category.ListEnabled = LegacyClone(Data.ListEnabled or {})
        if Category.ChangeValue then
            Category:ChangeValue(nil, true)
        end
    end
    if Data.Expanded ~= nil then
        Category.Expanded = Data.Expanded == true
    end
end

function CategoryMethods:Expand()
    self.Expanded = not self.Expanded
    if self.Object then
        self.Object.Visible = self.Expanded or self.Standalone == true
    end
    LegacyTouch()
end
function CategoryMethods:ShowSettings(State)
    self.SettingsVisible = if State ~= nil then State == true else not self.SettingsVisible
end
function CategoryMethods:Select(Name)
    self.Active = Name or "Search"
    if self == cakeware.Categories.Main then
        cakeware.MainActive = self.Active
    end
end
function CategoryMethods:OpenSettings(Name)
    self.Active = "Settings"
    self.SettingsPane = Name
    if Name and self.Settings and self.Settings[Name] then
        self.Settings[Name].Visible = true
    end
end
function CategoryMethods:SetStandalone(State)
    self.Standalone = State == true
    self.StandaloneSet = self.StandaloneSet or State == true
    if self.Object then
        self.Object.Visible = self.Standalone
    end
    LegacyTouch()
end
function CategoryMethods:MirrorModule(Module)
    return Module.Object
end
function CategoryMethods:UpdateHidden()
end
function CategoryMethods:UpdateEmpty()
end
function CategoryMethods:MarkTheme(Theme)
    cakeware.GUIColor.Theme = Theme
end
function CategoryMethods:FinishEditing()
    cakeware.EditGUI = false
end
function CategoryMethods:CreateImageToggle(Properties)
    Properties = Properties or {}
    -- ImageToggle has the same state/callback contract as Toggle. BasedHub's
    -- toggle row is the compatible visible representation; the overlay itself
    -- remains the object features parent their windows to.
    return LegacyCreateOption(self, "Toggle", Properties, self.Name, self.Name)
end

function CategoryMethods:CreateGUIButton(Properties)
    Properties = Properties or {}
    local Button = LegacyCreateOption(self, "Button", Properties, self.Name, self.Name)
    Button.Enabled = false
    Button.Window = Properties.Window
    function Button:Toggle()
        self.Enabled = not self.Enabled
        if self.Window then
            self.Window.Visible = self.Enabled
        elseif self.Properties.Name and Window.pages[self.Properties.Name] then
            Window.go(self.Properties.Name, self.Enabled)
        end
        return self.Enabled
    end
    return Button
end
function CategoryMethods:CreateOverlayBar()
    self.OverlayBar = self.OverlayBar or LegacyMakeObject(self, "OverlayBar")
    return self.OverlayBar
end
function CategoryMethods:Open(Name)
    self.Opened = true
    if Name then
        self:Select(Name)
    end
end
function CategoryMethods:Close()
    self.Opened = false
end
function CategoryMethods:Save(Data)
    return LegacyCategorySave(self, Data)
end
function CategoryMethods:Load(Data)
    LegacyCategoryLoad(self, Data)
end
function CategoryMethods:Destroy()
    LegacyDisconnectAll(self)
    if self.Object and self.Object.Destroy then
        self.Object:Destroy()
    end
end

local function NewCategory(Name, Properties)
    local Category = setmetatable({
        Buttons = {},
        Modules = {},
        Name = Name,
        Options = {},
        OptionSpecs = {},
        Properties = Properties or {},
        Type = "Category",
        Update = {Event = LegacySignal()},
        Expanded = false,
        Visible = true,
    }, CategoryMethods)
    Category.Children = LegacyMakeObject(Category, Name)
    Category.Object = LegacyMakeObject(Category, `{Name}Window`)
    LegacyInstallCleanup(Category)
    LegacyInstallOptionMethods(Category, Name, Name)
    function Category:SignalUpdate()
        self.Update.Event:Fire()
    end
    cakeware.Categories[Name] = Category
    EnsurePage(Name)
    return Category
end

function cakeware:CreateCategory(Properties)
    Properties = Properties or {}
    local Name = Properties.Name or "Category"
    return cakeware.Categories[Name] or NewCategory(Name, Properties)
end

local function LegacyListSnapshot(List)
    return {List = LegacyClone(List.List), ListEnabled = LegacyClone(List.ListEnabled)}
end

local function NewCategoryList(Name, Properties)
    Properties = Properties or {}
    local Category = NewCategory(Name, Properties)
    Category.Type = "CategoryList"
    Category.List = LegacyClone(Properties.Default or {})
    Category.ListEnabled = LegacyClone(Properties.DefaultEnabled or Properties.Default or {})
    Category.Objects = {}
    Category.Window = {Visible = false}
    Category.Color = Category.Color or Properties.Color
    local StateId, UiId = NextId(Name .. "_list_state"), NextId(Name .. "_list_enabled")
    local function ApplyState(State)
        State = type(State) == "table" and State or {}
        Category.List = LegacyClone(State.List or Properties.Default or {})
        Category.ListEnabled = LegacyClone(State.ListEnabled or Properties.DefaultEnabled or Properties.Default or {})
    end
    ApplyState(Config.define(StateId, LegacyListSnapshot(Category)))
    Config.define(UiId, LegacyClone(Category.ListEnabled))
    local function Changed()
        if Category.Update and Category.Update.Event then
            Category.Update.Event:Fire()
        end
        if Category.ColorUpdate and Category.ColorUpdate.Event then
            Category.ColorUpdate:Fire(Category.Hue, Category.Sat, Category.Value)
        end
        if Properties.Function then
            Run(function()
                Properties.Function()
            end)
        end
    end
    Config.on(StateId, function(State)
        if Category._syncing then
            return
        end
        ApplyState(State)
        LegacyWrite(Category, UiId, LegacyClone(Category.ListEnabled))
        Changed()
    end)
    Config.on(UiId, function(Value)
        if Category._syncing then
            return
        end
        Category.ListEnabled = LegacyClone(type(Value) == "table" and Value or {})
        LegacyWrite(Category, StateId, LegacyListSnapshot(Category))
        Changed()
    end)

    function Category:GetValue(Value)
        for Index, Entry in ipairs(self.List) do
            if Properties.Profiles and type(Entry) == "table" and Entry.Name == Value then
                return Index, Entry
            elseif not Properties.Profiles and Entry == Value then
                return Index, Entry
            end
        end
    end
    function Category:CreateProfile(Value, Data)
        if not Value or Value == "" then
            return nil
        end
        local Profile = {
            Name = Value,
            Options = {},
            OptionSpecs = {},
            Children = LegacyMakeObject(self, Value),
            Type = "Profile",
            PageName = self.Name,
            CardName = Value,
        }
        LegacyInstallCleanup(Profile)
        local Bind = LegacyCreateOption(Profile, "Bind", {Module = true, Name = "Bind", NoRow = true, Default = {}}, self.Name, self.Name)
        Profile.Bind = Bind
        Bind.Triggered:Connect(function(IsPressed)
            if IsPressed and cakeware.Profile ~= Value then
                cakeware:Save(Value)
                cakeware:Load(true)
                self:ChangeValue()
            end
        end)
        if Data then
            Bind:Load(Data)
        end
        table.insert(self.List, Profile)
        return Profile
    end
    function Category:ChangeValue(Value, SkipGUI)
        if Properties.Profiles then
            if Value then
                local Index, Profile = self:GetValue(Value)
                if Index then
                    if Value ~= "default" then
                        if Profile.Bind then
                            Profile.Bind:Destroy()
                        end
                        table.remove(self.List, Index)
                    end
                else
                    self:CreateProfile(Value)
                end
            end
        elseif Value ~= nil and Value ~= "" then
            if LegacyContains(self.List, Value) then
                LegacyRemove(self.List, Value)
                LegacyRemove(self.ListEnabled, Value)
            else
                table.insert(self.List, Value)
                table.insert(self.ListEnabled, Value)
            end
        end
        LegacyWrite(self, StateId, LegacyListSnapshot(self))
        LegacyWrite(self, UiId, LegacyClone(self.ListEnabled))
        Changed()
        if not SkipGUI then
            LegacyTouch()
        end
    end
    function Category:Save(Data)
        Data = LegacyCategorySave(self, Data)
        if Properties.Profiles then
            local Profiles = {}
            for _, Profile in ipairs(self.List) do
                if type(Profile) == "table" then
                    local Entry = {Name = Profile.Name}
                    if Profile.Bind then
                        Profile.Bind:Save(Entry)
                    end
                    table.insert(Profiles, Entry)
                end
            end
            Data[self.Name].List = Profiles
        end
        return Data
    end
    function Category:Load(Data)
        Data = LegacyData(Data)
        cakeware:LoadOptions(self, Data.Options)
        if Properties.Profiles then
            for _, Entry in ipairs(Data.List or {}) do
                if type(Entry) == "table" and not self:GetValue(Entry.Name) then
                    self:CreateProfile(Entry.Name, Entry.Bind)
                end
            end
            self:ChangeValue(nil, true)
        elseif Data.List then
            self.List = LegacyClone(Data.List)
            self.ListEnabled = LegacyClone(Data.ListEnabled or {})
            self:ChangeValue(nil, true)
        end
        if Data.Expanded ~= nil then
            self.Expanded = Data.Expanded == true
        end
    end
    function Category:Color(Hue, Sat, Value, IsRainbow)
        self.Hue, self.Sat, self.Value = Hue, Sat, Value
        for _, Option in ipairs(self.Options) do
            if Option.Color then
                Option:Color(Hue, Sat, Value, IsRainbow)
            end
        end
        if self.ColorUpdate and self.ColorUpdate.Event then
            self.ColorUpdate:Fire(Hue, Sat, Value)
        end
    end
    if Properties.Profiles then
        if not Category:GetValue("default") then
            Category:CreateProfile("default")
        end
    end
    return Category
end

function cakeware:CreateCategoryList(Properties)
    Properties = Properties or {}
    local Name = Properties.Name or "CategoryList"
    return cakeware.Categories[Name] or NewCategoryList(Name, Properties)
end

local function NewSettingsContainer()
    local Settings = {
        Name = "Settings",
        Options = {},
        Type = "Settings",
    }
    Settings.Object = LegacyMakeObject(Settings, "Settings")
    LegacyInstallCleanup(Settings)
    function Settings:CreateSettingsPane(Properties)
        Properties = Properties or {}
        local Name = Properties.Name or "Pane"
        local Pane = {
            Name = Name,
            Options = {},
            OptionSpecs = {},
            PageName = "Settings",
            CardName = Name,
            Properties = Properties,
            Type = "SettingsPane",
            Visible = false,
        }
        Pane.Children = LegacyMakeObject(Pane, Name)
        Pane.Object = LegacyMakeObject(Pane, `{Name}Pane`)
        LegacyInstallCleanup(Pane)
        LegacyInstallOptionMethods(Pane, "Settings", Name)
        function Pane:Save(Data)
            return LegacyCategorySave(self, Data)
        end
        function Pane:Load(Data)
            LegacyCategoryLoad(self, Data)
        end
        table.insert(self, Pane)
        self[Name] = Pane
        cakeware.Settings[Name] = Pane
        OnRow("Settings", Name, Properties.Tooltip, function(Section)
            Section:note({text = Name, tone = "sub"})
        end)
        return Pane
    end
    return Settings
end

local function LegacyInitializeShell()
    if cakeware._legacyShellInitialized then
        return
    end
    cakeware._legacyShellInitialized = true

    local Friends = cakeware.Categories.Friends
    if Friends and Friends.Type == "CategoryList" then
        Friends.Update = LegacySignal()
        Friends.ColorUpdate = LegacySignal()
        Friends:CreateToggle({Name = "Recolor visuals", Default = true})
        Friends:CreateColorSlider({Name = "Friends color"})
        Friends:CreateToggle({Name = "Use friends", Default = true})
    end
    local Targets = cakeware.Categories.Targets
    if Targets and Targets.Type == "CategoryList" then
        Targets.Update = LegacySignal()
        Targets:CreateToggle({Name = "Use targets", Default = true})
    end

    local Main = cakeware.Categories.Main
    if not Main then
        return
    end
    local Settings = NewSettingsContainer()
    cakeware.Settings = Settings
    Settings.Settings = Settings
    Main.Settings = Settings
    Main.Object = Main.Object or LegacyMakeObject(Main, "MainWindow")

    local General = Settings:CreateSettingsPane({Name = "General"})
    cakeware.MultiKeybind = General:CreateToggle({Name = "Enable Multi-Keybinding"})
    cakeware.OptionKeybinds = General:CreateToggle({Name = "Option keybinds", Default = true})
    General:CreateButton({Name = "Uninject", Function = function()
        cakeware:Uninject()
    end})
    General:CreateButton({Name = "Reload", Function = function()
        cakeware:LoadGUI()
    end})

    local Modules = Settings:CreateSettingsPane({Name = "Modules"})
    cakeware.TeamsByServer = Modules:CreateToggle({Name = "Teams by server"})
    cakeware.UseTeamColor = Modules:CreateToggle({Name = "Use team color"})
    -- These are aliases, not copies: both old read paths and the BasedHub rows
    -- must observe the same Enabled/Value fields.
    Main.Options = Modules.Options

    local GuiPane = Settings:CreateSettingsPane({Name = "GUI"})
    cakeware.Blur = GuiPane:CreateToggle({Name = "Blur", Default = true})
    cakeware.BlurIntensity = GuiPane:CreateSlider({Name = "Blur intensity", Min = 0, Max = 100, Default = 38})
    cakeware.HUDBlur = GuiPane:CreateToggle({Name = "HUD blur"})
    cakeware.Scale = GuiPane:CreateToggle({Name = "Scale GUI"})
    cakeware.MaxSize = GuiPane:CreateSlider({Name = "Maximum GUI scale", Min = 1, Max = 3, Default = 2})
    cakeware.RainbowSpeed = GuiPane:CreateSlider({Name = "Rainbow speed", Min = 1, Max = 100, Default = 20})
    cakeware.RainbowUpdateSpeed = GuiPane:CreateSlider({Name = "Rainbow update speed", Min = 1, Max = 100, Default = 20})
    cakeware.RainbowMode = GuiPane:CreateDropdown({Name = "Rainbow mode", List = {"Smooth", "Retro"}, Default = "Smooth"})
    cakeware.GUIColor = GuiPane:CreateColorSlider({Name = "GUI color", Type = "GUISlider"})
    cakeware.GUIColor.Type = "GUISlider"
    cakeware.GUIView = cakeware.GUIColor
    cakeware.GUIBind = GuiPane:CreateBind({Name = "GUI bind", Default = {"RightShift"}, NoRemove = true})

    local Notifications = Settings:CreateSettingsPane({Name = "Notifications"})
    cakeware.Notifications = Notifications:CreateToggle({Name = "Notifications", Default = true})
    cakeware.ToggleNotifications = Notifications:CreateToggle({Name = "Toggle notifications", Default = true})
    cakeware.SettingToggleNotifications = Notifications:CreateToggle({Name = "Setting notifications", Default = true})
end

for _, Name in {
    "Main",
    "Combat",
    "Blatant",
    "Utility",
    "Render",
    "World",
    "Kits",
    "Inventory",
    "Friends",
    "Targets",
    "Minigames",
    "Profiles",
    "Favorites",
    "Assistant",
    "Character",
    "Movement",
    "Configs",
    "Teams",
    "Settings",
    "Overlays",
} do
    if Name == "Friends" or Name == "Targets" or Name == "Profiles" then
        NewCategoryList(Name, {Name = Name, Profiles = Name == "Profiles"})
    else
        NewCategory(Name, { Name = Name })
    end
end
cakeware.Legit = NewCategory("Legit", { Name = "Legit" })

-- ---------------------------------------------------------------------------
-- shell, open key, save/load
-- ---------------------------------------------------------------------------
cakeware.GUIBind = { Keys = { "RightShift" } }
cakeware.ClickGuiOpen = false
cakeware.GUIColor = cakeware.GUIColor

function cakeware:QueueSave()
    if self._uninjecting then
        return
    end
    Config.touch("app.dirty")
    self.NeedsSave = true
end

-- Save the currently active profile.  The optional argument is the profile the
-- following Load should select (the profile-menu call pattern is Save(name),
-- Load(true)); the current state is flushed to the old profile before the
-- selection changes.
-- ---------------------------------------------------------------------------
-- Profile compatibility
--
-- BasedHub owns the live option flags.  The original menu also wrote one JSON
-- file per profile (and a small GUI file), and feature code still uses that
-- Save(name) / Load(true) protocol.  Write both representations: BasedHub gets
-- the live flags, while the legacy files preserve module/category state and let
-- older profiles keep loading.  A profile which already exists is loaded, not
-- overwritten by Save(name); a new name receives the current state first.
-- ---------------------------------------------------------------------------
local LegacyHttp = B.S and B.S.HttpService or game:GetService("HttpService")

local function LegacyProfileName(Name)
    Name = tostring(Name or "default"):gsub("[^%w_%-]", "")
    if Name == "" then return "default" end
    return Name
end

local function LegacyMainPath(Name)
    return `{Directory}/profiles/{LegacyProfileName(Name)}{cakeware.Place}.txt`
end

local function LegacyGuiPath()
    return `{Directory}/profiles/{game.GameId}.gui.txt`
end

local function LegacyReadJson(Path)
    if type(readfile) ~= "function" then return nil end
    local Ok, Present = pcall(isfile, Path)
    if not Ok or not Present then return nil end
    local ReadOk, Text = pcall(readfile, Path)
    if not ReadOk or type(Text) ~= "string" or Text == "" then return nil end
    local DecodeOk, Value = pcall(LegacyHttp.JSONDecode, LegacyHttp, Text)
    return DecodeOk and type(Value) == "table" and Value or nil
end

local function LegacyWriteJson(Path, Value)
    if type(writefile) ~= "function" then return false end
    local EncodeOk, Text = pcall(LegacyHttp.JSONEncode, LegacyHttp, Value)
    if not EncodeOk or type(Text) ~= "string" then return false end
    pcall(function()
        if type(makefolder) == "function" then makefolder(`{Directory}/profiles`) end
    end)
    local WriteOk = pcall(writefile, Path, Text)
    return WriteOk
end

local function LegacyProfileExists(Name)
    Name = LegacyProfileName(Name)
    if LegacyReadJson(LegacyMainPath(Name)) then return true end
    local Ok, Present = pcall(B.fs.exists, B.fs.path(`config/{Name}.json`))
    return Ok and Present == true
end

local function LegacyEachModule(Callback)
    local Seen = {}
    local function Visit(Module)
        if Module and not Seen[Module] then
            Seen[Module] = true
            Callback(Module)
        end
    end
    for _, Module in pairs(cakeware.Modules or {}) do Visit(Module) end
    for _, Category in pairs(cakeware.Categories or {}) do
        for _, Module in pairs(Category.Modules or {}) do Visit(Module) end
    end
    for _, Module in pairs(cakeware.Legit and cakeware.Legit.Modules or {}) do Visit(Module) end
end

local function LegacyCollect()
    local MainData = {Modules = {}, Categories = {}, Legit = {}, v = 1}
    local GuiData = {Categories = {}, Profile = cakeware.Profile or "default", v = 1}
    for _, Category in pairs(cakeware.Categories or {}) do
        if Category.Type == "Overlay" then
            pcall(Category.Save, Category, MainData.Categories)
        else
            pcall(Category.Save, Category, GuiData.Categories)
        end
    end
    LegacyEachModule(function(Module)
        pcall(Module.Save, Module, MainData.Modules)
    end)
    for _, Module in pairs(cakeware.Legit and cakeware.Legit.Modules or {}) do
        pcall(Module.Save, Module, MainData.Legit)
    end
    return GuiData, MainData
end

local function LegacyMarkDirty()
    -- Config.set skips equal primitive values, so an explicit Save must mark
    -- every known flag rather than relying on the last user edit.
    for Id in pairs(Config.defaults or {}) do
        pcall(Config.touch, Id)
    end
    pcall(Config.touch, "app.dirty")
end

local function LegacyWriteProfile(Destination, Selected)
    local GuiData, MainData = LegacyCollect()
    GuiData.Profile = LegacyProfileName(Selected)
    local MainOk = LegacyWriteJson(LegacyMainPath(Destination), MainData)
    local GuiOk = LegacyWriteJson(LegacyGuiPath(), GuiData)
    return MainOk and GuiOk
end

local function LegacyApply(MainData, GuiData, SkipGui)
    if not SkipGui and GuiData and type(GuiData.Categories) == "table" then
        for Name, Data in pairs(GuiData.Categories) do
            local Category = cakeware.Categories[Name]
            if Category and type(Category.Load) == "function" then
                pcall(Category.Load, Category, Data)
            end
        end
    end
    if not MainData then return end
    for Name, Data in pairs(MainData.Modules or {}) do
        local Module = cakeware.Modules[Name]
        if Module and type(Module.Load) == "function" then
            pcall(Module.Load, Module, Data)
        end
    end
    for Name, Data in pairs(MainData.Legit or {}) do
        local Module = cakeware.Legit and cakeware.Legit.Modules and cakeware.Legit.Modules[Name]
        if Module and type(Module.Load) == "function" then
            pcall(Module.Load, Module, Data)
        end
    end
    for Name, Data in pairs(MainData.Categories or {}) do
        local Category = cakeware.Categories[Name]
        if Category and type(Category.Load) == "function" then
            pcall(Category.Load, Category, Data)
        end
    end
end

function cakeware:Save(NewProfile: string?)
    local Previous = LegacyProfileName(self.Profile or Config.profile or "default")
    local Target = LegacyProfileName(NewProfile or Previous)
    local TargetExists = Target ~= Previous and LegacyProfileExists(Target)
    -- Switching to an existing profile must not destroy it with the outgoing
    -- state.  For a new profile, Save(name) is the snapshot-then-select operation
    -- used by the assistant and the profile menu.
    local Destination = TargetExists and Previous or Target
    local Ok, Error = pcall(function()
        Config.profile = Destination
        LegacyMarkDirty()
        Config.save()
        Config.flush()
        LegacyWriteProfile(Destination, Target)
    end)
    self.Profile = Target
    Config.profile = Target
    self.NeedsSave = false
    if not Ok then
        warn(`[cakeware] could not save profile {Destination}: {Error}`)
        return false, Error
    end
    return true
end

function cakeware:Load(SkipGui: boolean?, Profile: string?)
    local GuiData = LegacyReadJson(LegacyGuiPath())
    local Target = Profile or self._pendingProfile
        or (GuiData and GuiData.Profile)
        or self.Profile or Config.profile or "default"
    Target = LegacyProfileName(Target)
    self._pendingProfile = nil
    self.Profile = Target
    local MainData = LegacyReadJson(LegacyMainPath(Target))
    local Ok, Error = pcall(function()
        -- Load the hub bucket first so its stored profile and defaults are in
        -- sync.  Legacy data, when present, is then applied as the final word.
        Config.load(Target, true)
        if MainData then
            LegacyApply(MainData, GuiData, SkipGui)
        elseif not SkipGui and GuiData then
            LegacyApply(nil, GuiData, SkipGui)
        end
    end)
    self.Loaded = true
    if not SkipGui then
        self:LoadGUI()
    end
    if not Ok then
        warn(`[cakeware] could not load profile {Target}: {Error}`)
    end
    return Ok, Error
end

function cakeware:Uninject()
    if self._uninjecting then
        return
    end
    self._uninjecting = true
    self:Save()
    self.Loaded = false

    -- Disable features before tearing down their owning GUI.  QueueSave is
    -- suppressed by _uninjecting, so this cleanup does not overwrite the profile
    -- that was just saved with the enabled state.
    for _, Module in pairs(self.Modules or {}) do
        if Module and Module.Enabled and type(Module.SetEnabled) == "function" then
            pcall(Module.SetEnabled, Module, false)
        end
    end

    local Connections = self.Connections or {}
    self.Connections = {}
    for Index = #Connections, 1, -1 do
        Clean(Connections[Index])
    end

    pcall(function()
        Window.show(false)
    end)
    pcall(function()
        if B.unload then
            B.unload()
        end
    end)
    if self.gui and self.gui.Destroy then
        pcall(function()
            self.gui:Destroy()
        end)
    end
    self.GUIBound = false
    self.ClickGuiOpen = false
    if shared.cakeware == self then
        shared.cakeware = nil
        shared.cakewarereload = nil
        shared.CakewareIndependent = nil
    end
    self._uninjecting = nil
end

function cakeware:Remove(Name: string?)
    if Name == nil then
        return self:Uninject()
    end
    local Module = self.Modules and self.Modules[Name]
    if not Module then
        for _, Category in pairs(self.Categories or {}) do
            if Category.Modules and Category.Modules[Name] then
                Module = Category.Modules[Name]
                break
            end
        end
    end
    if Module then
        if Module.Enabled and type(Module.SetEnabled) == "function" then
            pcall(Module.SetEnabled, Module, false)
        end
        if type(Module.Destroy) == "function" then
            pcall(Module.Destroy, Module)
        end
        if self.Modules then
            self.Modules[Name] = nil
        end
        return
    end
    local Category = self.Categories and self.Categories[Name]
    if Category then
        if type(Category.Destroy) == "function" then
            pcall(Category.Destroy, Category)
        end
        self.Categories[Name] = nil
    end
end

cakeware.Report = Report

function cakeware:LoadGUI()
    Config.define("app.scale", 100)

    if not Window.built then
        local Ok, Error = pcall(Window.build)
        if not Ok then
            Report(`the menu could not be built: {Error}`)
            return
        end
    end

    if not cakeware.GUIBound then
        cakeware.GUIBound = true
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
    end

    pcall(function()
        if not Window.open then
            Window.show(true, true)
        end
    end)
    cakeware.ClickGuiOpen = Window.open == true
end

-- overlays were free-floating windows in the old menu; here they are modules in their
-- own tab, so CreateToggle/Slider/... on them still work and their flags still save
function cakeware:CreateOverlay(Properties: any)
    Properties = Properties or {}
    local Name = Properties.Name or "Overlay"
    local Overlay = cakeware.Categories.Overlays:CreateModule({
        Default = Properties.Default,
        Function = Properties.Function,
        Name = Name,
        Tooltip = Properties.Tooltip,
    })
    Overlay.IsOverlay = true
    Overlay.Type = "Overlay"
    -- Older features use Overlay.Button as the enable switch. It is the same
    -- stateful control, not a second flag that can get out of sync.
    Overlay.Button = Overlay
    Overlay.Pinned = false
    Overlay.Visible = Overlay.Enabled == true

    local OverlayWindow = LegacyMakeObject(Overlay, `{Name}Overlay`)
    OverlayWindow.Position = Properties.Position or UDim2.new()
    OverlayWindow.Parent = cakeware.gui and cakeware.gui.ScaledGui or nil
    if Overlay.Children then
        Overlay.Children.Parent = OverlayWindow
    end
    Overlay.Window = OverlayWindow
    OverlayWindow.Visible = Overlay.Visible

    local function UpdateOverlay()
        if Overlay.Window then
            Overlay.Window.Visible = Overlay.Enabled == true and (cakeware.ClickGuiOpen == true or Overlay.Pinned == true)
        end
    end
    Overlay.Update = UpdateOverlay
    Config.on(Overlay.EnabledId, function(Value)
        Overlay.Visible = Value == true
        UpdateOverlay()
    end)

    function Overlay:Pin()
        self.Pinned = not self.Pinned
        UpdateOverlay()
        cakeware:QueueSave()
    end
    function Overlay:Expand()
        self.Expanded = not self.Expanded
        if self.Children then
            self.Children.Visible = self.Expanded
        end
    end
    function Overlay:SetVisible(Value: boolean)
        self.Visible = Value == true
        if self.Window then
            self.Window.Visible = self.Visible
        end
    end
    function Overlay:Remove()
        cakeware.Overlays[self] = nil
        self:SetEnabled(false)
        self.Visible = false
        if self.Window then
            self.Window.Visible = false
        end
    end
    UpdateOverlay()
    cakeware.Overlays[Overlay] = true
    return Overlay
end

cakeware.SearchBar = { Query = "", Visible = { Visible = false } }
cakeware.Notifications = {}
cakeware.Connections = cakeware.Connections or {}
cakeware.BlurEffects = { Blur = { Size = 24, Enabled = false } }
cakeware.guiscale = { Value = 1, Scale = 1 }
cakeware.MovementOwner = nil
cakeware.Libraries = cakeware.Libraries or {}
-- Save/Load/YieldBuild are finished by libraries/runtime.lua

local function RunPremium(Source: string)
    local Chunk = loadstring(Source, "premium")
    if not Chunk then
        return
    end
    return Chunk(License)
end

-- runtime.lua still exports the old deferred-option entry point.  Its old
-- Components table belonged to the deleted GUI, so route that entry point through
-- the adapter instead of allowing its mount proxy to index nil.  The adapter's
-- own controls already provide the deferred state and lazy row mounting.
if cakeware.Libraries then
    cakeware.Libraries.deferredoption = function(Kind, Props, Children, API, Order, Constructor)
        API = API or {}
        local PageName = API.PageName or API.Name or "Options"
        local CardName = API.CardName or API.Name or PageName
        return LegacyCreateOption(API, Kind or "Toggle", Props or {}, PageName, CardName)
    end
end

LegacyInitializeShell()

-- BedWars' target card and several universal features use the old overlay name.
-- Keep it as an alias of the overlay module, not a second independent control.
Run(function()
    local TargetInfo = cakeware.Libraries and cakeware.Libraries.targetinfo
    if not TargetInfo or cakeware.Categories["Target Info"] then
        return
    end
    local Overlay = cakeware:CreateOverlay({
        Name = "Target Info",
        Position = UDim2.fromOffset(12, 14),
        Function = function(Callback)
            if Callback and RunService.RenderStepped then
                Overlay:Clean(RunService.RenderStepped:Connect(function()
                    TargetInfo:Update()
                end))
            end
        end,
    })
    -- init.lua counts Modules on every Categories entry; overlays are modules.
    Overlay.Modules = Overlay.Modules or {}
    cakeware.Categories["Target Info"] = Overlay
    TargetInfo.Object = Overlay.Children
end)

return cakeware, RunPremium
