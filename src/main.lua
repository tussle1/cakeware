local License = ... or {}
if shared.cakewaredeveloper ~= nil then
    shared.CakewareDeveloper = shared.cakewaredeveloper
end
local Directory: string = shared.CakewareDeveloper and "cakeware_dev" or "cakeware"
if not game:IsLoaded() then
    game.Loaded:Wait()
end
-- only bail out on a *live* load. a dead coroutine still parked in
-- shared.cakewareloading means the last run errored before it could clear the
-- flag, and bailing there is what made every retry do nothing at all with no
-- message -- the flag is only ever cleared at the very end of a successful
-- load, so a single early error used to wedge the whole session.
local LoadingSince = shared.cakewareloadingtime
if shared.cakewareloading and coroutine.status(shared.cakewareloading) ~= "dead" then
    -- a load still in flight is a real duplicate click; a thread parked here for
    -- more than a couple of minutes is stale and must not block a retry.
    if LoadingSince and (os.clock() - LoadingSince) < 120 then
        return
    end
end
shared.cakewareloading = nil
shared.cakewareloading = coroutine.running()
shared.cakewareloadingtime = os.clock()
if shared.cakeware then
    pcall(function()
        shared.cakeware:Uninject()
    end)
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
    cakeware:Load()
    shared.cakewareloading = nil

    -- autoload was removed: it queued a reload on every teleport, and if anything in that
    -- path failed the next server got a script that never ran, which read as "cakeware
    -- broke". leaving it out means a join is always a clean manual inject.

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

-- these chunks register modules of their own, and they were never executed on this code path,
-- which is why Syle, Projectile Lead Sync and the rest never appeared in the menu.
-- "aar" is deliberately absent: it is a self-healing supervisor that compiles every .lua under
-- games/, guis/ and libraries/ on boot and overwrites any file that fails to compile with a
-- stale vault copy. at inject time all that can do is eat client thread or replace a working
-- file with an older one, and it registers no menu modules anyway.
local Extras: {string} = {
    "extras",
    "staffdetector",
    "spectatordetector",
    "cheatwatcher",
    "ghostfix",
    "playui",
    "syle",
    "aeroports",
    "projectileleadsync",
    "voteviewer",
    "fighttriage"
}

-- finish the menu first, then run these. loaded inline, one slow or unhappy chunk sat between
-- libraries/main and FinishLoading, so cakeware:Load() never ran and the script looked dead.
-- nothing here can block the menu any more: they start on their own threads, spaced apart,
-- after the GUI is already up.
local function LoadExtras()
    if shared.CakewareIndependent or not cakeware then return end

    -- after loading, put back the saved on/off and option values for whatever just registered.
    -- cakeware:Load() already ran and only knew about the modules that existed at that point.
    local function RestoreProfile()
        pcall(function()
            if not cakeware.Loaded then return end
            local Path: string = `{Directory}/profiles/{tostring(cakeware.Profile or "default")}{tostring(cakeware.Place or "")}.txt`
            if not isfile(Path) then return end
            local Data = HttpService:JSONDecode(readfile(Path))
            if type(Data) ~= "table" or type(Data.Modules) ~= "table" then return end
            for Name, Saved in Data.Modules do
                local Module = cakeware.Modules[Name]
                if Module and type(Saved) == "table" and type(Module.Load) == "function" then
                    pcall(function() Module:Load(Saved) end)
                end
            end
        end)
    end

    for _, Name: string in Extras do
        task.spawn(function()
            local Path: string = `{Directory}/games/{Name}.lua`
            if not isfile(Path) then return end
            local Chunk = loadstring(readfile(Path), Name)
            if not Chunk then
                warn(`[cakeware] {Name} did not compile`)
                return
            end
            -- one bad chunk must not take the rest with it, and it must not fail silently
            local Success, Error = pcall(Chunk, License)
            if not Success then
                warn(`[cakeware] {Name} failed to load: {Error}`)
                pcall(function()
                    cakeware:CreateNotification("cakeware", `{Name} failed to load`, 10, "alert")
                end)
            end
        end)
        -- spread them out so no single frame carries all of them
        task.wait(0.35)
    end

    task.wait(1)
    RestoreProfile()
    pcall(function()
        if cakeware.SortCategories then cakeware:SortCategories(true) end
    end)
end

-- the loader is untouched from here: universal, the place file, libraries, then the menu.
-- the deferred set is handed to task.delay so it runs after all of that has finished and
-- cannot delay or block injection no matter what one of those chunks does.
if not shared.CakewareIndependent then
    loadstring(DownloadFile(`{Directory}/games/universal.lua`), "universal")(License)
    if isfile(`{Directory}/games/{game.PlaceId}.lua`) then
        loadstring(readfile(`{Directory}/games/{game.PlaceId}.lua`), tostring(game.PlaceId))(License)
    end
    loadstring(DownloadFile(`{Directory}/libraries/main.lua`), "main")(License)
    FinishLoading()
    task.delay(1.5, LoadExtras)
else
    cakeware.Init = FinishLoading
    return cakeware
end