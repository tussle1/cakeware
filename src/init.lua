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
		pcall(function()
			cakeware:CreateNotification("cakeware", `couldnt load {Error}`, 30, "alert")
		end)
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

if not isfile(`{Directory}/profiles/gui.txt`) then
	writefile(`{Directory}/profiles/gui.txt`, "based")
end
do
	local GuiOk, GuiError = pcall(function()
		local GuiChunk = ls(DownloadFile(`{Directory}/guis/based.lua`), "gui")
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
end
shared.cakeware = cakeware
_G.cakeware = cakeware
getgenv().used_init = true

local function FinishLoading()
	local Ok, Error = pcall(function()
		cakeware.Init = nil
		cakeware:Load()
		cakeware:CreateNotification("cakeware", "loaded", 5)
	end)
	shared.cakewareloading = nil
	if not Ok then
		warn(`[cakeware] finish loading stopped: {Error}`)
	end
end

local function LoadFeature(Relative: string, Name: string, Argument: any, Optional: boolean?)
	local Path = `{Directory}/{Relative}`
	local ExistsOk, Exists = pcall(isfile, Path)
	if not ExistsOk then
		warn(`[cakeware] {Name} could not be checked: {Exists}`)
		return
	end
	local SourceOk, Source = pcall(DownloadFile, Path)
	if not SourceOk then
		if Optional and not Exists then
			return
		end
		warn(`[cakeware] {Name} could not be read: {Source}`)
		return
	end
	local CompileOk, Chunk, CompileError = pcall(ls, Source, Name)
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

LoadFeature("games/universal.lua", "universal", License)
LoadFeature(`games/{game.PlaceId}.lua`, tostring(game.PlaceId), License, true)
LoadFeature("libraries/main.lua", "main", License)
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
