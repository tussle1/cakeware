local License = ... or {}
if shared.cakewaredeveloper ~= nil then
    shared.CakewareDeveloper = shared.cakewaredeveloper
end
local Directory: string = shared.CakewareDeveloper and "cakeware_dev" or "cakeware"
if not game:IsLoaded() then
    game.Loaded:Wait()
end
if shared.cakewareloading and coroutine.status(shared.cakewareloading) ~= "dead" then
    return
end
shared.cakewareloading = coroutine.running()
if shared.cakeware then
    shared.cakeware:Uninject()
end
License.Key = License.Key or "_key"
local Executor: string = identifyexecutor ~= nil and ({identifyexecutor()})[1] or ""
local IsMadium: boolean = Executor == "Madium"
local CanHook: boolean = not table.find({"Madium", "Solara", "Xeno"}, Executor)

for _, Folder: string in {Directory, `{Directory}/games`, `{Directory}/profiles`, `{Directory}/assets`, `{Directory}/libraries`, `{Directory}/guis`} do
    if not isfolder(Folder) then
        makefolder(Folder)
    end
end

getgenv().matchDodgeActive = isfile(`{Directory}/profiles/matchdodge.txt`) and readfile(`{Directory}/profiles/matchdodge.txt`) == "true"
getgenv().regionLockActive = isfile(`{Directory}/profiles/regionlock.txt`) and readfile(`{Directory}/profiles/regionlock.txt`) == "true"
getgenv().regionLockAllowed = not getgenv().regionLockActive
if (getgenv().matchDodgeActive or getgenv().regionLockActive) and not getgenv().runv2 and hookmetamethod and CanHook then
    getgenv().runv2 = true
    getgenv().matchDodgeHold = {Held = true, Started = os.clock()}
    getgenv().matchDodgeHold.Release = function()
        if not getgenv().matchDodgeHold or not getgenv().matchDodgeHold.Held then
            return
        end
        getgenv().matchDodgeHold.Held = false
        getgenv().dodged = false
        if getgenv().matchDodgeHold.Remote then
            getgenv().matchDodgeHold.Remote:FireServer()
            getgenv().matchDodgeHold.Remote = nil
        end
    end
    local Old
    Old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        if getgenv().matchDodgeHold.Held and not checkcaller() and getnamecallmethod() == "FireServer" and tostring(self) == "PlayerReady" then
            getgenv().matchDodgeHold.Remote = self
            getgenv().dodged = true
            return
        end
        return Old(self, ...)
    end))
    task.delay(45, function()
        pcall(function()
            if getgenv().matchDodgeHold and not getgenv().matchDodgeHold.Claimed then
                getgenv().matchDodgeHold.Release()
            end
        end)
    end)
end

local cakeware, RunPremium
local loadstring = function(...)
    local Chunk, Error = loadstring(...)
    if Error and cakeware then
        pcall(function()
            cakeware:CreateNotification("cakeware", `couldnt load {Error}`, 30, "alert")
        end)
    end
    return Chunk
end
local queue_on_teleport = queue_on_teleport or function() end
local isfile = isfile or function(FilePath: string)
    local Success, Contents = pcall(function()
        return readfile(FilePath)
    end)
    return Success and Contents ~= nil and Contents ~= ""
end
local cloneref = cloneref or function(Reference: Instance)
    return Reference
end
local Players: Players = cloneref(game:GetService("Players"))
local HttpService: HttpService = cloneref(game:GetService("HttpService"))

if IsMadium and game.GameId == 2619619496 and not Players.LocalPlayer:GetAttribute("PlayerConnected") then
    local LogService: LogService = cloneref(game:GetService("LogService"))
    local SetupLine: string = "[SETUP] Set up Flamework Client"
    local SetupDone: boolean = false
    local SetupConnection = LogService.MessageOut:Connect(function(Message: string)
        if string.find(Message, SetupLine, 1, true) then
            SetupDone = true
        end
    end)

    for _, Entry: any in LogService:GetLogHistory() do
        if string.find(Entry.message, SetupLine, 1, true) then
            SetupDone = true
            break
        end
    end

    local WaitStarted: number = os.clock()
    repeat
        task.wait(0.25)
    until SetupDone or os.clock() - WaitStarted > 20
    SetupConnection:Disconnect()
