--!nocheck
--[[
    MUSKET'S OLD CATVAPE PATCH
    - pulls from musketfv/Muskets-Old-Catvape
    - installs into musketold/
    - forces premium
]]

local Repo = "https://raw.githubusercontent.com/musketfv/Muskets-Old-Catvape/main"
local Directory = "musketold"

local SupportedPlaces = {
	[6872274481] = true, [6872265039] = true, [8444591321] = true,
	[8560631822] = true, [139566161526375] = true,
}
local Supported = SupportedPlaces[game.PlaceId] == true
shared.catvapesupported = Supported

if not game:IsLoaded() then game.Loaded:Wait() end
if shared.vapeloading and coroutine.status(shared.vapeloading) ~= "dead" then return end
shared.vapeloading = coroutine.running()
if shared.vape then shared.vape:Uninject() end

for _, Folder in {Directory, Directory.."/games", Directory.."/profiles", Directory.."/assets", Directory.."/libraries", Directory.."/guis"} do
	if not isfolder(Folder) then makefolder(Folder) end
end

local Files = {
	"src/assets/new/add.png","src/assets/new/aim.png","src/assets/new/allowedicon.png","src/assets/new/allowediconmini.png",
	"src/assets/new/arrowmodule.png","src/assets/new/back.png","src/assets/new/backmini.png","src/assets/new/bahnschrift.json",
	"src/assets/new/bahnschrift.ttf","src/assets/new/bind.png","src/assets/new/bindbkg.png","src/assets/new/blatant.png",
	"src/assets/new/blockedicon.png","src/assets/new/blockedtab.png","src/assets/new/blur.png","src/assets/new/blurnoti.png",
	"src/assets/new/cheat_switch.png","src/assets/new/close.png","src/assets/new/closemini.png","src/assets/new/closetiny.png",
	"src/assets/new/colorpreview.png","src/assets/new/combat.png","src/assets/new/combo_display.png","src/assets/new/compassarrow.png",
	"src/assets/new/customtheme.png","src/assets/new/discord.png","src/assets/new/dislike.png","src/assets/new/downexpand.png",
	"src/assets/new/downexpandslider.png","src/assets/new/edit.png","src/assets/new/editlarge.png","src/assets/new/empty.png",
	"src/assets/new/expandarrow.png","src/assets/new/expandright.png","src/assets/new/expandup.png","src/assets/new/favoritesicon.png",
	"src/assets/new/friends.png","src/assets/new/hide.png","src/assets/new/inventory.png","src/assets/new/key_down.png",
	"src/assets/new/key_left.png","src/assets/new/key_lmb.png","src/assets/new/key_mmb.png","src/assets/new/key_right.png",
	"src/assets/new/key_rmb.png","src/assets/new/key_up.png","src/assets/new/legit_atmosphere.png","src/assets/new/legit_bedalarm.png",
	"src/assets/new/legit_bedbreakeffect.png","src/assets/new/legit_breadcrumbs.png","src/assets/new/legit_bullettracers.png",
	"src/assets/new/legit_cape.png","src/assets/new/legit_chinahat.png","src/assets/new/legit_cleankit.png","src/assets/new/legit_clock.png",
	"src/assets/new/legit_compass.png","src/assets/new/legit_coords.png","src/assets/new/legit_crosshair.png","src/assets/new/legit_damageindicator.png",
	"src/assets/new/legit_disguise.png","src/assets/new/legit_fflageditor.png","src/assets/new/legit_fixguis.png","src/assets/new/legit_fov.png",
	"src/assets/new/legit_fps.png","src/assets/new/legit_fpsboost.png","src/assets/new/legit_fpsunlocker.png","src/assets/new/legit_hideshield.png",
	"src/assets/new/legit_hitcolor.png","src/assets/new/legit_hitfix.png","src/assets/new/legit_hitsound.png","src/assets/new/legit_interface.png",
	"src/assets/new/legit_keybinds.png","src/assets/new/legit_keystrokes.png","src/assets/new/legit_killeffect.png","src/assets/new/legit_killsound.png",
	"src/assets/new/legit_memory.png","src/assets/new/legit_mode_icon.png","src/assets/new/legit_ping.png","src/assets/new/legit_potionstatus.png",
	"src/assets/new/legit_reachdisplay.png","src/assets/new/legit_songbeats.png","src/assets/new/legit_soundchanger.png","src/assets/new/legit_speedmeter.png",
	"src/assets/new/legit_switch.png","src/assets/new/legit_timechanger.png","src/assets/new/legit_uicleanup.png","src/assets/new/legit_viewmodel.png",
	"src/assets/new/legit_wineffect.png","src/assets/new/like.png","src/assets/new/min.png","src/assets/new/newhide.png",
	"src/assets/new/noti_alert.png","src/assets/new/noti_info.png","src/assets/new/noti_warning.png","src/assets/new/notification.png",
	"src/assets/new/npcs.png","src/assets/new/overlaydots.png","src/assets/new/overlays.png","src/assets/new/overlayslarge.png",
	"src/assets/new/pin.png","src/assets/new/players.png","src/assets/new/profiles.png","src/assets/new/profilesicon.png",
	"src/assets/new/profileworld.png","src/assets/new/proxima.json","src/assets/new/proxima.ttf","src/assets/new/proximabd.ttf",
	"src/assets/new/radar.png","src/assets/new/radaricon.png","src/assets/new/rainbow_1.png","src/assets/new/rainbow_2.png",
	"src/assets/new/rainbow_3.png","src/assets/new/rainbow_4.png","src/assets/new/range.png","src/assets/new/rangearrow.png",
	"src/assets/new/rangeindicator.png","src/assets/new/render.png","src/assets/new/search.png","src/assets/new/settingdots.png",
	"src/assets/new/settings.png","src/assets/new/settingsmini.png","src/assets/new/show.png","src/assets/new/star.png",
	"src/assets/new/sword_header.png","src/assets/new/targetinfo.png","src/assets/new/targetnpc1.png","src/assets/new/targetplayers1.png",
	"src/assets/new/targetstab.png","src/assets/new/textgui.png","src/assets/new/textguiicon.png","src/assets/new/textguiline.png",
	"src/assets/new/theme.png","src/assets/new/triangle.png","src/assets/new/utility.png","src/assets/new/v4.png",
	"src/assets/new/v4mini.png","src/assets/new/vape.png","src/assets/new/vapelogo.png","src/assets/new/vapelogomini.png",
	"src/assets/new/world.png","src/features.json","src/games/139566161526375.lua","src/games/6872265039.lua",
	"src/games/6872274481.lua","src/games/8444591321.lua","src/games/8560631822.lua","src/games/extras.lua",
	"src/games/staffdetector.lua","src/games/spectatordetector.lua","src/games/cheatwatcher.lua","src/games/ghostfix.lua",
	"src/games/aar.lua","src/games/playui.lua","src/games/syle.lua","src/games/aeroports.lua","src/games/projectileleadsync.lua",
	"src/games/voteviewer.lua","src/guis/new.lua","src/init.lua","src/libraries/assistant.lua","src/libraries/cheatengine.lua",
	"src/libraries/communication.lua","src/libraries/drawing.lua","src/libraries/entity.lua","src/libraries/hash.lua",
	"src/libraries/main.lua","src/libraries/navigation.lua","src/libraries/prediction.lua","src/libraries/render.lua",
	"src/libraries/replayvisuals.lua","src/libraries/swordtiming.lua","src/libraries/vm.lua","src/main.lua","src/packages.json",
	"src/profiles/2619619496.gui.txt","src/profiles/9271746647.gui.txt","src/profiles/blatant26872274481.txt",
	"src/profiles/blatant6872274481.txt","src/profiles/closet6872265039.txt","src/profiles/default123974602339071.txt",
	"src/profiles/default6872265039.txt","src/profiles/default6872274481.txt","src/profiles/legit6872265039.txt",
	"src/profiles/legit6872274481.txt","src/profiles/matchdodge.json","src/profiles/matchdodge.txt","src/profiles/regionlock.json",
	"src/profiles/regionlock.txt","src/profiles/silent6872265039.txt","src/profiles/silent6872274481.txt"
}

