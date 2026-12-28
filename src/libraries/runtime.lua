--!nocheck
-- the runtime half of the old menu: tween, colour helpers, text measuring, the palette
-- and asset lookup. src/games/*.lua reads all of these off cakeware.Libraries, so they
-- live here now that the old window is gone. Takes the live cakeware table:
--   require this with loadstring(readfile(`{Directory}/libraries/runtime.lua`))(cakeware)
local cakeware = ...
if type(cakeware) ~= "table" then
    error("[cakeware] runtime.lua needs the cakeware table", 0)
end
local License = { Key = "cakeware" }
local DefaultHue, DefaultSat, DefaultValue = Color3.fromHex("c8c8c8"):ToHSV()

local Run = function(Callback: () -> ())
    Callback()
end
local cloneref = cloneref or function(Reference: Instance)
    return Reference
end
local TweenService = cloneref(game:GetService("TweenService"))
local UserInputService = cloneref(game:GetService("UserInputService"))
local TextService = cloneref(game:GetService("TextService"))
local GuiService = cloneref(game:GetService("GuiService"))
local RunService = cloneref(game:GetService("RunService"))
local HttpService = cloneref(game:GetService("HttpService"))
local Lighting = cloneref(game:GetService("Lighting"))

local FontSize: GetTextBoundsParams = Instance.new("GetTextBoundsParams")
FontSize.Width = math.huge
local NotificationCache = {}
local NotificationList = {}
local Notifications
local GetCakewareAsset
local CakewareColors
local Components
local CreateSignal
local ClickGUI
local ScaledGUI
local BlurEffect
local BlurFocus
local BlurTween
local TopBarContainer: Instance?
local TopBarStats: Instance?
local TopBarHidden: boolean = false
local TopBarButtons: {[GuiObject]: boolean} = {}
local GlassConnection
local GlassShown: boolean = true
local GlassParts = {}
local ToolBlur
local Tooltip
local TextGUI
local Scale = {Scale = 1}
local function ClampGUIScale(Value: number): number
    local Max: number = cakeware.MaxSize and cakeware.MaxSize.Value or 2
    return math.min(Value, Max)
end
local BlurInfo: TweenInfo = TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local GUI
local SortQueued: boolean = false
local BuildClock: number = os.clock()
local BuildBudget: number = 0.03

local function YieldBuild(Budget: number?)
    if os.clock() - BuildClock > (Budget or BuildBudget) then
        BuildBudget = math.clamp(task.wait(), 0.03, 0.07)
        BuildClock = os.clock()
    end
end

cakeware.YieldBuild = YieldBuild

local StagedWindows: {{Object: GuiObject?, Parent: Instance?, Build: (() -> ())?}} = {}
local WindowsMounted: boolean = false

local function StageWindow(Object: GuiObject, Parent: Instance)
    if WindowsMounted then
        Object.Parent = Parent
    else
        table.insert(StagedWindows, {Object = Object, Parent = Parent})
    end
end

local function StageBuild(Callback: () -> ())
    if WindowsMounted then
        Callback()
    else
        table.insert(StagedWindows, {Build = Callback})
    end
end

local function MountWindows(Budget: number?)
    local Started: number = os.clock()

    while StagedWindows[1] do
        local Entry = table.remove(StagedWindows, 1)
        if Entry.Build then
            local Success, Error = pcall(Entry.Build)
            if not Success then
                warn(`[cakeware] failed to build a staged window: {Error}`)
            end
        else
            pcall(function()
                Entry.Object.Parent = Entry.Parent
            end)
        end

        if Budget and os.clock() - Started > Budget then
            task.wait()
            Started = os.clock()
        end
    end

    WindowsMounted = true
end

local isfile = isfile or function(FilePath: string)
    local Success, Data = pcall(function()
        return readfile(FilePath)
    end)

    return Success and Data ~= nil and Data ~= ""
end

local function LoadJSON(FilePath: string)
    local Success, Data = pcall(function()
        return HttpService:JSONDecode(readfile(FilePath))
    end)

    return Success and type(Data) == "table" and Data or nil
end

local function WriteJSON(FilePath: string, Data)
    local Success, Encoded = pcall(HttpService.JSONEncode, HttpService, Data)
    if not Success then
        return false, Encoded
    end

    return pcall(writefile, FilePath, Encoded)
end

local NotificationsOff = isfile(`{cakeware.Directory}/profiles/notifications.txt`) and readfile(`{cakeware.Directory}/profiles/notifications.txt`) == "false"
local LoadFailures: number = 0
local DeferredLoads: number = 0
local LoadGeneration: number = 0
local LoadCalled: boolean = false
local CanSave: boolean = true
local NeedsSave: boolean = false
local function AttemptLoad(Object, Data, Name: string)
    local Success, Error = pcall(Object.Load, Object, Data)
    if not Success then
        LoadFailures += 1
        warn(`[cakeware] failed to load {Name}: {Error}`)
    end
end

local function FinishLoad()
    if not LoadCalled or DeferredLoads > 0 or cakeware.Loaded == nil then
        return
    end

    cakeware.Loaded = CanSave

    if SortQueued then
        cakeware:SortCategories(true)
    end

    if cakeware.Downloader then
        cakeware.Downloader:Destroy()
        cakeware.Downloader = nil
    end

    if NeedsSave then
        NeedsSave = false
        cakeware:Save()
    end

    if not WindowsMounted then
        task.spawn(function()
            if cakeware.ThreadFix then
                setthreadidentity(8)
            end

            task.wait()
            MountWindows(0.004)
        end)
    end
end

local FeatureTags
local function GetFeatureTag(Name: string)
    if not FeatureTags then
        FeatureTags = {}

        if not isfile(`{cakeware.Directory}/features.json`) then
            pcall(function()
                writefile(`{cakeware.Directory}/features.json`, (isfile("src/features.json") and readfile("src/features.json") or readfile(`{cakeware.Directory}/features.json`)))
            end)
        end

        local Features = LoadJSON(`{cakeware.Directory}/features.json`)
        for Tag: string, v: string in {updated = "updated", new = "added"} do
            local List = Features and Features[v]

            if type(List) == "table" then
                for _, Feature: any in List do
                    if type(Feature) == "string" then
                        FeatureTags[Feature] = Tag
                    end
                end
            end
        end
    end

    return FeatureTags[Name]
end

local Color = {}
local UIPallet = {}
do
    function Color.Dark(Color: Color3, Amount: number)
        local Hue, Sat, Val = Color:ToHSV()
        return Color3.fromHSV(Hue, Sat, math.clamp(select(3, UIPallet.Main:ToHSV()) > 0.5 and Val + Amount or Val - Amount, 0, 1))
    end

    function Color.Light(Color: Color3, Amount: number)
        local Hue, Sat, Val = Color:ToHSV()
        return Color3.fromHSV(Hue, Sat, math.clamp(select(3, UIPallet.Main:ToHSV()) > 0.5 and Val - Amount or Val + Amount, 0, 1))
    end

    function cakeware:Color(Hue: number)
        local Sat: number = 0.74 + (0.26 * math.min(Hue / 0.045, 1))

        if Hue > 0.577 then
            Sat = 1 - (0.48 * math.min((Hue - 0.577) / 0.088, 1))
        end

        if Hue > 0.674 then
            Sat = 0.52 + (0.48 * math.min((Hue - 0.674) / 0.149, 1))
        end

        if Hue > 0.869 then
            Sat = 1 - (0.26 * math.min((Hue - 0.869) / 0.131, 1))
        end

        return Hue, Sat, 1
    end

    function cakeware:TextColor(Hue: number, Sat: number, Val: number)
        if Val >= 0.7 and (Sat < 0.6 or Hue > 0.04 and Hue < 0.56) then
            return Color3.new(0.19, 0.19, 0.19)
        end

        return Color3.new(1, 1, 1)
    end
end

local function DeferredOption(Kind: string, Props, Children: Instance?, API, Order: number?, Constructor: ((...any) -> any)?)
    if Kind ~= "Toggle" and Kind ~= "Slider" and Kind ~= "Dropdown" and Kind ~= "TextList" and Kind ~= "ColorSlider" and Kind ~= "Targets" and Kind ~= "TwoSlider" and Kind ~= "TextBox" and (Kind ~= "Bind" or not Props.Module) then
        if not Constructor then
            return
        end

        local Before: number = #Children:GetChildren()
        local Result = Constructor(Props, Children, API)
        for i: number, Child: Instance in Children:GetChildren() do
            if i > Before and Child:IsA("GuiObject") then
                Child.LayoutOrder = Order or 0
            end
        end

        return Result
    end

    local Component = {Type = Kind, Index = 0}
    local Mounted
    local Callbacks = {}
    local BindColor: Color3?
    local Optional = {Bind = true, Name = true, Suffix = true, Mobile = true, Binding = true}
    Props.Function = Props.Function or function() end

    if Kind ~= "Bind" then
        for _ in API.Options do
            Component.Index += 1
        end
    end

    function Component:Color() end

    function Component:OnMount(Callback: () -> ())
        table.insert(Callbacks, Callback)
    end

    local function Mount()
        if Mounted then return Mounted end

        local Data = {}
        Component:Save(Data)
        local Settings = table.clone(Props)
        Settings.Function = function() end
        local Bind = rawget(Component, "Bind")
        local Triggered = rawget(Component, "Triggered")
        local Index: number = Component.Index
        local Minimum = rawget(Component, "Min")
        local Maximum = rawget(Component, "Max")
        local Before: number = Children and #Children:GetChildren() or 0
        Mounted = Components[Kind](Settings, Children, API)
        if Order and Children then
            for i: number, Child: Instance in Children:GetChildren() do
                if i > Before and Child:IsA("GuiObject") then
                    Child.LayoutOrder = Order
                end
            end
        end
        Mounted.Index = Index

        if Minimum then Mounted.Min = Minimum end
        if Maximum then Mounted.Max = Maximum end
        if Triggered then Mounted.Triggered = Triggered end
        Mounted:Load(Data[Kind == "Targets" and "Targets" or Props.Name or "Bind"])
        Settings.Function = Props.Function
        if BindColor then Mounted:SetColor(BindColor) end

        if Kind == "ColorSlider" then
            local Rainbow: number? = table.find(cakeware.RainbowSliders, Component)
            if Rainbow then table.remove(cakeware.RainbowSliders, Rainbow) end
        end

        if Kind == "Bind" then
            local Active: number? = table.find(cakeware.ActiveBinds, Component)
            if Active then table.remove(cakeware.ActiveBinds, Active) end
            if Props.Position then Mounted.Object.Position = Props.Position end
            API.Bind = Component
        else
            Mounted.Bind = Bind
            API.Options[Props.Name or Kind] = Component
        end

        table.clear(Component)
        setmetatable(Component, {
            __index = function(_, Key: string)
                if Key == "Mount" then return Mount end
                if Key == "OnMount" then return function(_, Callback) Callback() end end
                return Mounted[Key]
            end,
            __newindex = function(_, Key: string, Value)
                Mounted[Key] = Value
            end
        })

        if Kind ~= "Bind" and Mounted.Color then
            Mounted:Color(cakeware.GUIColor.Hue, cakeware.GUIColor.Sat, cakeware.GUIColor.Value, cakeware.GUIColor.Rainbow and cakeware.RainbowMode.Value ~= "Retro")
        end
        for _, Callback: () -> () in Callbacks do Callback() end
        table.clear(Callbacks)

        return Mounted
    end

    if Kind == "Toggle" then
        Component.Default = Props.Default and true or false
        Component.Enabled = false
        Component.Name = Props.Name

        function Component:Toggle()
            self.Enabled = not self.Enabled
            cakeware:QueueSave()
            Props.Function(self.Enabled)
        end

        function Component:Load(Data)
            if self.Enabled ~= (Data.Enabled or false) then self:Toggle() end
            if self.Bind and Data.Bind then self.Bind:Load(Data.Bind) end
        end

        function Component:Save(Data)
            Data[Props.Name] = {Enabled = self.Enabled}
            if self.Bind then self.Bind:Save(Data[Props.Name]) end
        end
    elseif Kind == "Slider" then
        Component.Decimal = Props.Decimal or 1
        Component.Default = Props.Default or Props.Min
        Component.Max = Props.Max
        Component.Min = Props.Min
        Component.Suffix = Props.Suffix
        Component.Value = Props.Default or Props.Min

        function Component:SetValue(Value: number, Position: number?, WasReleased: boolean?)
            if type(Value) ~= "number" or Value ~= Value or Value == math.huge or Value == -math.huge then return end
            if self.Value ~= Value or WasReleased then
                self.Value = Value
                cakeware:QueueSave()
                Props.Function(Value, WasReleased)
            end
        end

        function Component:Load(Data)
            local Value = Data.Value == Data.Max and Data.Max ~= self.Max and self.Max or Data.Value
            if type(Value) == "number" then Value = math.clamp(Value, self.Min, self.Max) end
            if self.Value ~= Value then self:SetValue(Value, nil, true) end
        end

        function Component:Save(Data)
            Data[Props.Name] = {Value = self.Value, Max = self.Max}
        end
    elseif Kind == "Dropdown" then
        Component.Default = Props.Default or Props.List[1] or "None"
        Component.Index = 0
        Component.List = Props.List
        Component.Value = Props.List[1] or "None"

        function Component:SetValue(Value, IsClick: boolean?)
            self.Value = table.find(Props.List, Value) and Value or Props.List[1] or "None"
            cakeware:QueueSave()
            Props.Function(self.Value, IsClick)
        end

        function Component:Change(List: {string}?)
            Props.List = List or {}
            if not table.find(Props.List, self.Value) then self:SetValue(self.Value) end
        end

        function Component:Load(Data)
            if Data.Value and self.Value ~= Data.Value then self:SetValue(Data.Value) end
        end

        function Component:Save(Data)
            Data[Props.Name] = {Value = self.Value}
        end
    elseif Kind == "TextList" then
        Component.Default = Props.Default and table.clone(Props.Default) or {}
        Component.List = Props.Default and table.clone(Props.Default) or {}
        Component.ListEnabled = Props.Default and table.clone(Props.Default) or {}
        Component.Icon = Props.Icon
        Optional.Icon = true

        function Component:ChangeValue(Value: string?)
            if Value then
                local Index: number? = table.find(self.List, Value)
                if Index then
                    table.remove(self.List, Index)
                    local Enabled: number? = table.find(self.ListEnabled, Value)
                    if Enabled then table.remove(self.ListEnabled, Enabled) end
                else
                    table.insert(self.List, Value)
                    table.insert(self.ListEnabled, Value)
                end
            end
            cakeware:QueueSave()
            Props.Function(self.List)
        end

        function Component:Load(Data)
            self.List = Data.List or {}
            self.ListEnabled = Data.ListEnabled or {}
            self:ChangeValue()
        end

        function Component:Save(Data)
            Data[Props.Name] = {List = self.List, ListEnabled = self.ListEnabled}
        end
    elseif Kind == "ColorSlider" then
        Component.Hue = Props.DefaultHue or 0.44
        Component.Sat = Props.DefaultSat or 1
        Component.Value = Props.DefaultValue or 1
        Component.Opacity = Props.DefaultOpacity or 1
        Component.Rainbow = false
        Component.Index = 0

        function Component:Toggle()
            self.Rainbow = not self.Rainbow
            if self.Rainbow then
                table.insert(cakeware.RainbowSliders, self)
            else
                local Index: number? = table.find(cakeware.RainbowSliders, self)
                if Index then table.remove(cakeware.RainbowSliders, Index) end
            end
            cakeware:QueueSave()
        end

        function Component:SetValue(Hue: number?, Sat: number?, Value: number?, Opacity: number?)
            self.Hue = Hue or self.Hue
            self.Sat = Sat or self.Sat
            self.Value = Value or self.Value
            self.Opacity = Opacity or self.Opacity
            if not self.Rainbow then cakeware:QueueSave() end
            Props.Function(self.Hue, self.Sat, self.Value, self.Opacity)
        end

        function Component:Load(Data)
            local Hue, Sat, Value, Opacity = Data.Hue or self.Hue, Data.Sat or self.Sat, Data.Value or self.Value, Data.Opacity or self.Opacity
            if (Data.Rainbow or false) ~= self.Rainbow then self:Toggle() end
            if self.Hue ~= Hue or self.Sat ~= Sat or self.Value ~= Value or self.Opacity ~= Opacity then self:SetValue(Hue, Sat, Value, Opacity) end
        end

        function Component:Save(Data)
            Data[Props.Name] = {Hue = self.Hue, Sat = self.Sat, Value = self.Value, Opacity = self.Opacity, Rainbow = self.Rainbow}
        end
    elseif Kind == "Targets" then
        Component.Default = {
            Players = Props.Players and true or false,
            NPCs = Props.NPCs and true or false,
            Invisible = Props.Invisible and true or false,
            Walls = Props.Walls and true or false,
            Priority = "Players"
        }

        local function TargetButton(Enabled: boolean, Callback: (boolean?) -> ())
            local Button = {Enabled = Enabled, Type = "TargetsButton"}
            function Button:Toggle()
                self.Enabled = not self.Enabled
                cakeware:QueueSave()
                Callback(self.Enabled)
            end
            return Button
        end

        Component.Players = TargetButton(Component.Default.Players, function(Enabled) Props.Function(Enabled) end)
        Component.NPCs = TargetButton(Component.Default.NPCs, function(Enabled) Props.Function(Enabled) end)
        Component.Invisible = TargetButton(Component.Default.Invisible, function() Props.Function() end)
        Component.Walls = TargetButton(Component.Default.Walls, function() Props.Function() end)
        Component.Priority = {
            Default = "Players",
            List = {"Players", "NPCs", "None", "Closest", "Farthest", "Lowest health", "Highest health", "Crosshair"},
            Type = "Dropdown",
            Value = "Players"
        }

        function Component.Priority:SetValue(Value, IsClick: boolean?)
            self.Value = table.find(self.List, Value) and Value or self.List[1] or "None"
            cakeware:QueueSave()
            Props.Function(self.Value, IsClick)
        end

        function Component:Load(Data)
            if self.Players.Enabled ~= Data.Players then self.Players:Toggle() end
            if self.NPCs.Enabled ~= Data.NPCs then self.NPCs:Toggle() end
            if self.Invisible.Enabled ~= Data.Invisible then self.Invisible:Toggle() end
            if self.Walls.Enabled ~= Data.Walls then self.Walls:Toggle() end
            if Data.Priority and self.Priority.Value ~= Data.Priority then self.Priority:SetValue(Data.Priority) end
        end

        function Component:Save(Data)
            Data.Targets = {
                Players = self.Players.Enabled,
                NPCs = self.NPCs.Enabled,
                Invisible = self.Invisible.Enabled,
                Walls = self.Walls.Enabled,
                Priority = self.Priority.Value
            }
        end

        if Component.Players.Enabled then Props.Function(true) end
        if Component.NPCs.Enabled then Props.Function(true) end
        if Component.Invisible.Enabled then Props.Function() end
        if Component.Walls.Enabled then Props.Function() end
    elseif Kind == "TwoSlider" then
        Component.Decimal = Props.Decimal or 1
        Component.DefaultMin = Props.DefaultMin or Props.Min
        Component.DefaultMax = Props.DefaultMax or 10
        Component.Max = Props.Max
        Component.Min = Props.Min
        Component.ValueMin = Component.DefaultMin
        Component.ValueMax = Component.DefaultMax
        local RandomGenerator: Random = Random.new()

        function Component:GetRandomValue()
            return RandomGenerator:NextNumber(self.ValueMin, self.ValueMax)
        end

        function Component:SetValue(IsMax: boolean, Value: number)
            if type(Value) ~= "number" or Value ~= Value or Value == math.huge or Value == -math.huge then return end
            self[IsMax and "ValueMax" or "ValueMin"] = Value
            cakeware:QueueSave()
        end

        function Component:Load(Data)
            local ValueMin: number = Data.ValueMin or Data.Value or self.ValueMin
            local ValueMax: number = Data.ValueMax or Data.Value or self.ValueMax
            if self.ValueMin ~= ValueMin then self:SetValue(false, ValueMin) end
            if self.ValueMax ~= ValueMax then self:SetValue(true, ValueMax) end
        end

        function Component:Save(Data)
            Data[Props.Name] = {ValueMin = self.ValueMin, ValueMax = self.ValueMax}
        end
    elseif Kind == "TextBox" then
        Component.Default = Props.Default or ""
        Component.Value = Component.Default

        function Component:SetValue(Value: string, Enter: boolean?)
            self.Value = Value
            cakeware:QueueSave()
            Props.Function(Enter)
        end

        function Component:Load(Data)
            if self.Value ~= Data.Value then self:SetValue(Data.Value) end
        end

        function Component:Save(Data)
            Data[Props.Name] = {Value = self.Value}
        end
    else
        Component.Hold = Props.Hold or false
        Component.Keys = {}
        Component.Triggered = CreateSignal()

        function Component:SetBind(Keys: {string}, Mouse: boolean?)
            if Mouse then return Mount():SetBind(Keys, Mouse) end
            self.Binding = nil
            self.Keys = table.clone(Keys)
            local Index: number? = table.find(cakeware.ActiveBinds, self)
            if #Keys == 0 and Index then
                table.remove(cakeware.ActiveBinds, Index)
            elseif #Keys > 0 and not Index then
                table.insert(cakeware.ActiveBinds, self)
            end
            cakeware:QueueSave()
        end

        function Component:SetVisible(Visible: boolean)
            if Visible or #self.Keys > 0 then Mount():SetVisible(Visible) end
        end

        function Component:SetColor(Color: Color3)
            BindColor = Color
        end

        function Component:Load(Data)
            if Data.Hold == nil then
                self.Hold = Props.Hold or false
            else
                self.Hold = Data.Hold
            end
            self:SetBind(Data.Keys)
            if Data.Mobile then Mount():Load(Data) end
        end

        function Component:Save(Data)
            Data[Props.Name or "Bind"] = {Keys = self.Keys, Hold = self.Hold}
        end

        function Component:Destroy()
            local Index: number? = table.find(cakeware.ActiveBinds, self)
            if Index then table.remove(cakeware.ActiveBinds, Index) end
            table.clear(self.Triggered.Connections)
        end
    end

    Component.Mount = Mount
    Component.Deferred = true
    setmetatable(Component, {
        __index = function(_, Key: string)
            if Optional[Key] then return end
            return Mount()[Key]
        end
    })

    if Kind == "Toggle" and Props.Default then Component:Toggle() end
    if Kind == "TextList" and Props.Default then Component:ChangeValue() end
    if Kind == "Bind" then
        API.Bind = Component
    else
        API.Options[Props.Name or Kind] = Component
    end

    return Component
end

local BoundsCache, OldCache = {}, {}
local BoundsCount: number = 0

local function GetFontBounds(Text: string, Size: number, FontFace, Width: number?)
    local Key = typeof(FontFace) == "Font" and `{Text}|{Size}|{Width or 0}|{FontFace.Family}|{FontFace.Weight.Name}|{FontFace.Style.Name}`
    if Key then
        local Cached: Vector2? = BoundsCache[Key] or OldCache[Key]
        if Cached then
            if not BoundsCache[Key] then
                BoundsCache[Key] = Cached
                BoundsCount += 1
            end
            return Cached
        end
    end

    FontSize.Text = Text
    FontSize.Size = Size
    FontSize.Width = Width or math.huge
    if typeof(FontFace) == "Font" then
        FontSize.Font = FontFace
    end

    local BoundsSuccess, Bounds: Vector2 = pcall(TextService.GetTextBoundsAsync, TextService, FontSize)
    if not BoundsSuccess or typeof(Bounds) ~= "Vector2" then
        -- custom font glyph provider failed to load; fall back to stock font bounds
        FontSize.Font = Font.fromEnum(Enum.Font.Arial)
        Bounds = select(2, pcall(TextService.GetTextBoundsAsync, TextService, FontSize)) or Vector2.zero
    end

    if Key then
        if BoundsCount > 2048 then
            OldCache, BoundsCache = BoundsCache, {}
            BoundsCount = 0
        end

        BoundsCache[Key] = Bounds
        BoundsCount += 1
    end

    return Bounds
end

do
    local CakewareAssets: {[string]: string} = {
        [`{cakeware.Directory}/assets/new/add.png`] = "rbxassetid://121642387707174",
        [`{cakeware.Directory}/assets/new/aim.png`] = "rbxassetid://122207028123421",
        [`{cakeware.Directory}/assets/new/allowedicon.png`] = "rbxassetid://112336790299036",
        [`{cakeware.Directory}/assets/new/allowediconmini.png`] = "rbxassetid://90142384730147",
        [`{cakeware.Directory}/assets/new/back.png`] = "rbxassetid://80523803497740",
        [`{cakeware.Directory}/assets/new/backmini.png`] = "rbxassetid://85859225495272",
        [`{cakeware.Directory}/assets/new/bind.png`] = "rbxassetid://81399857677684",
        [`{cakeware.Directory}/assets/new/bindbkg.png`] = "rbxassetid://101996225428926",
        [`{cakeware.Directory}/assets/new/blatant.png`] = "rbxassetid://126929923309265",
        [`{cakeware.Directory}/assets/new/blur.png`] = "rbxassetid://79246816170155",
        [`{cakeware.Directory}/assets/new/blurnoti.png`] = "rbxassetid://124705876663719",
        [`{cakeware.Directory}/assets/new/cheat_switch.png`] = "rbxassetid://99437817306124",
        [`{cakeware.Directory}/assets/new/close.png`] = "rbxassetid://121816018671466",
        [`{cakeware.Directory}/assets/new/closemini.png`] = "rbxassetid://108320409341289",
        [`{cakeware.Directory}/assets/new/closetiny.png`] = "rbxassetid://71393233149714",
        [`{cakeware.Directory}/assets/new/colorpreview.png`] = "rbxassetid://140438628568318",
        [`{cakeware.Directory}/assets/new/combat.png`] = "rbxassetid://94762732349053",
        [`{cakeware.Directory}/assets/new/combo_display.png`] = "rbxassetid://97746985576116",
        [`{cakeware.Directory}/assets/new/compassarrow.png`] = "rbxassetid://100463923923900",
        [`{cakeware.Directory}/assets/new/customtheme.png`] = "rbxassetid://91756736022800",
        [`{cakeware.Directory}/assets/new/discord.png`] = "rbxassetid://99871463341003",
        [`{cakeware.Directory}/assets/new/dislike.png`] = "rbxassetid://135092704977606",
        [`{cakeware.Directory}/assets/new/downexpand.png`] = "rbxassetid://94197751291504",
        [`{cakeware.Directory}/assets/new/downexpandslider.png`] = "rbxassetid://90289944682645",
        [`{cakeware.Directory}/assets/new/edit.png`] = "rbxassetid://105801951237137",
        [`{cakeware.Directory}/assets/new/editlarge.png`] = "rbxassetid://119233876755282",
        [`{cakeware.Directory}/assets/new/empty.png`] = "rbxassetid://89525157373515",
        [`{cakeware.Directory}/assets/new/expandarrow.png`] = "rbxassetid://86360332526471",
        [`{cakeware.Directory}/assets/new/expandright.png`] = "rbxassetid://14368316544",
        [`{cakeware.Directory}/assets/new/expandup.png`] = "rbxassetid://14368317595",
        [`{cakeware.Directory}/assets/new/favoritesicon.png`] = "rbxassetid://133471112203189",
        [`{cakeware.Directory}/assets/new/friends.png`] = "rbxassetid://92957214042038",
        [`{cakeware.Directory}/assets/new/hide.png`] = "rbxassetid://129675456133478",
        [`{cakeware.Directory}/assets/new/inventory.png`] = "rbxassetid://93264756888499",
        [`{cakeware.Directory}/assets/new/key_down.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/key_left.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/key_lmb.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/key_mmb.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/key_right.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/key_rmb.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/key_up.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_atmosphere.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_bedalarm.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_bedbreakeffect.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_breadcrumbs.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_bullettracers.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_cape.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_chinahat.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_cleankit.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_clock.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_compass.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_coords.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_crosshair.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_damageindicator.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_disguise.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_fflageditor.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_fixguis.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_fov.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_fps.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_fpsboost.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_fpsunlocker.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_hideshield.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_hitcolor.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_hitfix.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_hitsound.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_interface.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_keybinds.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_keystrokes.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_killeffect.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_killsound.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_memory.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_mode_icon.png`] = "rbxassetid://102858626075156",
        [`{cakeware.Directory}/assets/new/legit_ping.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_potionstatus.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_reachdisplay.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_songbeats.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_soundchanger.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_speedmeter.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_switch.png`] = "rbxassetid://127508881124779",
        [`{cakeware.Directory}/assets/new/legit_timechanger.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_uicleanup.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_viewmodel.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/legit_wineffect.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/like.png`] = "rbxassetid://80039972048538",
        [`{cakeware.Directory}/assets/new/min.png`] = "rbxassetid://82175054487146",
        [`{cakeware.Directory}/assets/new/newhide.png`] = "rbxassetid://74295679301920",
        [`{cakeware.Directory}/assets/new/noti_alert.png`] = "rbxassetid://82356478726846",
        [`{cakeware.Directory}/assets/new/noti_info.png`] = "rbxassetid://102614825645099",
        [`{cakeware.Directory}/assets/new/noti_warning.png`] = "rbxassetid://119631730212167",
        [`{cakeware.Directory}/assets/new/notification.png`] = "rbxassetid://90300780458781",
        [`{cakeware.Directory}/assets/new/npcs.png`] = "rbxassetid://104434365485227",
        [`{cakeware.Directory}/assets/new/overlaydots.png`] = "rbxassetid://78012624671930",
        [`{cakeware.Directory}/assets/new/overlays.png`] = "rbxassetid://136535637407545",
        [`{cakeware.Directory}/assets/new/overlayslarge.png`] = "rbxassetid://127574141208160",
        [`{cakeware.Directory}/assets/new/pin.png`] = "rbxassetid://92459145800579",
        [`{cakeware.Directory}/assets/new/players.png`] = "rbxassetid://105137446428129",
        [`{cakeware.Directory}/assets/new/profiles.png`] = "rbxassetid://126051451865127",
        [`{cakeware.Directory}/assets/new/profilesicon.png`] = "rbxassetid://14397465323",
        [`{cakeware.Directory}/assets/new/profileworld.png`] = "rbxassetid://122650686344133",
        [`{cakeware.Directory}/assets/new/radar.png`] = "rbxassetid://97983828696086",
        [`{cakeware.Directory}/assets/new/rainbow_1.png`] = "rbxassetid://101329996188554",
        [`{cakeware.Directory}/assets/new/rainbow_2.png`] = "rbxassetid://72739074644654",
        [`{cakeware.Directory}/assets/new/rainbow_3.png`] = "rbxassetid://100716555253397",
        [`{cakeware.Directory}/assets/new/rainbow_4.png`] = "rbxassetid://133424174227092",
        [`{cakeware.Directory}/assets/new/range.png`] = "rbxassetid://107794917650053",
        [`{cakeware.Directory}/assets/new/rangearrow.png`] = "rbxassetid://14368348640",
        [`{cakeware.Directory}/assets/new/rangeindicator.png`] = "rbxassetid://107038094175283",
        [`{cakeware.Directory}/assets/new/render.png`] = "rbxassetid://125472576898654",
        [`{cakeware.Directory}/assets/new/search.png`] = "rbxassetid://115611852955611",
        [`{cakeware.Directory}/assets/new/settingdots.png`] = "rbxassetid://130896840048276",
        [`{cakeware.Directory}/assets/new/settings.png`] = "rbxassetid://73820177347303",
        [`{cakeware.Directory}/assets/new/settingsmini.png`] = "rbxassetid://115732118290997",
        [`{cakeware.Directory}/assets/new/show.png`] = "rbxassetid://85547987939285",
        [`{cakeware.Directory}/assets/new/star.png`] = "rbxassetid://96102671351955",
        [`{cakeware.Directory}/assets/new/sword_header.png`] = "rbxassetid://121706791793204",
        [`{cakeware.Directory}/assets/new/targetinfo.png`] = "rbxassetid://121604266095276",
        [`{cakeware.Directory}/assets/new/targetnpc1.png`] = "rbxassetid://14497400332",
        [`{cakeware.Directory}/assets/new/targetplayers1.png`] = "rbxassetid://14497396015",
        [`{cakeware.Directory}/assets/new/targetstab.png`] = "rbxassetid://14497393895",
        [`{cakeware.Directory}/assets/new/textgui.png`] = "rbxassetid://99438663817412",
        [`{cakeware.Directory}/assets/new/textguiline.png`] = "rbxassetid://",
        [`{cakeware.Directory}/assets/new/theme.png`] = "rbxassetid://111525258317113",
        [`{cakeware.Directory}/assets/new/triangle.png`] = "rbxassetid://75441874213844",
        [`{cakeware.Directory}/assets/new/utility.png`] = "rbxassetid://108303206513893",
        [`{cakeware.Directory}/assets/new/world.png`] = "rbxassetid://118917453153459"
    }

    local function CreateDownloader(Text: string)
        if cakeware.Loaded ~= true and cakeware.gui then
            local Downloader: TextLabel? = cakeware.Downloader
            if not Downloader then
                Downloader = Instance.new("TextLabel")
                Downloader.BackgroundTransparency = 1
                Downloader.FontFace = UIPallet.Font
                Downloader.Size = UDim2.new(1, 0, 0, 40)
                Downloader.TextColor3 = Color3.new(1, 1, 1)
                Downloader.TextSize = 20
                Downloader.TextStrokeTransparency = 0
                if cakeware.ThreadFix then
                    setthreadidentity(8)
                end
                Downloader.Parent = cakeware.gui
                cakeware.Downloader = Downloader
            end

            Downloader.Text = `Downloading {Text}`
        end
    end

    local AssetFolder: string = `{cakeware.Directory}/assets/new/`
    local AssetFiles: {[string]: boolean}?

    local function AssetExists(FilePath: string): boolean
        if FilePath:sub(1, #AssetFolder) ~= AssetFolder then
            return isfile(FilePath)
        end

        if not AssetFiles then
            AssetFiles = {}

            local Success, Files = pcall(listfiles, AssetFolder:sub(1, -2))
            for _, v: string in Success and Files or {} do
                local Name: string? = v:match("([^/\\]+)$")
                if Name then
                    AssetFiles[Name] = true
                end
            end
        end

        return AssetFiles[FilePath:sub(#AssetFolder + 1)] or isfile(FilePath)
    end

    local function DownloadFile(FilePath: string, Callback: ((string) -> any)?)
        if isfile(FilePath) and readfile(FilePath):sub(1, 1) == "<" then
            pcall(delfile, FilePath)
        end
        if not AssetExists(FilePath) then
            CreateDownloader(FilePath)

            local Success, Data = pcall(function()
                return (select(2, pcall(function() return readfile(FilePath) end)) or select(2, pcall(function() return readfile(`src/{select(1, FilePath:gsub(`^{cakeware.Directory}/`, ""))}`) end)))
            end)

            if not Success then
                error(Data)
            end

            if FilePath:find(".lua", 1, true) then
                Data = `-- cakeware cache\n{Data}`
            end

            writefile(FilePath, Data)
        end

        return (Callback or readfile)(FilePath)
    end

    local AssetCache, AssetFailed = {}
    local AssetProbeDone = false
    local AssetProbeOk = true

    -- one-shot probe: some executors return success but hand back empty/invalid
    -- assets; if the first real icon fails, fall back to stock ids globally
    local function ProbeCustomAsset(FilePath: string, Try: (number) -> (string?)): string?
        if not AssetProbeDone then
            AssetProbeDone = true
            local Ok, Result = pcall(getcustomasset, FilePath)
            if not Ok or Result == nil or Result == "" then
                AssetProbeOk = false
                return nil
            end
            return Result
        end
        if not AssetProbeOk then
            return nil
        end
        return Try(0)
    end

    GetCakewareAsset = getcustomasset and function(FilePath: string)
        local Asset: string? = AssetCache[FilePath]

        if Asset == nil then
            Asset = DownloadFile(FilePath, function()
                if not AssetProbeDone then
                    local Probed = ProbeCustomAsset(FilePath, function()
                        local Success, Result = pcall(getcustomasset, FilePath)
                        return Success and Result or nil
                    end)
                    if Probed then
                        return Probed
                    end
                elseif not AssetProbeOk then
                    return CakewareAssets[FilePath] or ""
                end
                local Success, Result = pcall(getcustomasset, FilePath)
                if Success and Result ~= nil and Result ~= "" then
                    return Result
                end

                if not AssetFailed then
                    AssetFailed = true
                    task.spawn(function()
                        repeat task.wait() until cakeware.Loaded ~= false
                        if cakeware.Loaded then
                            cakeware:CreateNotification("cakeware", `using backup icons and fonts because the custom ones didnt load ({Result})`, 15, "warning")
                        end
                    end)
                end
                return CakewareAssets[FilePath] or ""
            end)
            AssetCache[FilePath] = Asset
        end

        return Asset
    end or function(FilePath: string)
        return CakewareAssets[FilePath] or ""
    end
end

local HexColor = {}

function HexColor.Format(Value: Color3): string
    return string.format("#%02X%02X%02X", math.round(Value.R * 255), math.round(Value.G * 255), math.round(Value.B * 255))
end

function HexColor.Parse(Text: string): Color3?
    local Parts: {string} = Text:split(",")
    if #Parts == 3 then
        local Red, Green, Blue = tonumber(Parts[1]), tonumber(Parts[2]), tonumber(Parts[3])
        if Red and Green and Blue then
            return Color3.fromRGB(math.clamp(Red, 0, 255), math.clamp(Green, 0, 255), math.clamp(Blue, 0, 255))
        end

        return nil
    end

    local Hex: string = (Text:gsub("[%s#]", "")):lower()
    if #Hex == 3 then
        Hex = Hex:gsub(".", "%0%0")
    end

    if #Hex == 6 and not Hex:find("%X") then
        return Color3.fromHex(Hex)
    end

    return nil
end

local Tween = setmetatable({}, {
    __index = function()
        return {}
    end
})

do
    function Tween:Tween(Object: Instance, Info: TweenInfo, Goal: {[string]: any}, Index)
        Index = self[Index or "tweens"]
        if Index[Object] then
            Index[Object]:Cancel()
            Index[Object] = nil
        end

        if cakeware.Loaded and Object.Parent and (Object:IsA("UIStroke") or Object.Visible) then
            Index[Object] = TweenService:Create(Object, Info, Goal)
            Index[Object].Completed:Once(function()
                if Index then
                    Index[Object] = nil
                    Index = nil
                end
            end)

            Index[Object]:Play()
        else
            for Property: string, Value: any in Goal do
                Object[Property] = Value
            end
        end
    end

    function Tween:Cancel(Object: Instance, Index)
        Index = self[Index or "tweens"]

        if Index[Object] then
            Index[Object]:Cancel()
            Index[Object] = nil
        end
    end
end


UIPallet = {
    Main = Color3.fromRGB(10, 10, 15),
    Text = Color3.fromRGB(214, 213, 219),
    Font = Font.fromEnum(Enum.Font.Arial),
    FontSemiBold = Font.fromEnum(Enum.Font.Arial, Enum.FontWeight.SemiBold),
    FontBold = Font.fromEnum(Enum.Font.Arial, Enum.FontWeight.Bold),
    FontDisplay = Font.new(Font.fromEnum(Enum.Font.Roboto).Family, Enum.FontWeight.Medium),
    DisplayScale = 0.845,
    Tween = TweenInfo.new(0.16, Enum.EasingStyle.Linear)
}

do
    -- an executor only hands back one weight per family, so each weight ships as its
    -- own family: poppins is the interface font, proxima nova stays as the fallback
    local function LoadFace(Name: string, File: string): string?
        local Asset: string = GetCakewareAsset(`{cakeware.Directory}/assets/new/{File}.ttf`)
        if Asset == "" then return end

        writefile(`{cakeware.Directory}/assets/new/{Name}.json`, HttpService:JSONEncode({
            name = Name,
            faces = {
                {name = "Regular", weight = 400, style = "normal", assetId = Asset}
            }
        }))

        local Success, Family = pcall(getcustomasset, `{cakeware.Directory}/assets/new/{Name}.json`)
        return Success and type(Family) == "string" and Family ~= "" and Family or nil
    end

    -- inter is the interface font (matcha look); poppins and proxima stay as fallbacks
    local Prefix = "inter"
    local Success, Family = pcall(LoadFace, "inter", "inter")
    if not Success or not Family then
        Prefix = "poppins"
        Success, Family = pcall(LoadFace, "poppins", "poppins")
    end
    if not Success or not Family then
        Prefix = "proxima"
        Success, Family = pcall(LoadFace, "proxima", "proxima")
    end

    if Success and Family and Family ~= "" then
        UIPallet.Font = Font.new(Family, Enum.FontWeight.Regular)
        UIPallet.FontSemiBold = Font.new(Family, Enum.FontWeight.SemiBold)
        UIPallet.FontBold = Font.new(Family, Enum.FontWeight.Bold)
        local SemiSuccess, SemiFamily = pcall(LoadFace, Prefix .. "sb", Prefix .. "sb")
        local BoldSuccess, BoldFamily = pcall(LoadFace, Prefix .. "bd", Prefix .. "bd")
        if SemiSuccess and SemiFamily then UIPallet.FontSemiBold = Font.new(SemiFamily, Enum.FontWeight.Regular) end
        if BoldSuccess and BoldFamily then UIPallet.FontBold = Font.new(BoldFamily, Enum.FontWeight.Regular) end
    end

    local DisplaySuccess, DisplayFamily = pcall(function()
        local Regular: string = GetCakewareAsset(`{cakeware.Directory}/assets/new/bahnschrift.ttf`)
        if Regular == "" then return end

        writefile(`{cakeware.Directory}/assets/new/bahnschrift.json`, HttpService:JSONEncode({
            name = "Bahnschrift",
            faces = {
                {name = "Regular", weight = 400, style = "normal", assetId = Regular}
            }
        }))

        return getcustomasset(`{cakeware.Directory}/assets/new/bahnschrift.json`)
    end)

    if DisplaySuccess and DisplayFamily and DisplayFamily ~= "" then
        UIPallet.FontDisplay = Font.new(DisplayFamily, Enum.FontWeight.Regular)
        UIPallet.DisplayScale = 0.845
    else
        UIPallet.DisplayScale = 1
    end

    local Data = isfile(`{cakeware.Directory}/profiles/color.txt`) and LoadJSON(`{cakeware.Directory}/profiles/color.txt`)
    if Data then
        UIPallet.Main = Data.Main and Color3.fromRGB(unpack(Data.Main)) or UIPallet.Main
        UIPallet.Text = Data.Text and Color3.fromRGB(unpack(Data.Text)) or UIPallet.Text
        UIPallet.Font = Data.Font and Font.new(
            Data.Font:find("rbxasset") and Data.Font
            or string.format("rbxasset://fonts/families/%s.json", Data.Font)
        ) or UIPallet.Font
    end

    -- keep the weights on whichever family the base font ended up using: a custom face that
    -- failed to load, or a font picked in color.txt, both leave the base on another family and
    -- mixing poppins bold with a gotham body would look broken
    if UIPallet.FontSemiBold.Family ~= UIPallet.Font.Family then
        UIPallet.FontSemiBold = Font.new(UIPallet.Font.Family, Enum.FontWeight.SemiBold)
    end

    if UIPallet.FontBold.Family ~= UIPallet.Font.Family then
        UIPallet.FontBold = Font.new(UIPallet.Font.Family, Enum.FontWeight.Bold)
    end

    FontSize.Font = UIPallet.Font
end

CakewareColors = {
    Primary = Color3.fromRGB(198, 197, 203),
    Secondary = Color3.fromRGB(111, 111, 118),
    Muted = Color3.fromRGB(96, 96, 103),
    Icon = Color3.fromRGB(130, 130, 137),
    IconHover = Color3.fromRGB(245, 245, 248),
    Panel = Color3.fromRGB(16, 16, 20),
    Raised = Color3.fromRGB(26, 25, 28),
    Outline = Color3.fromRGB(36, 36, 42),
    Input = Color3.fromRGB(22, 21, 26),
    Accent = Color3.fromHSV(DefaultHue, DefaultSat, DefaultValue),
    AccentHover = Color3.fromRGB(226, 226, 226),
    Danger = Color3.fromRGB(250, 50, 56),
    Favorite = Color3.fromRGB(236, 129, 44),
    Share = Color3.fromRGB(236, 170, 118)
}

cakeware.Libraries = {
	color = Color,
	deferredoption = DeferredOption,
	getfontbounds = GetFontBounds,
	getcakewareasset = GetCakewareAsset,
	addtooltip = AddTooltip,
	hexcolor = HexColor,
	tween = Tween,
	uipallet = UIPallet,
	cakewarecolors = CakewareColors,
}
