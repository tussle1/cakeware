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
        cakeware:CreateNotification("cakeware", `couldnt load {Error}`, 30, "alert")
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
    if isfile(FilePath) and readfile(FilePath):sub(1, 1) == "<" then
    	pcall(delfile, FilePath) -- poisoned cache, refetch
    end
    if not isfile(FilePath) then
        local Success, Response = pcall(function()
            return (select(2, pcall(function() return readfile(FilePath) end)) or select(2, pcall(function() return readfile(`src/{select(1, FilePath:gsub(`^{Directory}/`, ""))}`) end)))
        end)
        if not Success then
            error(Response)
        end
        if FilePath:find(".lua") then
            Response = `-- cakeware cache\n{Response}`
        end
        writefile(FilePath, Response)
    end
    return (Reader or readfile)(FilePath)
end

local function FinishLoading()
    cakeware.Init = nil
    if GuiMode == "rise" then
        local ok, err = pcall(function()
            loadstring(DownloadFile(`{Directory}/guis/rise.lua`), "rise")(License)
        end)
        if not ok then
            warn(`[rise] bridge failed to load: {err}`)
        end
    end
    cakeware:Load()
    shared.cakewareloading = nil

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
end

if not isfile(`{Directory}/profiles/gui.txt`) then
    writefile(`{Directory}/profiles/gui.txt`, "new")
end
local Gui: string = "new"
local GuiMode: string = "new"
if isfile(`{Directory}/profiles/gui.txt`) then
    local mode = string.lower(string.gsub(readfile(`{Directory}/profiles/gui.txt`), "%s+", ""))
    if mode == "rise" then
        GuiMode = "rise"
    end
end

if not isfolder(`{Directory}/assets/{Gui}`) then
    makefolder(`{Directory}/assets/{Gui}`)
end
cakeware, RunPremium = loadstring(DownloadFile(`{Directory}/guis/{Gui}.lua`), "gui")(License)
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

if not shared.CakewareIndependent then
    loadstring(DownloadFile(`{Directory}/games/universal.lua`), "universal")(License)
    if isfile(`{Directory}/games/{game.PlaceId}.lua`) then
        loadstring(readfile(`{Directory}/games/{game.PlaceId}.lua`), tostring(game.PlaceId))(License)
    end
    loadstring(DownloadFile(`{Directory}/libraries/main.lua`), "main")(License)
    FinishLoading()
else
    cakeware.Init = FinishLoading
    return cakeware
end