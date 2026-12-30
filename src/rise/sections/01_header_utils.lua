--!nocheck
--[[
	Rise for Roblox BedWars
	Standalone Rise-style client: ClickGUI, HUD, themes, configs, friends,
	`.` commands and native BedWars modules. No cakeware dependency.

	Press RightShift to open. Type `.` commands in chat (see .help) or use the
	GUI search box. Built from src/rise/sections/*.lua by tools/build_rise.py.
	Do not edit rise-bedwars.lua directly; edit the sections and rebuild.
]]

local Rise = {}
Rise.Version = "1.0.0"
Rise.Name = "Rise"
Rise.Connections = {}
Rise.Cleanups = {}
Rise.MemoryFiles = {}
Rise.Themes = {}
Rise.Modules = {}
Rise.ModulesByName = {}
Rise.Friends = {}
Rise.ConfigName = "default"
Rise.Alive = true

local clonerefFn = cloneref
local function ref(x)
	if clonerefFn then
		local ok, res = pcall(clonerefFn, x)
		if ok then
			return res
		end
	end
	return x
end

local function svc(name)
	local ok, res = pcall(function()
		return ref(game:GetService(name))
	end)
	if ok then
		return res
	end
	return nil
end

local Players = svc("Players")
local RunService = svc("RunService")
local UserInputService = svc("UserInputService")
local TweenService = svc("TweenService")
local HttpService = svc("HttpService")
local Lighting = svc("Lighting")
local Workspace = svc("Workspace") or workspace
local Camera = Workspace and Workspace.CurrentCamera or nil

local LocalPlayer = Players and Players.LocalPlayer or nil

Rise.Players = Players
Rise.RunService = RunService
Rise.UserInputService = svc("UserInputService") or UserInputService
Rise.TweenService = TweenService
Rise.HttpService = HttpService
Rise.Lighting = Lighting
Rise.Workspace = Workspace
Rise.LocalPlayer = LocalPlayer

local function waitS(sec)
	if task and task.wait then
		return task.wait(sec)
	end
	return wait(sec)
end
Rise.Wait = waitS

function Rise.Connect(signal, fn)
	if signal == nil or fn == nil then
		return nil
	end
	local ok, conn = pcall(function()
		return signal:Connect(fn)
	end)
	if ok and conn then
		table.insert(Rise.Connections, conn)
		return conn
	end
	return nil
end

function Rise.Disconnect(conn)
	if conn == nil then
		return
	end
	pcall(function()
		conn:Disconnect()
	end)
	local idx = table.find(Rise.Connections, conn)
	if idx then
		table.remove(Rise.Connections, idx)
	end
end

function Rise.OnCleanup(fn)
	if fn then
		table.insert(Rise.Cleanups, fn)
	end
end

function Rise.Clamp(v, lo, hi)
	if v < lo then
		return lo
	end
	if v > hi then
		return hi
	end
	return v
end

function Rise.Lerp(a, b, t)
	return a + (b - a) * t
end

function Rise.Round(v, places)
	local mult = 10 ^ (places or 0)
	return math.floor(v * mult + 0.5) / mult
end

function Rise.FmtNum(v)
	if type(v) ~= "number" then
		return tostring(v)
	end
	if v == math.floor(v) then
		return tostring(math.floor(v))
	end
	local s = string.format("%.2f", v)
	s = string.gsub(s, "0+$", "")
	s = string.gsub(s, "%.$", "")
	return s
end

function Rise.Lower(s)
	return string.lower(tostring(s or ""))
end

function Rise.Contains(s, needle)
	if needle == nil or needle == "" then
		return true
	end
	return string.find(Rise.Lower(s), Rise.Lower(needle), 1, true) ~= nil
end

function Rise.Tween(obj, props, dur)
	if obj == nil or TweenService == nil then
		return
	end
	local ok, tw = pcall(function()
		return TweenService:Create(obj, TweenInfo.new(dur or 0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	end)
	if ok and tw then
		pcall(function()
			tw:Play()
		end)
	end
end

-- Character helpers -----------------------------------------------------------

function Rise.GetCharacter()
	if LocalPlayer == nil then
		return nil, nil, nil
	end
	local char = LocalPlayer.Character
	if char == nil then
		return nil, nil, nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("RootPart")
	return char, hum, root
end

function Rise.GetCamera()
	if Workspace then
		return Workspace.CurrentCamera or Camera
	end
	return Camera
end

function Rise.ExecGlobal(name)
	-- executor globals (mouseclick, VirtualUser helpers...) are optional everywhere
	if _G ~= nil then
		local v = _G[name]
		if v ~= nil then
			return v
		end
	end
	local env = getgenv and getgenv() or nil
	if env ~= nil then
		return env[name]
	end
	return nil
end

-- Config file storage ---------------------------------------------------------
-- Primary: HttpService JSON on disk via executor writefile/readfile.
-- Fallback: in-memory table (config still works for the session).

local CONFIG_FOLDER = "rise"

local function storageRead(path)
	local readfileFn = Rise.ExecGlobal("readfile")
	if readfileFn then
		local ok, contents = pcall(readfileFn, path)
		if ok and type(contents) == "string" and contents ~= "" then
			return contents
		end
	end
	return Rise.MemoryFiles[path]
end

local function storageWrite(path, contents)
	Rise.MemoryFiles[path] = contents
	local writefileFn = Rise.ExecGlobal("writefile")
	local isfolderFn = Rise.ExecGlobal("isfolder")
	local makefolderFn = Rise.ExecGlobal("makefolder")
	if writefileFn then
		if isfolderFn and makefolderFn then
			pcall(function()
				if not isfolderFn(CONFIG_FOLDER) then
					makefolderFn(CONFIG_FOLDER)
				end
			end)
		end
		pcall(writefileFn, path, contents)
	end
end

local function luaLiteral(v, depth)
	depth = depth or 0
	if depth > 8 then
		return "nil"
	end
	local t = type(v)
	if t == "number" or t == "boolean" then
		return tostring(v)
	end
	if t == "string" then
		return string.format("%q", v)
	end
	if t == "table" then
		local parts = {}
		local isArray = true
		local n = #v
		for k in pairs(v) do
			if type(k) ~= "number" then
				isArray = false
				break
			end
			if k > n then
				isArray = false
				break
			end
		end
		if isArray and n > 0 then
			for i = 1, n do
				table.insert(parts, luaLiteral(v[i], depth + 1))
			end
			return "{" .. table.concat(parts, ",") .. "}"
		end
		for k, val in pairs(v) do
			if type(k) == "string" and string.match(k, "^[%a_][%w_]*$") then
				table.insert(parts, k .. "=" .. luaLiteral(val, depth + 1))
			elseif type(k) == "number" then
				table.insert(parts, "[" .. k .. "]=" .. luaLiteral(val, depth + 1))
			end
		end
		return "{" .. table.concat(parts, ",") .. "}"
	end
	return "nil"
end

function Rise.Serialize(tbl)
	if HttpService then
		local ok, encoded = pcall(function()
			return HttpService:JSONEncode(tbl)
		end)
		if ok and type(encoded) == "string" and encoded ~= "" then
			return encoded
		end
	end
	return luaLiteral(tbl)
end

function Rise.Deserialize(text)
	if type(text) ~= "string" or text == "" then
		return nil
	end
	if HttpService then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(text)
		end)
		if ok and type(decoded) == "table" then
			return decoded
		end
	end
	local chunk = loadstring and loadstring("return " .. text) or nil
	if chunk then
		local ok, res = pcall(chunk)
		if ok and type(res) == "table" then
			return res
		end
	end
	return nil
end

local function profilePath(name)
	return CONFIG_FOLDER .. "/config-" .. tostring(name) .. ".json"
end

function Rise.SaveProfileToDisk(name)
	local data = Rise.CollectConfig and Rise.CollectConfig() or nil
	if data == nil then
		return false
	end
	storageWrite(profilePath(name), Rise.Serialize(data))
	return true
end

function Rise.LoadProfileFromDisk(name)
	local text = storageRead(profilePath(name))
	if text == nil then
		return false, "no saved config named " .. tostring(name)
	end
	local data = Rise.Deserialize(text)
	if data == nil then
		return false, "config " .. tostring(name) .. " could not be read"
	end
	if Rise.ApplyConfigData then
		Rise.ApplyConfigData(data)
	end
	Rise.ConfigName = name
	return true, nil
end

function Rise.ListProfiles()
	local names = {}
	local seen = {}
	local listfilesFn = Rise.ExecGlobal("listfiles")
	if listfilesFn then
		local ok, files = pcall(listfilesFn, CONFIG_FOLDER)
		if ok and type(files) == "table" then
			for _, path in ipairs(files) do
				local name = string.match(path, "config%-([%w_%-]+)%.json$")
				if name and not seen[name] then
					seen[name] = true
					table.insert(names, name)
				end
			end
		end
	end
	for path in pairs(Rise.MemoryFiles) do
		local name = string.match(path, "config%-([%w_%-]+)%.json$")
		if name and not seen[name] then
			seen[name] = true
			table.insert(names, name)
		end
	end
	if not seen["default"] then
		table.insert(names, 1, "default")
	end
	table.sort(names)
	return names
end

function Rise.DeleteProfileFromDisk(name)
	if name == "default" then
		return false
	end
	Rise.MemoryFiles[profilePath(name)] = nil
	local delfileFn = Rise.ExecGlobal("delfile")
	if delfileFn then
		pcall(delfileFn, profilePath(name))
	end
	return true
end

Rise.StorageRead = storageRead
Rise.StorageWrite = storageWrite
Rise.ProfilePath = profilePath

-- Themes (38) -----------------------------------------------------------------
-- Deep Blue Rise, Orchid Aqua and Blend are named in Rise screenshots/site;
-- the rest are accent variants in the same palette system. [VERIFIED names
-- for the first three, see docs/rise-research.md]

local THEME_DEFS = {
	{ "Deep Blue Rise", 0.58, 0.85, 1.00 },
	{ "Orchid Aqua", 0.52, 0.65, 1.00 },
	{ "Blend", 0.62, 0.55, 1.00 },
	{ "Nebula", 0.75, 0.70, 1.00 },
	{ "Sunset", 0.07, 0.85, 1.00 },
	{ "Ocean", 0.55, 0.90, 0.90 },
	{ "Forest", 0.33, 0.70, 0.85 },
	{ "Crimson", 0.98, 0.85, 0.95 },
	{ "Violet", 0.78, 0.80, 1.00 },
	{ "Gold", 0.12, 0.85, 1.00 },
	{ "Mono", 0.60, 0.00, 0.85 },
	{ "Frost", 0.55, 0.35, 1.00 },
	{ "Ember", 0.04, 0.90, 0.95 },
	{ "Toxic", 0.26, 0.90, 0.90 },
	{ "Sakura", 0.95, 0.45, 1.00 },
	{ "Midnight", 0.66, 0.60, 0.85 },
	{ "Aurora", 0.42, 0.70, 1.00 },
	{ "Solar", 0.11, 0.95, 1.00 },
	{ "Lunar", 0.63, 0.25, 0.95 },
	{ "Cyber", 0.52, 1.00, 1.00 },
	{ "Retro", 0.09, 0.70, 0.90 },
	{ "Cotton Candy", 0.88, 0.50, 1.00 },
	{ "Arctic", 0.57, 0.30, 1.00 },
	{ "Lava", 0.02, 0.95, 0.95 },
	{ "Jade", 0.38, 0.75, 0.90 },
	{ "Ruby", 0.97, 0.90, 0.90 },
	{ "Sapphire", 0.61, 0.95, 0.95 },
	{ "Emerald", 0.36, 0.85, 0.90 },
	{ "Amethyst", 0.77, 0.75, 1.00 },
	{ "Amber", 0.10, 0.90, 1.00 },
	{ "Ivory", 0.11, 0.15, 1.00 },
	{ "Slate", 0.60, 0.18, 0.85 },
	{ "Peach", 0.05, 0.55, 1.00 },
	{ "Mint", 0.40, 0.45, 1.00 },
	{ "Lavender", 0.72, 0.45, 1.00 },
	{ "Coral", 0.03, 0.70, 1.00 },
	{ "Azure", 0.56, 0.85, 1.00 },
	{ "Onyx", 0.60, 0.05, 0.70 },
}

local function buildTheme(def)
	local name, h, s, v = def[1], def[2], def[3], def[4]
	local accent = Color3.fromHSV(h, s, v)
	local black = Color3.fromRGB(0, 0, 0)
	local white = Color3.fromRGB(255, 255, 255)
	return {
		Name = name,
		Accent = accent,
		AccentDark = accent:Lerp(black, 0.35),
		Bg = Color3.fromRGB(22, 22, 26):Lerp(accent, 0.06),
		Sidebar = Color3.fromRGB(16, 16, 20):Lerp(accent, 0.05),
		Card = Color3.fromRGB(32, 32, 38):Lerp(accent, 0.07),
		CardHover = Color3.fromRGB(42, 42, 50):Lerp(accent, 0.10),
		SliderTrack = Color3.fromRGB(52, 52, 60),
		Text = white:Lerp(accent, 0.08),
		Subtle = Color3.fromRGB(150, 152, 160),
		Border = accent:Lerp(black, 0.55),
		SwitchOff = Color3.fromRGB(70, 72, 80),
	}
end

for _, def in ipairs(THEME_DEFS) do
	table.insert(Rise.Themes, buildTheme(def))
end

function Rise.ThemeByName(name)
	for _, theme in ipairs(Rise.Themes) do
		if Rise.Lower(theme.Name) == Rise.Lower(name) then
			return theme
		end
	end
	return nil
end

Rise.Theme = Rise.Themes[1]

local fontSemiOk, fontSemi = pcall(function()
	return Enum.Font.GothamSemibold
end)
Rise.FontSemibold = (fontSemiOk and fontSemi) or Enum.Font.Gotham
