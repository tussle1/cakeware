-- reload cakeware from local files
local License = ...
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

-- every other games/*.lua chunk registers modules of its own. this reload path used to load
-- only universal and the place file, so Syle, Projectile Lead Sync and the rest never
-- appeared in the menu here. each chunk gates itself on shared.cakeware (and
-- shared.cakewaresupported where it is bedwars-only), so a plain pcall per file is safe.
local Extras: {string} = {
	"extras",
	"staffdetector",
	"spectatordetector",
	"cheatwatcher",
	"ghostfix",
	"aar",
	"playui",
	"syle",
	"aeroports",
	"projectileleadsync",
	"voteviewer",
	"fighttriage"
}

local function LoadExtras()
	for _, Name: string in Extras do
		local Path: string = `{Directory}/games/{Name}.lua`
		if isfile(Path) then
			local Chunk = ls(readfile(Path), Name)
			if Chunk then
				local Success, Error = pcall(Chunk, License)
				if not Success then
					-- one bad chunk must not take the rest of the load with it, but it also must
					-- not fail silently: warn for the console and surface it in the menu
					warn(`[cakeware] {Name} failed to load: {Error}`)
					pcall(function()
						cakeware:CreateNotification("cakeware", `{Name} failed to load`, 10, "alert")
					end)
				end
			end
			-- these chunks build a lot of UI; yield so the client does not freeze mid-load
			task.wait()
		end
	end
end

ls(readfile(`{Directory}/games/universal.lua`), "universal")(License)
if isfile(`{Directory}/games/{game.PlaceId}.lua`) then
	ls(readfile(`{Directory}/games/{game.PlaceId}.lua`), tostring(game.PlaceId))(License)
end
ls(readfile(`{Directory}/libraries/main.lua`), "main")(License)
LoadExtras()
FinishLoading()