local Priority = {
	"src/guis/new.lua", "src/main.lua", "src/games/universal.lua", "src/games/6872274481.lua", "src/games/8560631822.lua",
	"src/libraries/main.lua", "src/libraries/entity.lua", "src/libraries/hash.lua", "src/libraries/prediction.lua",
	"src/libraries/vm.lua", "src/features.json", "src/assets/new/proxima.ttf", "src/assets/new/proximabd.ttf",
	"src/assets/new/bahnschrift.ttf", "src/assets/new/bahnschrift.json"
}
for _, AssetPath in Files do table.insert(Priority, AssetPath) end

local function Fetch(Rel, Force)
	if Rel:sub(1, 16) ~= "default-musketold/" and Rel:sub(1, 4) ~= "src/" then Rel = "src/" .. Rel end
	local Dest = (Rel:sub(1, 16) == "default-musketold/") and (Directory .. "/" .. Rel:sub(17)) or (Directory .. "/" .. Rel:gsub("^src/", ""))
	local Parent = Dest:match("^(.+)/[^/]+$")
	if Parent and not isfolder(Parent) then makefolder(Parent) end
	if isfile(Dest) and not Force then return true end
	local Data
	local ApiRepo = "https://github.com/musketfv/Muskets-Old-Catvape/raw/main/" .. Rel
	for Attempt = 1, 6 do
		local Url = (Attempt % 2 == 1) and (Repo .. "/" .. Rel) or ApiRepo
		local Success, Result = pcall(function() return game:HttpGet(Url, true) end)
		if Success and type(Result) == "string" and #Result > 0 then
			local Head = Result:sub(1, 200)
			local LooksClean = not Head:find("<!DOCTYPE", 1, true) and not Head:find("<html", 1, true) and not Head:find("404", 1, true)
			if LooksClean and Rel:sub(-4) == ".lua" then LooksClean = loadstring(Result, "validate") ~= nil end
			if LooksClean then Data = Result break end
		end
		task.wait(Attempt * 2)
	end
	if Data then writefile(Dest, Data) return true end
	return false
