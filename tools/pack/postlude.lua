print("[cakeware] " .. Installed .. " files ready")

getgenv().cakewareuser = "cakeware"
getgenv().cakewarerole = "premium"

local isfile = isfile or function(FilePath)
	local Success, Contents = pcall(function()
		return readfile(FilePath)
	end)
	return Success and Contents ~= nil and Contents ~= ""
end
local cloneref = cloneref or function(Reference) return Reference end
local Players = cloneref(game:GetService("Players"))
local HttpService = cloneref(game:GetService("HttpService"))

local License = { Key = "cakeware" }

local cakeware, RunPremium
local ls = function(...)
	local Chunk, Error = loadstring(...)
	if Error then
		warn("[cakeware] compile error: " .. tostring(Error))
	end
	return Chunk
end

if not isfile(Directory .. "/profiles/gui.txt") then
	writefile(Directory .. "/profiles/gui.txt", "based")
end
if not isfolder(Directory .. "/assets/based") then
	makefolder(Directory .. "/assets/based")
end
local GuiChunk = ls(readfile(Directory .. "/guis/based.lua"), "gui")
if not GuiChunk then
	error("[cakeware] the menu didnt compile")
end

local GuiOk, GuiError = pcall(function()
	cakeware, RunPremium = GuiChunk(License)
end)
if not GuiOk then
	warn("[cakeware] the menu failed to start: " .. tostring(GuiError))
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", {
			Title = "cakeware",
			Text = tostring(GuiError),
			Duration = 20,
		})
	end)
	print("[cakeware] stopped before the games loaded, see the error above")
	return
end
shared.cakeware = cakeware
_G.cakeware = cakeware
getgenv().used_init = true

local function FinishLoading()
	cakeware.Init = nil
	cakeware:Load()
	shared.cakewareloading = nil
	if not isfile(Directory .. "/profiles/notifications.txt") or readfile(Directory .. "/profiles/notifications.txt") ~= "false" then
		cakeware:CreateNotification("cakeware", "bundle loaded", 5)
	end
end

pcall(function() ls(readfile(Directory .. "/games/universal.lua"), "universal")(License) end)
pcall(function() ls(readfile(Directory .. "/games/" .. game.PlaceId .. ".lua"), tostring(game.PlaceId))(License) end)
pcall(function() ls(readfile(Directory .. "/libraries/main.lua"), "main")(License) end)
pcall(function() ls(readfile(Directory .. "/games/extras.lua"), "extras")() end)
pcall(function() ls(readfile(Directory .. "/games/staffdetector.lua"), "staff")() end)
pcall(function() ls(readfile(Directory .. "/games/spectatordetector.lua"), "spectator")() end)
pcall(function() ls(readfile(Directory .. "/games/cheatwatcher.lua"), "cheatwatcher")() end)
pcall(function() ls(readfile(Directory .. "/games/ghostfix.lua"), "ghostfix")() end)
pcall(function() ls(readfile(Directory .. "/games/aar.lua"), "aar")() end)
pcall(function() ls(readfile(Directory .. "/games/playui.lua"), "playui")() end)
FinishLoading()