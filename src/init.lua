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
	writefile(`{Directory}/profiles/gui.txt`, "based")
end
do
	local GuiChunk = ls(readfile(`{Directory}/guis/based.lua`), "gui")
	if not GuiChunk then
		error("[cakeware] the menu didnt compile")
	end
	local GuiOk, GuiError = pcall(function()
		cakeware, RunPremium = GuiChunk(License)
	end)
	if not GuiOk then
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
end
shared.cakeware = cakeware
_G.cakeware = cakeware
getgenv().used_init = true

local function FinishLoading()
	cakeware.Init = nil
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