end

local RepoVersion = "unknown"
do
	local Ok, Data = pcall(function() return game:HttpGet(Repo .. "/src/version.txt", true) end)
	if Ok and type(Data) == "string" and #Data > 0 and #Data < 100 and Data:find("^build %d") then
		RepoVersion = Data:gsub("%s+", "")
	end
end

local ForceAll = false
do
	local Marker = Directory .. "/.loaderversion"
	local LocalVersion = isfile(Marker) and readfile(Marker) or nil
	if LocalVersion ~= RepoVersion then
		if RepoVersion ~= "unknown" then
			ForceAll = true
			pcall(function() writefile(Marker, RepoVersion) end)
			print("[Musket's Old Patch] update detected - refreshing code files")
		elseif not isfile(Directory .. "/main.lua") then
			ForceAll = true
		end
	end
end

local function NeedsFetch(Rel)
	if Rel:sub(1, 16) == "default-musketold/" then return not isfile(Directory .. "/" .. Rel:sub(17)) end
	local Dest = Directory .. "/" .. Rel:gsub("^src/", "")
	if Dest:find("/profiles/") or Dest:find("/cloudconfigs/") then return not isfile(Dest) end
	return ForceAll or not isfile(Dest)
end

local Queue = {}
for _, Rel in Files do if NeedsFetch(Rel) then table.insert(Queue, Rel) end end

local Done = {}
local function Drain(Active)
	local Running = 0
	local Cursor = 1
	while Cursor <= #Queue do
		while Running < Active and Cursor <= #Queue do
			local Rel = Queue[Cursor]
			Cursor = Cursor + 1
			if not Done[Rel] then
				Done[Rel] = true
				Running = Running + 1
				task.spawn(function() Fetch(Rel, ForceAll) Running = Running - 1 end)
			end
		end
		task.wait(0.1)
	end
end

local function Install()
	for _, Rel in Priority do
		if not isfile(Directory .. "/" .. Rel:gsub("^src/", "")) then
			while not Fetch(Rel) do
				warn("[Musket's Old Patch] fetching " .. Rel)
				task.wait(3)
			end
		end
	end
	task.spawn(Drain, 4)
end

Install()

getgenv().catuser = "Musket"
getgenv().catrole = "premium"

local queue_on_teleport = queue_on_teleport or function() end
local isfile = isfile or function(FilePath) local S, C = pcall(function() return readfile(FilePath) end) return S and C ~= nil and C ~= "" end
local cloneref = cloneref or function(Reference) return Reference end
local Players = cloneref(game:GetService("Players"))
local HttpService = cloneref(game:GetService("HttpService"))

local License = { Key = "musket", Callback = function() end }
getgenv().__sloperrors = getgenv().__sloperrors or {}

local function Capture(Chunk, Name, Rel)
	local Ok, Err = xpcall(Chunk, function(E) return debug and debug.traceback and debug.traceback(tostring(E), 2) or tostring(E) end)
	if Ok then return true end
	table.insert(getgenv().__sloperrors, tostring(Name) .. ": " .. tostring(Err))
	warn("[Musket's Old Patch] " .. Name .. " failed (" .. tostring(Err) .. ") - refetching and retrying")
	if Rel then
		pcall(function() if isfile(Directory .. "/" .. Rel) and delfile then delfile(Directory .. "/" .. Rel) end Fetch(Rel, true) end)
	end
	local Ok2 = xpcall(Chunk, function(E) return tostring(E) end)
	if Ok2 then print("[Musket's Old Patch] " .. Name .. " recovered after refetch") return true end
	table.insert(getgenv().__sloperrors, Name .. ": failed after retry - skipped")
	warn("[Musket's Old Patch] " .. Name .. " disabled itself (failed after retry)")
	return false
end