end

local function DownloadFile(FilePath: string, Reader)
    local Relative = select(1, FilePath:gsub(`^{Directory}/`, ""))
    local SourcePath = `src/{Relative}`
    local SourceOk, Source = pcall(readfile, SourcePath)
    local HasSource = SourceOk and type(Source) == "string" and Source ~= "" and Source:sub(1, 1) ~= "<"
    local CacheOk, Cached = pcall(readfile, FilePath)
    local HasCache = CacheOk and type(Cached) == "string" and Cached ~= "" and Cached:sub(1, 1) ~= "<"
    local CachePrefix = "-- cakeware cache\n"

    if HasSource then
        local CachedSource = HasCache and (Cached:sub(1, #CachePrefix) == CachePrefix and Cached:sub(#CachePrefix + 1) or Cached) or nil
        if CachedSource ~= Source then
            local WriteOk, WriteError = pcall(writefile, FilePath, `{CachePrefix}{Source}`)
            if not WriteOk then
                warn(`[cakeware] could not refresh {FilePath}: {WriteError}`)
            end
        end
        if Reader then
            return Reader(FilePath)
        end
        return Source
    end

    if HasCache then
        return (Reader or readfile)(FilePath)
    end
    if not SourceOk then
        error(Source, 0)
    end
    error(`missing or invalid: {FilePath}`, 0)
end

local function FinishLoading()
    -- A broken feature must not leave the loader permanently marked as running.
    -- Keep the existing load/teleport sequence, but contain its failures as well.
    local Ok, Error = pcall(function()
        cakeware.Init = nil
        cakeware:Load()

        local TeleportedServers: boolean?
        cakeware:Clean(Players.LocalPlayer.OnTeleport:Connect(function()
            if (not TeleportedServers) and (not shared.CakewareIndependent) then
                TeleportedServers = true
                local TeleportScript: string = [[
					shared.cakewarereload = true
					loadstring(readfile('cakeware/main.lua'), 'main')(_scriptconfig)
				]]
                local TeleportConfig: string = HttpService:JSONEncode(License)
                TeleportConfig = TeleportConfig:gsub('":true', "=true"):gsub('{"', "{")
                TeleportConfig = TeleportConfig:gsub(',"', ","):gsub('":', "=")
                TeleportConfig = TeleportConfig:gsub("%[", "{"):gsub("%]", "}")
                TeleportScript = TeleportScript:gsub("_key", tostring(License.Key or "_key"))
                TeleportScript = TeleportScript:gsub("_scriptconfig", TeleportConfig)
                if shared.CakewareDeveloper then
                    TeleportScript = `shared.CakewareDeveloper = true\n{TeleportScript}`
                end
                if shared.CakewareCustomProfile then
                    TeleportScript = `shared.CakewareCustomProfile = "{shared.CakewareCustomProfile}"\n{TeleportScript}`
                end
                cakeware:Save()
                queue_on_teleport(TeleportScript)
            end
        end))

        if not shared.cakewarereload then
            local OpenMenu = cakeware.CakewareButton and "tap the cake at the top" or `press {table.concat(cakeware.GUIBind and cakeware.GUIBind.Keys or {"RightShift"}, " + ")}`
            cakeware:CreateNotification("cakeware", OpenMenu .. " to open the menu", 5)
            task.delay(0.05, function()
                if shared.updated then
                    cakeware:CreateNotification("cakeware", `updated from {(shared.updated or ""):sub(1, 8)} to {(readfile(`{Directory}/profiles/commit.txt`) or ""):sub(1, 8)}`, 10, "info")
                end
            end)
        end
    end)
    shared.cakewareloading = nil
    if not Ok then
        warn(`[cakeware] finish loading stopped: {Error}`)
    end
end

if not isfile(`{Directory}/profiles/gui.txt`) then
    writefile(`{Directory}/profiles/gui.txt`, "based")
end
local Gui: string = "based"

if not isfolder(`{Directory}/assets/{Gui}`) then
    makefolder(`{Directory}/assets/{Gui}`)
end
local GuiOk, GuiError = pcall(function()
    local GuiChunk = loadstring(DownloadFile(`{Directory}/guis/{Gui}.lua`), "gui")
    if not GuiChunk then
        error("[cakeware] the menu didnt compile", 0)
    end
    cakeware, RunPremium = GuiChunk(License)
end)
if not GuiOk or type(cakeware) ~= "table" then
    shared.cakewareloading = nil
    warn(`[cakeware] the menu failed to start: {GuiError}`)
    pcall(function()
        game:GetService("StarterGui"):SetCore("SendNotification", {
            Title = "cakeware",
            Text = tostring(GuiError),
            Duration = 20,
        })
    end)
    return
end
shared.cakeware = cakeware
shared.cakewaresmooth = false
_G.cakeware = cakeware
getgenv().used_init = true

if hookmetamethod and not getgenv().run and CanHook then
    getgenv().run = true
    local Old
    Old = hookmetamethod(game, "__namecall", newcclosure(function(self, Remote, ...)
        if not checkcaller() and getnamecallmethod() == "FireServer" then
            if typeof(Remote) == "Instance" and Remote.Name == "TabFreezeAnticheat_ClientToServerReport" and shared.cakewareloading then
                return
            end
        end
        return Old(self, Remote, ...)
    end))
end

if shared.maincakeware then
    redirect()
    Players.LocalPlayer:Kick("this copy of cakeware is out of date")
    return
end

local function LoadFeature(Relative: string, Name: string, Argument: any, Optional: boolean?)
    local Path: string = `{Directory}/{Relative}`
    local ExistsOk, Exists = pcall(isfile, Path)
    if not ExistsOk then
        warn(`[cakeware] {Name} could not be checked: {Exists}`)
        return
    end

    -- DownloadFile can fail while refreshing a missing cache entry.  Compile and
    -- execution are separate so the console identifies the failing stage.
    local SourceOk, Source = pcall(DownloadFile, Path)
    if not SourceOk then
        if Optional and not Exists then
            return
        end
        warn(`[cakeware] {Name} could not be read: {Source}`)
        return
    end
    local CompileOk, Chunk, CompileError = pcall(loadstring, Source, Name)
    if not CompileOk then
        warn(`[cakeware] {Name} could not compile: {Chunk}`)
        return
    end
    if not Chunk then
        warn(`[cakeware] {Name} did not compile: {CompileError}`)
        return
    end
    local Ok, Error = pcall(Chunk, Argument)
    if not Ok then
        warn(`[cakeware] {Name} stopped: {Error}`)
    end
end

if not shared.CakewareIndependent then
    LoadFeature("games/universal.lua", "universal", License)
    LoadFeature(`games/{game.PlaceId}.lua`, tostring(game.PlaceId), License, true)
    LoadFeature("libraries/main.lua", "main", License)

    local Total, Tabs = 0, 0
    for _, Category in pairs(cakeware.Categories or {}) do
        local Count = #(Category.Modules or {})
        Total += Count
        if Count > 0 then
            Tabs += 1
        end
    end
    print(`[cakeware] {Total} modules across {Tabs} tabs`)
    if Total == 0 then
        warn("[cakeware] nothing registered: a feature file failed; see the errors above")
    end
    FinishLoading()
else
    cakeware.Init = FinishLoading
    return cakeware
end