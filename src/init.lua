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
	local guiMode = ""
	pcall(function()
		guiMode = string.lower(string.gsub(readfile(`{Directory}/profiles/gui.txt`), "%s+", ""))
	end)
	if guiMode == "rise" then
		local ok, err = pcall(function()
			ls(readfile(`{Directory}/guis/rise.lua`), "rise")(License)
		end)
		if not ok then
			warn(`[rise] bridge failed to load: {err}`)
		end
	end
	cakeware:Load()
	shared.cakewareloading = nil
	cakeware:CreateNotification("cakeware", "loaded", 5)
end

ls(readfile(`{Directory}/games/universal.lua`), "universal")(License)
if isfile(`{Directory}/games/{game.PlaceId}.lua`) then
	ls(readfile(`{Directory}/games/{game.PlaceId}.lua`), tostring(game.PlaceId))(License)
end
ls(readfile(`{Directory}/libraries/main.lua`), "main")(License)
FinishLoading()