local vape, RunPremium
local ls = function(...)
	local Chunk, Error = loadstring(...)
	if Error then warn("[Musket's Old Patch] compile error: " .. tostring(Error)) end
	if Error and vape then vape:CreateNotification("Vape", "Failed to load : " .. tostring(Error), 30, "alert") end
	return Chunk
end

if not isfile(Directory .. "/profiles/gui.txt") then writefile(Directory .. "/profiles/gui.txt", "new") end
if not isfolder(Directory .. "/assets/new") then makefolder(Directory .. "/assets/new") end

local GuiChunk = ls(readfile(Directory .. "/guis/new.lua"), "gui")
if not GuiChunk then error("[Musket's Old Patch] gui failed to compile - run the loader again to refetch it") end
vape, RunPremium = GuiChunk(License)
shared.vape = vape
_G.vape = vape
getgenv().used_init = true

local function FinishLoading()
	vape.Init = nil
	vape:Load()
	shared.vapeloading = nil
	local TeleportedServers
	vape:Clean(Players.LocalPlayer.OnTeleport:Connect(function()
		if not TeleportedServers then
			TeleportedServers = true
			local TeleportScript = [[
				shared.vapereload = true
				loadstring(game:HttpGet('__REPO__/catvape-cracked-loader.lua', true), 'MusketLoader')()
			]]
			TeleportScript = TeleportScript:gsub("__REPO__", Repo)
			vape:Save()
			queue_on_teleport(TeleportScript)
		end
	end))
	vape:CreateNotification("Finished Loading", "Executed as Musket's Premium Patch", 5)
end

ls(readfile(Directory .. "/games/universal.lua"), "universal")(License)
if isfile(Directory .. "/games/" .. game.PlaceId .. ".lua") then
	ls(readfile(Directory .. "/games/" .. game.PlaceId .. ".lua"), tostring(game.PlaceId))(License)
end
ls(readfile(Directory .. "/libraries/main.lua"), "main")(License)

task.spawn(function()
	for _, Name in {"games/extras.lua", "games/staffdetector.lua", "games/spectatordetector.lua", "games/cheatwatcher.lua", "games/ghostfix.lua", "games/aar.lua", "games/playui.lua"} do
		local Dest = Directory .. "/" .. Name
		local Waited = 0
		while not isfile(Dest) and Waited < 25 do task.wait(0.5) Waited = Waited + 0.5 end
	end
	task.wait(1)
	local function LoadDeferred(Name, Rel, ChunkName)
		if isfile(Directory .. "/" .. Rel) then
			Capture(function()
				local Chunk = ls(readfile(Directory .. "/" .. Rel), ChunkName)
				if Chunk then Chunk() else error(ChunkName .. " failed to compile") end
			end, ChunkName, Rel)
			task.wait(0.35)
		end
	end
	LoadDeferred("extras", "games/extras.lua", "extras")
	LoadDeferred("staff", "games/staffdetector.lua", "staffdetector")
	LoadDeferred("spectator", "games/spectatordetector.lua", "spectator")
	LoadDeferred("cheatwatcher", "games/cheatwatcher.lua", "cheatwatcher")
	if Supported then LoadDeferred("ghostfix", "games/ghostfix.lua", "ghostfix") end
	LoadDeferred("aar", "games/aar.lua", "aar")
	LoadDeferred("voidprediction", "games/voidprediction.lua", "voidprediction")
	LoadDeferred("ghostpeak", "games/ghostpeak.lua", "ghostpeak")
	LoadDeferred("playui", "games/playui.lua", "playui")
	LoadDeferred("syle", "games/syle.lua", "syle")
	if Supported then
		LoadDeferred("aeroports", "games/aeroports.lua", "aeroports")
		LoadDeferred("leadsync", "games/projectileleadsync.lua", "leadsync")
	end
	task.delay(2, function()
		pcall(function()
			if not vape or not vape.Loaded then return end
			local ProfilePath = Directory .. "/profiles/" .. tostring(vape.Profile or "default") .. tostring(vape.Place or "") .. ".txt"
			if not isfile(ProfilePath) then return end
			local Data = HttpService:JSONDecode(readfile(ProfilePath))
			if type(Data) ~= "table" or type(Data.Modules) ~= "table" then return end
			local Applied = 0
			local Batch = {}
			for _, Module in vape.Modules do
				local Saved = Data.Modules[Module.Name]
				if type(Saved) == "table" and type(Module.Load) == "function" then table.insert(Batch, {Module = Module, Saved = Saved}) end
			end
			for i, Entry in Batch do
				pcall(function() Entry.Module:Load(Entry.Saved) end)
				Applied = Applied + 1
				if i % 8 == 0 then task.wait() end
			end
			print("[Musket's Old Patch] restored saved state for " .. Applied .. " deferred modules")
		end)
	end)
end)

FinishLoading()
