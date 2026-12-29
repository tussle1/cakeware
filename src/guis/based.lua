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

local CategoryMethods = {}
CategoryMethods.__index = CategoryMethods

function CategoryMethods:CreateModule(Properties: any)
    local Module = {
        Category = self,
        Enabled = false,
        Index = #self.Modules + 1,
        Name = Properties.Name or "Module",
        Options = {},
        Properties = Properties,
    }

    -- feature files treat Module.Children as the frame their own ESP rows live in
    local Children = Instance.new("Frame")
    Children.Name = Module.Name
    Children.BackgroundTransparency = 1
    Children.Size = UDim2.fromScale(1, 1)
    Children.Parent = cakeware.gui and cakeware.gui.ScaledGui or nil
    Module.Children = Children

    local EnabledId = NextId(Module.Name .. "_enabled")
    Config.define(EnabledId, Properties.Default == true)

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
        -- the row's gui object only exists once the page opens; feature files read
        -- .Object early (adding children, setting Visible), so hand them a stand-in
        local Stand = Instance.new("Frame")
        Stand.Name = Properties2.Name or Kind
        Stand.BackgroundTransparency = 1
        Stand.Size = UDim2.fromOffset(0, 0)
        Stand.Parent = Module.Children

        local Control = {
            Enabled = false,
            Hue = 0.5,
            ListEnabled = Properties2.Default or {},
            Name = Properties2.Name or Kind,
            Object = Stand,
            Properties = Properties2,
            Sat = 0.3,
            Value = Properties2.Default,
        }

        local Function2 = Properties2.Function
        if Properties2.Default ~= nil then
            Config.define(id, Properties2.Default)
        end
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
        end, Properties2.Default ~= nil)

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
                options = Properties2.List or {},
                placeholder = Properties2.Placeholder,
                run = function(Value: any)
                    Config.set(id, Value)
                end,
            }
            local Method = Section[Kind]
            if Method then
                Control.Control = Method(Section, Spec)
            end
        end)

        return Module:AddOption(Control)
    end

    function Module:CreateToggle(Properties2: any) return Row("toggle", Properties2) end
    function Module:CreateSlider(Properties2: any) return Row("slider", Properties2) end
    function Module:CreateDropdown(Properties2: any) return Row("dropdown", Properties2) end
    function Module:CreateTwoSlider(Properties2: any)
        local Control = {
            Max = Properties2.DefaultMax or Properties2.Max or 1,
            Min = Properties2.DefaultMin or Properties2.Min or 0,
            Name = Properties2.Name or "range",
            Properties = Properties2,
        }

        local LowId = NextId(Module.Name .. "_" .. Control.Name .. "_min")
        local HighId = NextId(Module.Name .. "_" .. Control.Name .. "_max")
        Config.define(LowId, Control.Min)
        Config.define(HighId, Control.Max)
        Config.on(LowId, function(Value: any)
            Control.Min = Value
            if Properties2.Function then
                Run(function()
                    Properties2.Function(Control.Min, Control.Max, Control)
                end)
            end
        end, true)
        Config.on(HighId, function(Value: any)
            Control.Max = Value
            if Properties2.Function then
                Run(function()
                    Properties2.Function(Control.Min, Control.Max, Control)
                end)
            end
        end, true)

        function Control:GetRandomValue()
            local Low, High = math.min(self.Min, self.Max), math.max(self.Min, self.Max)
            if Low == High then
                return Low
            end
            return math.random() * (High - Low) + Low
        end
        function Control:SetValue(Low: number, High: number)
            Config.set(LowId, Low)
            Config.set(HighId, High)
        end

        OnRow(self.Name, Module.Name, nil, function(Section)
            Control.Object = Section:slider({
                id = LowId,
                label = `{Properties2.Name} min`,
                min = Properties2.Min,
                max = Properties2.Max,
                step = Properties2.Decimal or 1,
                default = Control.Min,
            })
            Section:slider({
                id = HighId,
                label = `{Properties2.Name} max`,
                min = Properties2.Min,
                max = Properties2.Max,
                step = Properties2.Decimal or 1,
                default = Control.Max,
            })
        end)

        return Module:AddOption(Control)
    end
    function Module:CreateFont(Properties2: any)
        local Faces = {
            "Gotham",
            "GothamMedium",
            "GothamBold",
            "SourceSans",
            "SourceSansBold",
            "Roboto",
            "RobotoBold",
            "Code",
            "Ubuntu",
            "Arial",
            "ArialBold",
        }
        local Control = Row("dropdown", {
            Name = Properties2.Name or "Font",
            Tooltip = Properties2.Tooltip,
            Default = Properties2.Blacklist or "Gotham",
            List = Faces,
            Function = function(Value: any, Self: any)
                local Face = Font.new(Value, Enum.FontWeight.Regular)
                Self.Font = Face
                if Properties2.Function then
                    Run(function()
                        Properties2.Function(Face)
                    end)
                end
            end,
        })
        Control.Font = Font.new(Control.Value or "Gotham", Enum.FontWeight.Regular)
        return Control
    end
    function Module:CreateBind(Properties2: any)
        local Control = { Name = Properties2.Name or "Bind", Triggered = NewSignal(), Properties = Properties2 }
        Control.Object = Instance.new("Frame")
        Control.Object.Parent = self.Children
        OnRow(self.Name, Module.Name, nil, function(Section)
            Control.Object = Section:keybind({
                id = NextId(Module.Name .. "_" .. Control.Name .. "_bind"),
                label = Properties2.Name,
                note = Properties2.Tooltip,
                default = Properties2.Default or "None",
            })
        end)
        return Module:AddOption(Control)
    end
    function Module:CreateStat(Properties2: any)
        return Row("toggle", {
            Name = Properties2.Name,
            Tooltip = Properties2.Tooltip,
            Default = Properties2.Default,
            Function = Properties2.Function,
        })
    end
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
        Control.Object = Instance.new("Frame")
        Control.Object.Parent = self.Children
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

    for _, Method in {
        "CreateToggle", "CreateSlider", "CreateDropdown", "CreateTwoSlider", "CreateTextBox",
        "CreateTextList", "CreateColorSlider", "CreateButton", "CreateDivider", "CreateTargets",
        "CreateFont", "CreateBind", "CreateStat",
    } do
        local Raw = Module[Method]
        Module[Method] = function(Self: any, OptionProperties: any)
            local Ok, Result = pcall(Raw, Self, OptionProperties)
            if Ok then
                return Result
            end
            warn(`[cakeware] {Self.Name} {Method} failed: {Result}`)
            return DummyControl(OptionProperties)
        end
    end

    table.insert(self.Modules, Module)
    cakeware.Modules[Module.Name] = Module
    if self.Update then
        self.Update.Event:Fire()
    end
    return Module
