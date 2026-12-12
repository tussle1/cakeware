-- reload cakeware from local files
local License = ...
if not game:IsLoaded() then
	game.Loaded:Wait()
end
-- only bail out on a *live* load; a dead coroutine parked in this flag is a
-- stale lock from a run that errored early, and honouring it made every retry
-- silently do nothing forever.
local LoadingSince = shared.cakewareloadingtime
if shared.cakewareloading and coroutine.status(shared.cakewareloading) ~= "dead" then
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

local cloneref = cloneref or function(Reference) return Reference end
local Directory = "cakeware"
for _, Folder: string in {Directory, `{Directory}/games`, `{Directory}/profiles`, `{Directory}/assets`, `{Directory}/libraries`, `{Directory}/guis`} do
	if not isfolder(Folder) then
		makefolder(Folder)
	end
end

getgenv().cakewareuser = "cakeware"
getgenv().cakewarerole = "premium"

local loadstring = loadstring
local queue_on_teleport = queue_on_teleport or function() end
local isfile = isfile or function(FilePath)
	local Success, Contents = pcall(function()
		return readfile(FilePath)
	end)
	return Success and Contents ~= nil and Contents ~= ""
end
local Players = cloneref(game:GetService("Players"))
local HttpService = cloneref(game:GetService("HttpService"))

local cakeware, RunPremium
local ls = function(...)
	local Chunk, Error = loadstring(...)
	if Error and cakeware then
		cakeware:CreateNotification("cakeware", `couldnt load {Error}`, 30, "alert")
	end
	return Chunk
end

if not isfile(`{Directory}/profiles/gui.txt`) then
	writefile(`{Directory}/profiles/gui.txt`, "new")
end
cakeware, RunPremium = ls(readfile(`{Directory}/guis/new.lua`), "gui")(License)
shared.cakeware = cakeware
_G.cakeware = cakeware
getgenv().used_init = true

local function FinishLoading()
	cakeware.Init = nil
	cakeware:Load()
	shared.cakewareloading = nil
	cakeware:CreateNotification("cakeware", "loaded", 5)
end

-- these chunks register modules of their own and were never run on this reload path, which is
-- why Syle, Projectile Lead Sync and the rest never appeared in the menu here.
-- "aar" is deliberately absent: it recompiles every .lua under games/, guis/ and libraries/ on
-- boot and overwrites any file that fails to compile with a stale vault copy. it registers no
-- menu modules, so loading it on every reload only risks eating the thread or the install.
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

-- same ordering as main.lua: finish the menu, then start these on their own threads so none of
-- them can sit between libraries/main and FinishLoading and keep the menu from ever loading.
local function LoadExtras()
	if shared.CakewareIndependent or not cakeware then return end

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
			local Chunk = ls(readfile(Path), Name)
			if not Chunk then
				warn(`[cakeware] {Name} did not compile`)
				return
			end
			local Success, Error = pcall(Chunk, License)
			if not Success then
				warn(`[cakeware] {Name} failed to load: {Error}`)
				pcall(function()
					cakeware:CreateNotification("cakeware", `{Name} failed to load`, 10, "alert")
				end)
			end
		end)
		task.wait(0.35)
	end

	task.wait(1)
	RestoreProfile()
	pcall(function()
		if cakeware.SortCategories then cakeware:SortCategories(true) end
	end)
end


ls(readfile(`{Directory}/games/universal.lua`), "universal")(License)
if isfile(`{Directory}/games/{game.PlaceId}.lua`) then
	ls(readfile(`{Directory}/games/{game.PlaceId}.lua`), tostring(game.PlaceId))(License)
end
ls(readfile(`{Directory}/libraries/main.lua`), "main")(License)
FinishLoading()
-- hand the deferred set off so it runs after everything above has finished
task.delay(1.5, LoadExtras)
