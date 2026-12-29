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

if not isfile(Directory .. "/profiles/gui.txt") then
	writefile(Directory .. "/profiles/gui.txt", "based")
end
if not isfolder(Directory .. "/assets/based") then
	makefolder(Directory .. "/assets/based")
end
local GuiChunk = ls(DownloadFile(Directory .. "/guis/based.lua"), "gui")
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
	local Ok, Error = pcall(function()
		cakeware.Init = nil
		cakeware:Load()
		if not isfile(Directory .. "/profiles/notifications.txt") or readfile(Directory .. "/profiles/notifications.txt") ~= "false" then
			cakeware:CreateNotification("cakeware", "bundle loaded", 5)
		end
	end)
	shared.cakewareloading = nil
	if not Ok then
		warn("[cakeware] finish loading stopped: " .. tostring(Error))
	end
end

-- one failing feature file used to be swallowed whole; say which one and why
local function LoadFeature(Relative, Name, Argument, Optional)
	local Path = Directory .. "/" .. Relative
	local ExistsOk, Exists = pcall(isfile, Path)
	if not ExistsOk then
		warn("[cakeware] " .. Name .. " could not be checked: " .. tostring(Exists))
		return
	end
	local SourceOk, Source = pcall(DownloadFile, Path)
	if not SourceOk then
		if Optional and not Exists then
			return
		end
		warn("[cakeware] " .. Name .. " could not be read: " .. tostring(Source))
		return
	end
	local CompileOk, Chunk, CompileError = pcall(ls, Source, Name)
	if not CompileOk then
		warn("[cakeware] " .. Name .. " could not compile: " .. tostring(Chunk))
		return
	end
	if not Chunk then
		warn("[cakeware] " .. Name .. " did not compile: " .. tostring(CompileError))
		return
	end
	local Ok, Error = pcall(Chunk, Argument)
	if not Ok then
		warn("[cakeware] " .. Name .. " stopped: " .. tostring(Error))
	end
end

LoadFeature("games/universal.lua", "universal", License)
LoadFeature("games/" .. game.PlaceId .. ".lua", tostring(game.PlaceId), License, true)
LoadFeature("libraries/main.lua", "main", License)
LoadFeature("games/extras.lua", "extras")
LoadFeature("games/staffdetector.lua", "staff")
LoadFeature("games/spectatordetector.lua", "spectator")
LoadFeature("games/cheatwatcher.lua", "cheatwatcher")
LoadFeature("games/ghostfix.lua", "ghostfix")
LoadFeature("games/aar.lua", "aar")
LoadFeature("games/playui.lua", "playui")

do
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
		warn("[cakeware] nothing registered: the feature files did not run, the console above says which")
	end
end

FinishLoading()