end

local RawCreateModule = CategoryMethods.CreateModule
function CategoryMethods:CreateModule(Properties: any)
    local Ok, Module = pcall(RawCreateModule, self, Properties)
    if Ok then
        return Module
    end
    warn(`[cakeware] {Properties and Properties.Name or "module"} could not be made: {Module}`)
    local Idle = {
        Category = self,
        Children = DummyObject(),
        Enabled = false,
        Name = Properties and Properties.Name or "module",
        Objects = nil,
        Options = {},
        Properties = Properties or {},
        Update = { Event = NewSignal() },
    }
    for _, Method in {
        "CreateToggle", "CreateSlider", "CreateDropdown", "CreateTwoSlider", "CreateTextBox",
        "CreateTextList", "CreateColorSlider", "CreateButton", "CreateDivider", "CreateTargets",
        "CreateFont", "CreateBind", "CreateStat",
    } do
        Idle[Method] = function(_, OptionProperties: any)
            return DummyControl(OptionProperties)
        end
    end
    function Idle:Toggle() end
    function Idle:SetEnabled() end
    function Idle:Clean(Connection: any)
        return Connection
    end
    function Idle:AddOption(Control: any)
        return Control
    end
    return Idle
end

local function NewCategory(Name: string, Properties: any)
    local Category = setmetatable({
        Buttons = {},
        Modules = {},
        Name = Name,
        Properties = Properties or {},
        Update = { Event = NewSignal() },
    }, CategoryMethods)
    function Category:SignalUpdate()
        self.Update.Event:Fire()
    end
    cakeware.Categories[Name] = Category
    EnsurePage(Name)
    return Category
end

function cakeware:CreateCategory(Properties: any)
    local Name = Properties.Name or "Category"
    return cakeware.Categories[Name] or NewCategory(Name, Properties)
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
    cakeware:LoadGUI()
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
    local Name = Properties.Name or "Overlay"
    local Overlay = cakeware.Categories.Overlays:CreateModule({
        Default = Properties.Default,
        Function = Properties.Function,
        Name = Name,
        Tooltip = Properties.Tooltip,
    })
    Overlay.IsOverlay = true
    Overlay.Visible = Properties.Default == true
    Overlay.Window = { Position = UDim2.new(), Visible = Overlay.Visible }

    function Overlay:SetVisible(Value: boolean)
        self.Visible = Value == true
        self.Window.Visible = self.Visible
        if self.Properties.Function then
            Run(function()
                self.Properties.Function(self.Visible)
            end)
        end
    end
    function Overlay:Remove()
        cakeware.Overlays[self] = nil
        self.Visible = false
        self.Window.Visible = false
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
-- Save/Load/YieldBuild are finished by libraries/runtime.lua

local function RunPremium(Source: string)
    local Chunk = loadstring(Source, "premium")
    if not Chunk then
        return
    end
    return Chunk(License)
end

return cakeware, RunPremium
