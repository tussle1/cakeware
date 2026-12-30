-- Rise for Roblox BedWars (standalone build)
-- Built by tools/build_rise.py from src/rise/sections/*.lua - do not edit
-- this file directly. Press RightShift to open, .help in chat for commands.

-- ===== 01_header_utils.lua =====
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

-- ===== 02_registry.lua =====
-- Module registry -------------------------------------------------------------
-- Setting kinds: Bool, Slider (Min/Max/Default/Unit), Dropdown (List/Default),
-- Color (Default Color3), Text (Default string). Units are Rise's signature:
-- every number says what it means (studs, ms, %, CPS...).

Rise.Categories = { "Combat", "Movement", "Render", "Utility", "Ghost" }

local function Bool(name, def)
	return { Kind = "Bool", Name = name, Default = def or false }
end
local function Slider(name, min, max, def, unit)
	return { Kind = "Slider", Name = name, Min = min, Max = max, Default = def, Unit = unit }
end
local function Drop(name, list, def)
	return { Kind = "Dropdown", Name = name, List = list, Default = def or list[1] }
end
local function ColorSet(name, r, g, b)
	return { Kind = "Color", Name = name, Default = Color3.fromRGB(r, g, b) }
end
local function TextSet(name, def)
	return { Kind = "Text", Name = name, Default = def or "" }
end

local DEFS = {
	-- Combat -------------------------------------------------------------------
	{
		Name = "Kill Aura", Category = "Combat", Ghost = false, Bind = "KeyF",
		Desc = "Automatically attacks nearby enemies. Switch, Single and Multiple targeting with FOV, reaction time and rotation speed.",
		Settings = {
			Slider("Range", 8, 20, 12, "studs"),
			Slider("CPS", 1, 20, 8, "cps"),
			Drop("Mode", { "Single", "Switch", "Multi" }, "Single"),
			Slider("FOV", 30, 360, 120, "deg"),
			Slider("Rotation Speed", 1, 20, 8, ""),
			Slider("Reaction Time", 0, 500, 100, "ms"),
			Bool("Silent Rotations", false),
			Bool("Through Walls", false),
			Bool("Require Sword", false),
		},
	},
	{
		Name = "Silent Aura", Category = "Combat", Ghost = false,
		Desc = "Swings at enemies in range without moving your camera or character.",
		Settings = {
			Slider("Range", 8, 20, 12, "studs"),
			Slider("CPS", 1, 20, 10, "cps"),
			Slider("FOV", 30, 360, 180, "deg"),
		},
	},
	{
		Name = "Velocity", Category = "Combat", Ghost = false,
		Desc = "Reduces the knockback you take, horizontal and vertical separately.",
		Settings = {
			Slider("Horizontal", 0, 100, 50, "%"),
			Slider("Vertical", 0, 100, 50, "%"),
			Bool("Only While Grounded", true),
		},
	},
	{
		Name = "Criticals", Category = "Combat", Ghost = false,
		Desc = "Hops just before a swing so hits land as crits.",
		Settings = {
			Slider("Chance", 0, 100, 100, "%"),
		},
	},
	{
		Name = "Reach", Category = "Combat", Ghost = false,
		Desc = "Extends the range Kill Aura, Silent Aura and Trigger Bot will swing at.",
		Settings = {
			Slider("Extra Range", 0, 6, 2, "studs"),
		},
	},
	-- Movement -----------------------------------------------------------------
	{
		Name = "Sprint", Category = "Movement", Ghost = false,
		Desc = "Sprints forwards automatically at the set speed.",
		Settings = {
			Slider("Speed", 16, 40, 24, "studs/s"),
			Bool("Always (even standing)", false),
		},
	},
	{
		Name = "Speed", Category = "Movement", Ghost = false,
		Desc = "Multiplies your movement speed. Stacks with Sprint's base speed.",
		Settings = {
			Slider("Multiplier", 1, 3, 1.5, "x"),
			Bool("Burst On Jump", false),
		},
	},
	{
		Name = "Flight", Category = "Movement", Ghost = false,
		Desc = "Fly with Space up and LeftControl down.",
		Settings = {
			Slider("Speed", 10, 100, 50, "studs/s"),
			Drop("Mode", { "BodyVelocity", "CFrame" }, "BodyVelocity"),
		},
	},
	{
		Name = "No Fall", Category = "Movement", Ghost = false,
		Desc = "Caps your falling speed so you do not take fall damage.",
		Settings = {
			Slider("Max Fall Speed", 5, 100, 45, "studs/s"),
		},
	},
	{
		Name = "Step", Category = "Movement", Ghost = false,
		Desc = "Steps up blocks without jumping by raising your hip height.",
		Settings = {
			Slider("Height", 0.5, 3, 1, "studs"),
		},
	},
	{
		Name = "Long Jump", Category = "Movement", Ghost = false,
		Desc = "Boosts you forwards every time you jump.",
		Settings = {
			Slider("Power", 10, 80, 35, "studs/s"),
		},
	},
	{
		Name = "No Slow", Category = "Movement", Ghost = false,
		Desc = "Keeps full speed while using items and tools.",
		Settings = {},
	},
	{
		Name = "Anti Void", Category = "Movement", Ghost = false,
		Desc = "Catches you before you fall into the void and puts you back on solid ground.",
		Settings = {
			Slider("Height", 5, 60, 20, "studs"),
			Bool("Pearl Clutch", false),
		},
	},
	{
		Name = "No Jump Delay", Category = "Movement", Ghost = true,
		Desc = "Removes the delay before you can jump again after landing.",
		Settings = {},
	},
	{
		Name = "Phase", Category = "Movement", Ghost = false,
		Desc = "Move through solid blocks (your character stops colliding).",
		Settings = {},
	},
	{
		Name = "Target Strafe", Category = "Movement", Ghost = false,
		Desc = "Circles the player you are currently attacking.",
		Settings = {
			Slider("Radius", 4, 20, 8, "studs"),
			Drop("Direction", { "Clockwise", "Counter-Clockwise" }, "Clockwise"),
		},
	},
	{
		Name = "Timer", Category = "Movement", Ghost = false,
		Desc = "Scales Rise's own loop timing (clickers, aura swing timing) like a client timer.",
		Settings = {
			Slider("Multiplier", 0.25, 3, 1.5, "x"),
		},
	},
	-- Render -------------------------------------------------------------------
	{
		Name = "Interface", Category = "Render", Ghost = false, DefaultOn = true,
		Desc = "The Rise HUD: arraylist, watermark, counters, keystrokes, target HUD and session stats.",
		Settings = {
			Bool("Arraylist", true),
			Bool("Watermark", true),
			Bool("Counters", true),
			Bool("Keystrokes", true),
			Bool("Target HUD", true),
			Bool("Session Stats", true),
			Bool("Notifications", true),
			Bool("Tab GUI", false),
			Bool("Toggle Notifications", true),
		},
	},
	{
		Name = "ESP", Category = "Render", Ghost = false,
		Desc = "2D boxes around players through walls, with friend colours.",
		Settings = {
			Slider("Max Distance", 50, 1000, 300, "studs"),
			Bool("Box", true),
			Bool("Fill", false),
			ColorSet("Enemy Color", 255, 70, 70),
			ColorSet("Friends Color", 80, 255, 120),
		},
	},
	{
		Name = "Name Tags", Category = "Render", Ghost = false,
		Desc = "Player names above their heads with a compact health bar.",
		Settings = {
			Slider("Max Distance", 50, 500, 200, "studs"),
			Bool("Show Health", true),
			Bool("Show Distance", true),
		},
	},
	{
		Name = "Tracers", Category = "Render", Ghost = false,
		Desc = "Lines from your camera to players through walls.",
		Settings = {
			Slider("Max Distance", 50, 1000, 300, "studs"),
			ColorSet("Color", 255, 255, 255),
		},
	},
	{
		Name = "Indicators", Category = "Render", Ghost = false,
		Desc = "Arrows at the screen edge pointing at players you cannot see.",
		Settings = {
			Slider("Max Distance", 50, 1000, 300, "studs"),
		},
	},
	{
		Name = "Full Bright", Category = "Render", Ghost = false,
		Desc = "Stops the world going dark.",
		Settings = {
			Slider("Brightness", 1, 5, 2, ""),
		},
	},
	{
		Name = "Ambience", Category = "Render", Ghost = false,
		Desc = "Changes the time of day and fog.",
		Settings = {
			Slider("Time", 0, 24, 14, "h"),
			Bool("No Fog", true),
		},
	},
	{
		Name = "Zoom", Category = "Render", Ghost = false,
		Desc = "Smoothly zooms your view while the zoom key is held.",
		Settings = {
			Slider("Zoom FOV", 10, 70, 30, "fov"),
			Drop("Key", { "KeyE", "KeyQ", "KeyC", "MouseButton2" }, "KeyE"),
		},
	},
	{
		Name = "Free Cam", Category = "Render", Ghost = false,
		Desc = "Leave your player: WASD + Q/E to move, mouse to look. Disabling returns you.",
		Settings = {
			Slider("Speed", 10, 120, 40, "studs/s"),
		},
	},
	{
		Name = "Camera Clip", Category = "Render", Ghost = false,
		Desc = "Pulls the camera in before blocks can swallow it.",
		Settings = {},
	},
	{
		Name = "Item ESP", Category = "Render", Ghost = false,
		Desc = "Labels dropped items in the world with name and distance.",
		Settings = {
			Slider("Max Distance", 10, 300, 100, "studs"),
			Bool("Show Distance", true),
		},
	},
	{
		Name = "Bed ESP", Category = "Render", Ghost = false,
		Desc = "Highlights beds through walls and shows how far they are.",
		Settings = {
			Slider("Max Distance", 50, 500, 200, "studs"),
			ColorSet("Color", 255, 60, 60),
		},
	},
	{
		Name = "Storage ESP", Category = "Render", Ghost = false,
		Desc = "Highlights chests and storage through walls.",
		Settings = {
			Slider("Max Distance", 50, 500, 200, "studs"),
			ColorSet("Color", 255, 200, 60),
		},
	},
	{
		Name = "Chams", Category = "Render", Ghost = false,
		Desc = "Flat colour fill over player models through walls.",
		Settings = {
			Slider("Fill Transparency", 0, 1, 0.4, ""),
			ColorSet("Color", 70, 140, 255),
		},
	},
	{
		Name = "Crosshair", Category = "Render", Ghost = false,
		Desc = "Custom crosshair that turns red when a target is centred.",
		Settings = {
			Slider("Size", 8, 32, 18, "px"),
			ColorSet("Color", 255, 255, 255),
			Bool("Dynamic Color", true),
		},
	},
	{
		Name = "Target Info", Category = "Render", Ghost = false,
		Desc = "Shows name, health, distance and held item for the player you are fighting.",
		Settings = {
			Bool("Show Distance", true),
			Bool("Show Health", true),
			Bool("Show Held Item", true),
		},
	},
	-- Utility ------------------------------------------------------------------
	{
		Name = "Scaffold", Category = "Utility", Ghost = false,
		Desc = "Builds a bridge under you as you walk, using BedWars' own block placer.",
		Settings = {
			Slider("Expand", 1, 4, 1, "blocks"),
			Slider("Delay", 0, 200, 30, "ms"),
			Bool("Tower", true),
			Bool("Downwards", true),
			Drop("Mode", { "Rise", "Legit" }, "Rise"),
		},
	},
	{
		Name = "Breaker", Category = "Utility", Ghost = false,
		Desc = "Automatically breaks the nearest bed inside your range.",
		Settings = {
			Slider("Range", 6, 30, 14, "studs"),
			Slider("CPS", 1, 20, 10, "cps"),
		},
	},
	{
		Name = "Bed Plates", Category = "Utility", Ghost = true,
		Desc = "Shows the weakest block covering the nearest bed, and how many there are.",
		Settings = {
			Slider("Range", 10, 100, 40, "studs"),
		},
	},
	{
		Name = "Auto Tool", Category = "Utility", Ghost = false,
		Desc = "Equips your best tool for what you are aiming at (sword, axe, pickaxe...).",
		Settings = {
			Slider("Scan", 50, 1000, 200, "ms"),
		},
	},
	{
		Name = "Inventory Manager", Category = "Utility", Ghost = false,
		Desc = "Re-equips your priority items in order: sword, blocks, axe, pickaxe, bow, consumables.",
		Settings = {
			Slider("Interval", 1, 30, 5, "s"),
		},
	},
	{
		Name = "Auto GG", Category = "Utility", Ghost = false,
		Desc = "Sends a message at the end of the game when a win is announced in chat.",
		Settings = {
			TextSet("Message", "gg"),
		},
	},
	{
		Name = "Auto Respawn", Category = "Utility", Ghost = false,
		Desc = "Respawns you if the game has not brought you back after dying.",
		Settings = {
			Slider("Delay", 0, 10, 3, "s"),
		},
	},
	{
		Name = "Anti AFK", Category = "Utility", Ghost = false,
		Desc = "Stops the server kicking you for being AFK.",
		Settings = {
			Slider("Interval", 30, 300, 60, "s"),
		},
	},
	{
		Name = "Auto Eat", Category = "Utility", Ghost = false,
		Desc = "Eats food from your inventory when your health drops below the threshold.",
		Settings = {
			Slider("Health", 10, 90, 50, "%"),
		},
	},
	{
		Name = "Auto Pearl Clutch", Category = "Utility", Ghost = false,
		Desc = "Throws a pearl down when you fall fast, if you are carrying one.",
		Settings = {
			Slider("Fall Speed", 40, 120, 70, "studs/s"),
		},
	},
	{
		Name = "Staff Detector", Category = "Utility", Ghost = false,
		Desc = "Notifies you when staff-looking accounts are in your game.",
		Settings = {
			Bool("Notify", true),
		},
	},
	{
		Name = "Self Destruct", Category = "Utility", Ghost = true,
		Desc = "Stops Rise entirely until you run it again.",
		Settings = {},
	},
	-- Ghost (legit) ------------------------------------------------------------
	{
		Name = "Aim Assist", Category = "Ghost", Ghost = true,
		Desc = "Assists you in aiming: eases your camera towards the nearest enemy in FOV.",
		Settings = {
			Slider("Range", 8, 30, 18, "studs"),
			Slider("FOV", 30, 360, 90, "deg"),
			Slider("Speed", 1, 20, 6, ""),
			Drop("Mode", { "Camera", "Character" }, "Camera"),
			Bool("Require Mouse Down", false),
		},
	},
	{
		Name = "Trigger Bot", Category = "Ghost", Ghost = true,
		Desc = "Automatically attacks valid players under your crosshair.",
		Settings = {
			Slider("Range", 6, 25, 12, "studs"),
			Slider("CPS", 1, 20, 8, "cps"),
			Slider("Centre FOV", 1, 30, 10, "deg"),
			Slider("Hit Chance", 0, 100, 100, "%"),
		},
	},
	{
		Name = "Left Clicker", Category = "Ghost", Ghost = true,
		Desc = "Clicks automatically at the set CPS.",
		Settings = {
			Slider("CPS", 1, 20, 10, "cps"),
			Bool("Hold Mouse To Click", false),
		},
	},
	{
		Name = "Right Clicker", Category = "Ghost", Ghost = true,
		Desc = "Right-clicks automatically at the set CPS.",
		Settings = {
			Slider("CPS", 1, 20, 8, "cps"),
		},
	},
	{
		Name = "W-Tap", Category = "Ghost", Ghost = true,
		Desc = "Briefly drops sprint after a hit to increase knockback given.",
		Settings = {
			Slider("Delay", 0, 500, 150, "ms"),
			Slider("Duration", 20, 400, 100, "ms"),
		},
	},
	{
		Name = "Hit Select", Category = "Ghost", Ghost = true,
		Desc = "Holds back swings until a better hit window inside your ideal range.",
		Settings = {
			Slider("Ideal Range", 4, 14, 8, "studs"),
			Slider("Delay", 0, 300, 100, "ms"),
		},
	},
	{
		Name = "Back Track", Category = "Ghost", Ghost = true,
		Desc = "Aims and swings at where the target was a few hundred ms ago (their buffered position).",
		Settings = {
			Slider("Buffer", 0, 500, 150, "ms"),
		},
	},
	{
		Name = "Keep Range", Category = "Ghost", Ghost = true,
		Desc = "Stops you walking closer than the set distance to your target.",
		Settings = {
			Slider("Min Range", 3, 12, 7, "studs"),
		},
	},
	{
		Name = "Critical Assist", Category = "Ghost", Ghost = true,
		Desc = "Stops sprinting while an enemy is in your view so your hits crit.",
		Settings = {
			Slider("FOV", 10, 180, 60, "deg"),
			Slider("Range", 6, 25, 12, "studs"),
		},
	},
}

local function defaultValues(settings)
	local values = {}
	for _, setting in ipairs(settings or {}) do
		if setting.Kind == "Color" then
			values[setting.Name] = setting.Default
		else
			values[setting.Name] = setting.Default
		end
	end
	return values
end

function Rise.RegisterModule(def)
	if Rise.ModulesByName[def.Name] then
		return Rise.ModulesByName[def.Name]
	end
	local mod = {
		Def = def,
		Name = def.Name,
		Category = def.Category,
		Ghost = def.Ghost and true or false,
		Desc = def.Desc or "",
		Settings = def.Settings or {},
		Values = defaultValues(def.Settings),
		Enabled = def.DefaultOn == true,
		Bind = def.Bind,
		ExtraText = "",
	}
	Rise.ModulesByName[def.Name] = mod
	table.insert(Rise.Modules, mod)
	return mod
end

for _, def in ipairs(DEFS) do
	Rise.RegisterModule(def)
end

function Rise.GetModule(name)
	if type(name) == "table" then
		return name
	end
	return Rise.ModulesByName[name]
end

function Rise.Val(mod, settingName, fallback)
	local m = Rise.GetModule(mod)
	if m == nil then
		return fallback
	end
	local v = m.Values[settingName]
	if v == nil then
		return fallback
	end
	return v
end

function Rise.SetEnabled(modOrName, on, silent)
	local m = Rise.GetModule(modOrName)
	if m == nil then
		return false
	end
	local target = on
	if target == nil then
		target = not m.Enabled
	end
	if m.Enabled == target then
		return true
	end
	m.Enabled = target

	local feature = Rise.Features and Rise.Features[m.Name] or nil
	if feature then
		if target and feature.OnEnable then
			local ok, err = pcall(feature.OnEnable, m)
			if not ok then
				warn("[Rise] " .. m.Name .. " failed to enable: " .. tostring(err))
			end
		elseif not target and feature.OnDisable then
			local ok, err = pcall(feature.OnDisable, m)
			if not ok then
				warn("[Rise] " .. m.Name .. " failed to disable: " .. tostring(err))
			end
		end
	end

	if Rise.RefreshArraylist then
		pcall(Rise.RefreshArraylist)
	end
	if Rise.RefreshCard then
		pcall(Rise.RefreshCard, m)
	end
	if not silent and Rise.Notify then
		local iface = Rise.ModulesByName["Interface"]
		local notifyOn = true
		if iface and iface.Values["Toggle Notifications"] == false then
			notifyOn = false
		end
		if notifyOn then
			pcall(Rise.Notify, m.Name, target and "Enabled" or "Disabled", 2)
		end
	end
	if Rise.QueueSave then
		pcall(Rise.QueueSave)
	end
	return true
end

function Rise.IsEnabled(modOrName)
	local m = Rise.GetModule(modOrName)
	return m ~= nil and m.Enabled == true
end

function Rise.ToggleModule(name)
	Rise.SetEnabled(name, nil)
end

-- ===== 03_features_core.lua =====
-- Feature engine --------------------------------------------------------------
-- Native Roblox implementations. Every module here does real client-side work
-- with public Roblox APIs (camera, Humanoid, VirtualUser, Highlight,
-- BillboardGui, Lighting, BedWars' own BlockPlacer when it resolves).

Rise.Features = {}
Rise.Runtime = {
	CurrentTarget = nil,
	LastHitTarget = nil,
	Combo = 0,
	SeenAt = {},
	History = {},
	Visuals = {},
	WorldVisuals = {},
	Indicators = {},
	PhaseParts = {},
	Original = {},
	ToolActive = false,
	LastGroundPos = nil,
	WasGrounded = true,
	JumpBoosted = false,
	WTapDropAt = 0,
	WTapUntil = 0,
	StaffSeen = {},
	DeathAt = nil,
	FreeCam = nil,
	BedPlatesText = nil,
	LastWorldScan = 0,
	LastBedScan = 0,
	ScaffoldWarned = false,
	ScaffoldPlacer = nil,
	ScaffoldEngine = nil,
	ScaffoldNextRetry = 0,
	Stats = { Kills = 0, Deaths = 0, StartedAt = os.clock() },
	ClickTimes = {},
	SwingTimes = {},
	PrevHealth = {},
	TargetHealthDropAt = 0,
}

local R = Rise.Runtime

local function isAlivePlayer(plr)
	if plr == nil or plr == Rise.LocalPlayer then
		return false
	end
	local char = plr.Character
	if char == nil then
		return false
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if hum == nil or root == nil then
		return false
	end
	if (hum.Health or 0) <= 0 then
		return false
	end
	return true
end

local function sameTeam(plr)
	if Rise.LocalPlayer == nil or plr == nil then
		return false
	end
	local myTeam = Rise.LocalPlayer.Team
	local theirTeam = plr.Team
	if myTeam ~= nil and theirTeam ~= nil then
		return myTeam == theirTeam
	end
	local myColor = Rise.LocalPlayer.TeamColor
	local theirColor = plr.TeamColor
	if myColor ~= nil and theirColor ~= nil then
		local ok, myName = pcall(function()
			return myColor.Name
		end)
		local ok2, theirName = pcall(function()
			return theirColor.Name
		end)
		if ok and ok2 and myName ~= "White" then
			return myName == theirName
		end
	end
	return false
end

function Rise.IsFriend(plr)
	if plr == nil then
		return false
	end
	return Rise.Friends[Rise.Lower(plr.Name)] == true or Rise.Friends[Rise.Lower(plr.DisplayName or "")] == true
end

local function isEnemy(plr)
	if not isAlivePlayer(plr) then
		return false
	end
	if Rise.IsFriend(plr) then
		return false
	end
	if sameTeam(plr) then
		return false
	end
	return true
end
Rise.IsEnemy = isEnemy

local function enemyRoot(plr)
	if plr == nil or plr.Character == nil then
		return nil
	end
	return plr.Character:FindFirstChild("HumanoidRootPart")
end

function Rise.GetEnemies(maxDist)
	local out = {}
	if Rise.Players == nil then
		return out
	end
	local _, _, myRoot = Rise.GetCharacter()
	if myRoot == nil then
		return out
	end
	local ok, list = pcall(function()
		return Rise.Players:GetPlayers()
	end)
	if not ok or type(list) ~= "table" then
		return out
	end
	for _, plr in ipairs(list) do
		if isEnemy(plr) then
			local root = enemyRoot(plr)
			if root then
				local dist = (root.Position - myRoot.Position).Magnitude
				if maxDist == nil or dist <= maxDist then
					table.insert(out, { Player = plr, Root = root, Character = plr.Character, Distance = dist })
				end
			end
		end
	end
	table.sort(out, function(a, b)
		return a.Distance < b.Distance
	end)
	return out
end

function Rise.FovOf(fromPos, toPos, lookVector)
	local offset = toPos - fromPos
	if offset.Magnitude < 0.01 or lookVector.Magnitude < 0.01 then
		return 0
	end
	local dot = Rise.Clamp(lookVector.Unit:Dot(offset.Unit), -1, 1)
	return math.deg(math.acos(dot))
end

local function cameraLook()
	local cam = Rise.GetCamera()
	if cam then
		return cam.CFrame.LookVector
	end
	local _, _, root = Rise.GetCharacter()
	if root then
		return root.CFrame.LookVector
	end
	return Vector3.new(0, 0, -1)
end

function Rise.HasLineOfSight(fromPos, toPos, excludeChar)
	local params = nil
	local okParams = pcall(function()
		params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { excludeChar }
	end)
	if not okParams or params == nil then
		return true
	end
	local dir = toPos - fromPos
	if dir.Magnitude < 0.01 then
		return true
	end
	local ok, hit = pcall(function()
		return Rise.Workspace:Raycast(fromPos, dir, params)
	end)
	if not ok then
		return true
	end
	if hit == nil then
		return true
	end
	local hitPos = hit.Position
	if hitPos == nil then
		return true
	end
	return (hitPos - toPos).Magnitude < 3
end

function Rise.ReachExtra()
	if Rise.IsEnabled("Reach") then
		return Rise.Val("Reach", "Extra Range", 0) or 0
	end
	return 0
end

function Rise.TimerMult()
	if Rise.IsEnabled("Timer") then
		return Rise.Val("Timer", "Multiplier", 1) or 1
	end
	return 1
end

function Rise.NearestEnemy(range, fovDeg, throughWalls)
	local _, _, myRoot = Rise.GetCharacter()
	if myRoot == nil then
		return nil
	end
	local look = cameraLook()
	local char = select(1, Rise.GetCharacter())
	for _, e in ipairs(Rise.GetEnemies(range)) do
		local angle = Rise.FovOf(myRoot.Position, e.Root.Position, look)
		local half = fovDeg == nil and 360 or (fovDeg / 2)
		if angle <= half + 0.001 then
			if throughWalls or Rise.HasLineOfSight(myRoot.Position, e.Root.Position, char) then
				R.CurrentTarget = e.Player
				return e
			end
		end
	end
	-- fall back to nearest in range regardless of walls when asked to ignore fov
	if fovDeg ~= nil and fovDeg >= 360 then
		local enemies = Rise.GetEnemies(range)
		if enemies[1] then
			R.CurrentTarget = enemies[1].Player
			return enemies[1]
		end
	end
	return nil
end

-- Position history for Back Track --------------------------------------------

local function recordHistory(now)
	if Rise.Players == nil then
		return
	end
	local ok, list = pcall(function()
		return Rise.Players:GetPlayers()
	end)
	if not ok or type(list) ~= "table" then
		return
	end
	for _, plr in ipairs(list) do
		if plr ~= Rise.LocalPlayer then
			local root = enemyRoot(plr)
			if root then
				local hist = R.History[plr]
				if hist == nil then
					hist = {}
					R.History[plr] = hist
				end
				table.insert(hist, { T = now, Pos = root.Position })
				while #hist > 0 and (now - hist[1].T) > 1.0 do
					table.remove(hist, 1)
				end
			else
				R.History[plr] = nil
			end
		end
	end
end

local function delayedPos(plr, ms)
	local hist = R.History[plr]
	if hist == nil or #hist == 0 then
		local root = enemyRoot(plr)
		return root and root.Position or nil
	end
	local want = os.clock() - (ms / 1000)
	local best = hist[1].Pos
	for i = 1, #hist do
		if hist[i].T <= want then
			best = hist[i].Pos
		else
			break
		end
	end
	return best
end

-- Swinging --------------------------------------------------------------------

local function noteSwing()
	local now = os.clock()
	table.insert(R.SwingTimes, now)
	table.insert(R.ClickTimes, now)
	if Rise.TrackClick then
		Rise.TrackClick(now)
	end
end

function Rise.Swing()
	noteSwing()
	local mouse = Rise.ExecGlobal("mouseclick")
	if mouse then
		local ok = pcall(mouse, 1)
		if ok then
			return true
		end
	end
	local vu = nil
	pcall(function()
		vu = svc("VirtualUser")
	end)
	if vu then
		local ok = pcall(function()
			vu:Button1Down()
			waitS(0.01)
			vu:Button1Up()
		end)
		if ok then
			return true
		end
	end
	local char, hum = Rise.GetCharacter()
	if char then
		for _, tool in ipairs(char:GetChildren()) do
			if tool:IsA("Tool") then
				local ok = pcall(function()
					tool:Activate()
				end)
				if ok then
					return true
				end
			end
		end
	end
	return false
end

function Rise.RightSwing()
	local mouse = Rise.ExecGlobal("mouse2click")
	if mouse then
		local ok = pcall(mouse, 2)
		if ok then
			return true
		end
	end
	local vu = nil
	pcall(function()
		vu = svc("VirtualUser")
	end)
	if vu then
		local ok = pcall(function()
			vu:Button2Down()
			waitS(0.01)
			vu:Button2Up()
		end)
		if ok then
			return true
		end
	end
	return false
end

function Rise.TrackClicks(now)
	table.insert(R.ClickTimes, now or os.clock())
	while #R.ClickTimes > 0 and (os.clock() - R.ClickTimes[1]) > 1 do
		table.remove(R.ClickTimes, 1)
	end
end

function Rise.CPS()
	while #R.ClickTimes > 0 and (os.clock() - R.ClickTimes[1]) > 1 do
		table.remove(R.ClickTimes, 1)
	end
	return #R.ClickTimes
end

local function swordHeld()
	local char = select(1, Rise.GetCharacter())
	if char == nil then
		return false
	end
	for _, tool in ipairs(char:GetChildren()) do
		if tool:IsA("Tool") and Rise.Contains(tool.Name, "sword") then
			return true
		end
	end
	return false
end

local function maybeCrit()
	if not Rise.IsEnabled("Criticals") then
		return
	end
	local _, hum = Rise.GetCharacter()
	if hum == nil then
		return
	end
	local chance = Rise.Val("Criticals", "Chance", 100) or 100
	if math.random(1, 100) <= chance then
		pcall(function()
			hum.Jump = true
		end)
	end
end

local function onHitTarget(plr)
	R.LastHitTarget = plr
	R.Combo = R.Combo + 1
	R.TargetHealthDropAt = os.clock()
	if Rise.IsEnabled("W-Tap") then
		local delay = (Rise.Val("W-Tap", "Delay", 150) or 150) / 1000
		local dur = (Rise.Val("W-Tap", "Duration", 100) or 100) / 1000
		R.WTapDropAt = os.clock() + delay
		R.WTapUntil = R.WTapDropAt + dur
	end
	if Rise.RefreshTargetHUD then
		pcall(Rise.RefreshTargetHUD)
	end
end

-- Speed management ------------------------------------------------------------

function Rise.CaptureOriginals()
	local _, hum = Rise.GetCharacter()
	if hum == nil then
		return
	end
	R.Original.WalkSpeed = hum.WalkSpeed
	R.Original.JumpPower = hum.JumpPower
	R.Original.HipHeight = hum.HipHeight
	local cam = Rise.GetCamera()
	if cam then
		R.Original.FOV = cam.FieldOfView
	end
end

local function speedModulesOn()
	return Rise.IsEnabled("Sprint") or Rise.IsEnabled("Speed") or Rise.IsEnabled("No Slow")
end

function Rise.RestoreSpeed()
	if speedModulesOn() then
		return
	end
	local _, hum = Rise.GetCharacter()
	if hum and R.Original.WalkSpeed then
		if hum.WalkSpeed ~= R.Original.WalkSpeed then
			hum.WalkSpeed = R.Original.WalkSpeed
		end
	end
end

local function keyDown(name)
	local uis = Rise.UserInputService
	if uis == nil or name == nil then
		return false
	end
	local code = Enum.KeyCode[name]
	if code == nil then
		return false
	end
	local ok, down = pcall(function()
		return uis:IsKeyDown(code)
	end)
	return ok and down == true
end
Rise.KeyDown = keyDown

local function applySpeed()
	if Rise.IsEnabled("Flight") then
		return
	end
	local nowEarly = os.clock()
	if not (Rise.IsEnabled("Sprint") or Rise.IsEnabled("Speed") or Rise.IsEnabled("No Slow") or Rise.IsEnabled("Critical Assist")) and not (nowEarly >= R.WTapDropAt and nowEarly <= R.WTapUntil) then
		return
	end
	local char, hum, root = Rise.GetCharacter()
	if hum == nil or root == nil then
		return
	end
	if R.Original.WalkSpeed == nil then
		Rise.CaptureOriginals()
	end
	local base = R.Original.WalkSpeed or 16
	local moving = hum.MoveDirection.Magnitude > 0.05
	local speed = base

	local sprintOn = Rise.IsEnabled("Sprint")
	if sprintOn then
		local always = Rise.Val("Sprint", "Always (even standing)", false)
		if moving or always or keyDown("KeyW") then
			speed = Rise.Val("Sprint", "Speed", 24) or speed
		end
	end

	if Rise.IsEnabled("Speed") then
		local mult = Rise.Val("Speed", "Multiplier", 1.5) or 1
		if moving then
			speed = speed * mult
		end
	end

	if Rise.IsEnabled("No Slow") and R.ToolActive then
		-- Luau/Roblox tool use slows via Humanoid; holding our computed speed
		-- every tick is exactly the NoSlow behaviour.
		if speed < base then
			speed = base
		end
	end

	if Rise.IsEnabled("Critical Assist") and R.CurrentTarget ~= nil then
		local look = cameraLook()
		local tRoot = enemyRoot(R.CurrentTarget)
		if tRoot then
			local fov = Rise.Val("Critical Assist", "FOV", 60) or 60
			local range = Rise.Val("Critical Assist", "Range", 12) or 12
			local dist = (tRoot.Position - root.Position).Magnitude
			if dist <= range and Rise.FovOf(root.Position, tRoot.Position, look) <= fov / 2 then
				speed = base
			end
		end
	end

	local now = os.clock()
	if now >= R.WTapDropAt and now <= R.WTapUntil then
		speed = base * 0.6
	end

	if hum.WalkSpeed ~= speed then
		hum.WalkSpeed = speed
	end
end

-- Tool helpers ----------------------------------------------------------------

local function findToolIn(container, keywords)
	if container == nil then
		return nil
	end
	for _, tool in ipairs(container:GetChildren()) do
		if tool:IsA("Tool") then
			local lower = Rise.Lower(tool.Name)
			for _, kw in ipairs(keywords) do
				if string.find(lower, kw, 1, true) then
					return tool
				end
			end
		end
	end
	return nil
end

local function equipTool(tool)
	local _, hum = Rise.GetCharacter()
	if hum == nil or tool == nil then
		return false
	end
	local ok = pcall(function()
		hum:EquipTool(tool)
	end)
	return ok
end

function Rise.FindTool(keywords)
	local char = select(1, Rise.GetCharacter())
	local held = findToolIn(char, keywords)
	if held then
		return held, true
	end
	if Rise.LocalPlayer then
		local backpack = Rise.LocalPlayer:FindFirstChild("Backpack")
		local tool = findToolIn(backpack, keywords)
		if tool then
			return tool, false
		end
	end
	return nil, false
end

-- Combat features -------------------------------------------------------------

local function auraTick(mod)
	local now = os.clock()
	mod._nextSwing = mod._nextSwing or 0
	local char, hum, root = Rise.GetCharacter()
	if hum == nil or root == nil or hum.Health <= 0 then
		return
	end
	local isKill = mod.Name == "Kill Aura"
	local range = (Rise.Val(mod, "Range", 12) or 12) + Rise.ReachExtra()
	local fov = Rise.Val(mod, "FOV", 120) or 120
	local throughWalls = isKill and Rise.Val(mod, "Through Walls", false)

	if isKill and Rise.Val(mod, "Require Sword", false) and not swordHeld() then
		R.CurrentTarget = nil
		return
	end

	local enemies = Rise.GetEnemies(range)
	local look = cameraLook()
	local candidates = {}
	for _, e in ipairs(enemies) do
		local okFov = Rise.FovOf(root.Position, e.Root.Position, look) <= fov / 2 + 0.001
		local okWall = throughWalls or Rise.HasLineOfSight(root.Position, e.Root.Position, char)
		if R.SeenAt[e.Player] == nil then
			R.SeenAt[e.Player] = now
		end
		local reaction = isKill and ((Rise.Val(mod, "Reaction Time", 100) or 100) / 1000) or 0
		local reacted = (now - R.SeenAt[e.Player]) >= reaction
		if okFov and okWall and reacted then
			table.insert(candidates, e)
		end
	end
	for plr in pairs(R.SeenAt) do
		if not isAlivePlayer(plr) then
			R.SeenAt[plr] = nil
		end
	end

	if #candidates == 0 then
		if isKill then
			R.CurrentTarget = nil
		end
		return
	end

	local targets = candidates
	local mode = isKill and (Rise.Val(mod, "Mode", "Single") or "Single") or "Multi"
	if mode == "Single" then
		targets = { candidates[1] }
	elseif mode == "Switch" then
		local interval = math.max(0.05, (Rise.Val(mod, "Reaction Time", 100) or 100) / 1000)
		local idx = math.floor(now / interval) % #candidates + 1
		targets = { candidates[idx] }
	end

	local primary = targets[1]
	R.CurrentTarget = primary.Player

	-- aim
	if isKill and not Rise.Val(mod, "Silent Rotations", false) then
		local aimPos = primary.Root.Position
		if Rise.IsEnabled("Back Track") then
			aimPos = delayedPos(primary.Player, Rise.Val("Back Track", "Buffer", 150) or 150) or aimPos
		end
		local cam = Rise.GetCamera()
		if cam then
			local rotSpeed = Rise.Val(mod, "Rotation Speed", 8) or 8
			local alpha = Rise.Clamp(1 - math.exp(-rotSpeed * 0.35 * 0.016 * 10), 0, 1)
			local goal = CFrame.lookAt(cam.CFrame.Position, aimPos)
			local ok = pcall(function()
				cam.CFrame = cam.CFrame:Lerp(goal, Rise.Clamp(alpha, 0.02, 1))
			end)
			if not ok then
				pcall(function()
					cam.CFrame = goal
				end)
			end
		end
	end

	if now < mod._nextSwing then
		return
	end

	local hitSelectOn = Rise.IsEnabled("Hit Select")
	for _, e in ipairs(targets) do
		local dist = e.Distance
		local aimPos = e.Root.Position
		if Rise.IsEnabled("Back Track") then
			aimPos = delayedPos(e.Player, Rise.Val("Back Track", "Buffer", 150) or 150) or aimPos
		end
		local effDist = (aimPos - root.Position).Magnitude
		local shouldSwing = true
		if hitSelectOn then
			local ideal = Rise.Val("Hit Select", "Ideal Range", 8) or 8
			if effDist > ideal + 4 then
				shouldSwing = false
				if now >= (mod._hitSelectAt or 0) then
					mod._hitSelectAt = now + ((Rise.Val("Hit Select", "Delay", 100) or 100) / 1000)
				end
			end
		end
		if isKill and Rise.Val(mod, "Require Sword", false) and not swordHeld() then
			shouldSwing = false
		end
		if shouldSwing then
			maybeCrit()
			if Rise.Swing() then
				onHitTarget(e.Player)
			end
			local cps = Rise.Val(mod, "CPS", 8) or 8
			local jitter = 1 + (math.random(-20, 20) / 100)
			mod._nextSwing = now + (1 / math.max(1, cps * Rise.TimerMult() * jitter))
			break
		end
	end
end

Rise.Features["Kill Aura"] = { Tick = auraTick }
Rise.Features["Silent Aura"] = { Tick = auraTick }

Rise.Features["Aim Assist"] = {
	Tick = function(mod, dt)
		local char, hum, root = Rise.GetCharacter()
		if hum == nil or root == nil then
			return
		end
		if Rise.Val(mod, "Require Mouse Down", false) then
			local uis = Rise.UserInputService
			local pressed = false
			if uis then
				pcall(function()
					pressed = uis:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
				end)
			end
			if not pressed then
				return
			end
		end
		local range = (Rise.Val(mod, "Range", 18) or 18) + Rise.ReachExtra()
		local fov = Rise.Val(mod, "FOV", 90) or 90
		local target = Rise.NearestEnemy(range, fov, false)
		if target == nil then
			return
		end
		local aimPos = target.Root.Position
		if Rise.IsEnabled("Back Track") then
			aimPos = delayedPos(target.Player, Rise.Val("Back Track", "Buffer", 150) or 150) or aimPos
		end
		local speed = Rise.Val(mod, "Speed", 6) or 6
		local alpha = Rise.Clamp(1 - math.exp(-speed * dt * 3), 0, 1)
		local mode = Rise.Val(mod, "Mode", "Camera") or "Camera"
		if mode == "Character" then
			local dir = aimPos - root.Position
			dir = Vector3.new(dir.X, 0, dir.Z)
			if dir.Magnitude > 0.01 then
				local goal = CFrame.lookAt(root.Position, root.Position + dir)
				pcall(function()
					root.CFrame = root.CFrame:Lerp(goal, alpha)
				end)
			end
		else
			local cam = Rise.GetCamera()
			if cam then
				local goal = CFrame.lookAt(cam.CFrame.Position, aimPos)
				pcall(function()
					cam.CFrame = cam.CFrame:Lerp(goal, alpha)
				end)
			end
		end
	end,
}

Rise.Features["Trigger Bot"] = {
	Tick = function(mod, dt)
		mod._nextSwing = mod._nextSwing or 0
		local now = os.clock()
		if now < mod._nextSwing then
			return
		end
		local range = (Rise.Val(mod, "Range", 12) or 12) + Rise.ReachExtra()
		local centreFov = Rise.Val(mod, "Centre FOV", 10) or 10
		local target = Rise.NearestEnemy(range, centreFov * 2, false)
		if target == nil then
			return
		end
		local chance = Rise.Val(mod, "Hit Chance", 100) or 100
		if math.random(1, 100) > chance then
			return
		end
		maybeCrit()
		if Rise.Swing() then
			onHitTarget(target.Player)
		end
		local cps = Rise.Val(mod, "CPS", 8) or 8
		mod._nextSwing = now + (1 / math.max(1, cps * Rise.TimerMult()))
	end,
}

Rise.Features["Left Clicker"] = {
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		if now < mod._next then
			return
		end
		if Rise.Val(mod, "Hold Mouse To Click", false) then
			local uis = Rise.UserInputService
			local pressed = false
			if uis then
				pcall(function()
					pressed = uis:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
				end)
			end
			if not pressed then
				return
			end
		end
		Rise.Swing()
		local cps = Rise.Val(mod, "CPS", 10) or 10
		mod._next = now + (1 / math.max(1, cps * Rise.TimerMult()))
	end,
}

Rise.Features["Right Clicker"] = {
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		if now < mod._next then
			return
		end
		Rise.RightSwing()
		local cps = Rise.Val(mod, "CPS", 8) or 8
		mod._next = now + (1 / math.max(1, cps * Rise.TimerMult()))
	end,
}

Rise.Features["Velocity"] = {
	Tick = function(mod, dt)
		local char, hum, root = Rise.GetCharacter()
		if root == nil or hum == nil then
			return
		end
		if Rise.Val(mod, "Only While Grounded", true) then
			local grounded = false
			pcall(function()
				grounded = hum.FloorMaterial ~= Enum.Material.Air
			end)
			if not grounded then
				return
			end
		end
		local vel = root.AssemblyLinearVelocity
		if vel == nil then
			return
		end
		local horiz = Vector3.new(vel.X, 0, vel.Z)
		if horiz.Magnitude > 35 then
			local hPct = Rise.Val(mod, "Horizontal", 50) or 50
			local vPct = Rise.Val(mod, "Vertical", 50) or 50
			local newVel = Vector3.new(vel.X * (1 - hPct / 100), vel.Y, vel.Z * (1 - hPct / 100))
			if vel.Y > 0 then
				newVel = Vector3.new(newVel.X, vel.Y * (1 - vPct / 100), newVel.Z)
			end
			root.AssemblyLinearVelocity = newVel
		end
	end,
}

Rise.Features["Criticals"] = {}
Rise.Features["Reach"] = {}
Rise.Features["W-Tap"] = {}
Rise.Features["Hit Select"] = {}
Rise.Features["Back Track"] = {}
Rise.Features["Keep Range"] = {
	Tick = function(mod, dt)
		local char, hum, root = Rise.GetCharacter()
		if root == nil or R.CurrentTarget == nil then
			return
		end
		local tRoot = enemyRoot(R.CurrentTarget)
		if tRoot == nil then
			return
		end
		local minRange = Rise.Val(mod, "Min Range", 7) or 7
		local dist = (tRoot.Position - root.Position).Magnitude
		if dist < minRange then
			local vel = root.AssemblyLinearVelocity
			local toTarget = (tRoot.Position - root.Position)
			toTarget = Vector3.new(toTarget.X, 0, toTarget.Z)
			if toTarget.Magnitude > 0.01 then
				local unit = toTarget.Unit
				local toward = vel.X * unit.X + vel.Z * unit.Z
				if toward > 0 then
					root.AssemblyLinearVelocity = Vector3.new(vel.X - unit.X * toward, vel.Y, vel.Z - unit.Z * toward)
				end
			end
		end
	end,
}
Rise.Features["Critical Assist"] = {}

-- Movement features -----------------------------------------------------------

local function speedFeature()
	return {
		OnEnable = function(mod)
			if R.Original.WalkSpeed == nil then
				Rise.CaptureOriginals()
			end
		end,
		OnDisable = function(mod)
			Rise.RestoreSpeed()
		end,
	}
end

Rise.Features["Sprint"] = speedFeature()
Rise.Features["Speed"] = speedFeature()
Rise.Features["No Slow"] = speedFeature()

local function flyParts()
	local _, _, root = Rise.GetCharacter()
	if root == nil then
		return nil, nil
	end
	local gyro = root:FindFirstChild("RiseFlyGyro")
	local vel = root:FindFirstChild("RiseFlyVelocity")
	return gyro, vel
end

Rise.Features["Flight"] = {
	OnEnable = function(mod)
		local char, hum, root = Rise.GetCharacter()
		if root == nil then
			return
		end
		local mode = Rise.Val(mod, "Mode", "BodyVelocity") or "BodyVelocity"
		if mode == "BodyVelocity" then
			local gyro, vel = flyParts()
			if gyro == nil then
				gyro = Instance.new("BodyGyro")
				gyro.Name = "RiseFlyGyro"
				gyro.MaxForce = Vector3.new(1e6, 1e6, 1e6)
				gyro.P = 1000
				gyro.D = 50
				gyro.Parent = root
			end
			if vel == nil then
				vel = Instance.new("BodyVelocity")
				vel.Name = "RiseFlyVelocity"
				vel.MaxForce = Vector3.new(1e6, 1e6, 1e6)
				vel.Parent = root
			end
			if hum then
				hum.PlatformStand = true
			end
		end
	end,
	OnDisable = function(mod)
		local gyro, vel = flyParts()
		if gyro then
			gyro:Destroy()
		end
		if vel then
			vel:Destroy()
		end
		local _, hum, root = Rise.GetCharacter()
		if hum then
			hum.PlatformStand = false
		end
		if root then
			root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		end
	end,
	Tick = function(mod, dt)
		local char, hum, root = Rise.GetCharacter()
		if root == nil or hum == nil then
			return
		end
		local cam = Rise.GetCamera()
		local look = cam and cam.CFrame.LookVector or root.CFrame.LookVector
		local right = cam and cam.CFrame.RightVector or root.CFrame.RightVector
		local move = Vector3.new(0, 0, 0)
		if keyDown("KeyW") then
			move = move + Vector3.new(look.X, 0, look.Z)
		end
		if keyDown("KeyS") then
			move = move - Vector3.new(look.X, 0, look.Z)
		end
		if keyDown("KeyA") then
			move = move - Vector3.new(right.X, 0, right.Z)
		end
		if keyDown("KeyD") then
			move = move + Vector3.new(right.X, 0, right.Z)
		end
		if keyDown("Space") then
			move = move + Vector3.new(0, 1, 0)
		end
		if keyDown("LeftControl") or keyDown("KeyC") then
			move = move + Vector3.new(0, -1, 0)
		end
		if move.Magnitude > 0.01 then
			move = move.Unit
		end
		local speed = Rise.Val(mod, "Speed", 50) or 50
		local mode = Rise.Val(mod, "Mode", "BodyVelocity") or "BodyVelocity"
		if mode == "CFrame" then
			hum.PlatformStand = true
			root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
			root.CFrame = root.CFrame + move * speed * dt
		else
			local gyro, vel = flyParts()
			if gyro then
				gyro.CFrame = root.CFrame
			end
			if vel then
				vel.Velocity = move * speed
			end
			hum.PlatformStand = true
		end
	end,
}

Rise.Features["No Fall"] = {
	Tick = function(mod, dt)
		local _, _, root = Rise.GetCharacter()
		if root == nil then
			return
		end
		local vel = root.AssemblyLinearVelocity
		local maxFall = Rise.Val(mod, "Max Fall Speed", 45) or 45
		if vel.Y < -maxFall then
			root.AssemblyLinearVelocity = Vector3.new(vel.X, -maxFall, vel.Z)
		end
	end,
}

Rise.Features["Step"] = {
	OnEnable = function(mod)
		local _, hum = Rise.GetCharacter()
		if hum then
			if R.Original.HipHeight == nil then
				Rise.CaptureOriginals()
			end
			hum.HipHeight = (R.Original.HipHeight or hum.HipHeight) + (Rise.Val(mod, "Height", 1) or 1)
		end
	end,
	OnDisable = function(mod)
		local _, hum = Rise.GetCharacter()
		if hum and R.Original.HipHeight ~= nil then
			hum.HipHeight = R.Original.HipHeight
		end
	end,
	Tick = function(mod, dt)
		local _, hum = Rise.GetCharacter()
		if hum and R.Original.HipHeight ~= nil then
			local want = R.Original.HipHeight + (Rise.Val(mod, "Height", 1) or 1)
			if hum.HipHeight ~= want then
				hum.HipHeight = want
			end
		end
	end,
}

Rise.Features["Long Jump"] = {
	Tick = function(mod, dt)
		local char, hum, root = Rise.GetCharacter()
		if hum == nil or root == nil then
			return
		end
		local grounded = false
		pcall(function()
			grounded = hum.FloorMaterial ~= Enum.Material.Air
		end)
		if grounded then
			R.WasGrounded = true
			R.JumpBoosted = false
			return
		end
		if R.WasGrounded and not R.JumpBoosted then
			local vel = root.AssemblyLinearVelocity
			if vel.Y > 0 then
				local dir = hum.MoveDirection
				if dir.Magnitude < 0.1 then
					dir = root.CFrame.LookVector
					dir = Vector3.new(dir.X, 0, dir.Z)
				end
				if dir.Magnitude > 0.01 then
					local power = Rise.Val(mod, "Power", 35) or 35
					root.AssemblyLinearVelocity = Vector3.new(vel.X + dir.Unit.X * power, vel.Y, vel.Z + dir.Unit.Z * power)
					R.JumpBoosted = true
				end
			end
		end
		R.WasGrounded = false
	end,
}

Rise.Features["No Jump Delay"] = {
	Tick = function(mod, dt)
		local _, hum = Rise.GetCharacter()
		if hum == nil then
			return
		end
		if keyDown("Space") then
			local grounded = false
			pcall(function()
				grounded = hum.FloorMaterial ~= Enum.Material.Air
			end)
			if grounded then
				pcall(function()
					hum.Jump = true
				end)
			end
		end
	end,
}

Rise.Features["Phase"] = {
	OnEnable = function(mod)
		R.PhaseParts = {}
		local char = select(1, Rise.GetCharacter())
		if char == nil then
			return
		end
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") then
				R.PhaseParts[part] = part.CanCollide
				part.CanCollide = false
			end
		end
	end,
	OnDisable = function(mod)
		for part, was in pairs(R.PhaseParts) do
			pcall(function()
				part.CanCollide = was
			end)
		end
		R.PhaseParts = {}
	end,
	Tick = function(mod, dt)
		local char = select(1, Rise.GetCharacter())
		if char == nil then
			return
		end
		for _, part in ipairs(char:GetDescendants()) do
			if part:IsA("BasePart") and part.CanCollide then
				if R.PhaseParts[part] == nil then
					R.PhaseParts[part] = true
				end
				part.CanCollide = false
			end
		end
	end,
}

Rise.Features["Anti Void"] = {
	Tick = function(mod, dt)
		local char, hum, root = Rise.GetCharacter()
		if hum == nil or root == nil then
			return
		end
		local grounded = false
		pcall(function()
			grounded = hum.FloorMaterial ~= Enum.Material.Air
		end)
		local vel = root.AssemblyLinearVelocity
		if grounded and math.abs(vel.Y) < 5 then
			R.LastGroundPos = root.Position
			return
		end
		if R.LastGroundPos == nil then
			return
		end
		local height = Rise.Val(mod, "Height", 20) or 20
		if root.Position.Y < R.LastGroundPos.Y - height then
			local now = os.clock()
			if now < (R._nextCatch or 0) then
				return
			end
			R._nextCatch = now + 1
			if Rise.Val(mod, "Pearl Clutch", false) then
				local tool, held = Rise.FindTool({ "pearl" })
				if tool then
					if not held then
						equipTool(tool)
					end
					local cam = Rise.GetCamera()
					if cam then
						pcall(function()
							cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + Vector3.new(0, -10, 0))
						end)
					end
					pcall(function()
						tool:Activate()
					end)
					return
				end
			end
			root.CFrame = CFrame.new(R.LastGroundPos + Vector3.new(0, 3, 0))
			root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		end
	end,
}

Rise.Features["Target Strafe"] = {
	Tick = function(mod, dt)
		local _, hum, root = Rise.GetCharacter()
		if root == nil or hum == nil then
			return
		end
		local targetPlayer = R.CurrentTarget
		if targetPlayer == nil then
			local nearest = Rise.NearestEnemy(Rise.Val(mod, "Radius", 8) + 8, 360, true)
			if nearest then
				targetPlayer = nearest.Player
			end
		end
		local tRoot = enemyRoot(targetPlayer)
		if tRoot == nil then
			return
		end
		local radius = Rise.Val(mod, "Radius", 8) or 8
		local toMe = Vector3.new(root.Position.X - tRoot.Position.X, 0, root.Position.Z - tRoot.Position.Z)
		local dist = toMe.Magnitude
		if dist < 0.1 then
			return
		end
		local radial = toMe.Unit
		local tangent = Vector3.new(-radial.Z, 0, radial.X)
		local dirName = Rise.Val(mod, "Direction", "Clockwise") or "Clockwise"
		if dirName == "Counter-Clockwise" then
			tangent = -tangent
		end
		local speed = math.max(hum.WalkSpeed or 16, 16)
		local radialCorrection = Rise.Clamp(dist - radius, -12, 12)
		local vel = root.AssemblyLinearVelocity
		local horiz = tangent * speed + radial * radialCorrection * -1
		root.AssemblyLinearVelocity = Vector3.new(horiz.X, vel.Y, horiz.Z)
	end,
}

Rise.Features["Timer"] = {}

-- Master feature ticks ---------------------------------------------------------

function Rise.FeaturesTick(dt)
	dt = dt or 0.016
	recordHistory(os.clock())
	applySpeed()
	for _, mod in ipairs(Rise.Modules) do
		if mod.Enabled and Rise.Features[mod.Name] and Rise.Features[mod.Name].Tick then
			local ok, err = pcall(Rise.Features[mod.Name].Tick, mod, dt)
			if not ok and not mod._tickWarned then
				mod._tickWarned = true
				warn("[Rise] " .. mod.Name .. " tick error: " .. tostring(err))
			end
		end
	end
	if Rise.VisualsTick then
		local ok, err = pcall(Rise.VisualsTick, dt)
		if not ok and not R._visualWarned then
			R._visualWarned = true
			warn("[Rise] visuals error: " .. tostring(err))
		end
	end
	if Rise.HudTick then
		pcall(Rise.HudTick, dt)
	end
end

function Rise.FeaturesRender(dt)
	dt = dt or 0.016
	if Rise.IsEnabled("Free Cam") and Rise.FreeCamTick then
		pcall(Rise.FreeCamTick, dt)
	end
	if Rise.IsEnabled("Zoom") and Rise.ZoomTick then
		pcall(Rise.ZoomTick, dt)
	end
	if Rise.IsEnabled("Camera Clip") and Rise.CameraClipTick then
		pcall(Rise.CameraClipTick, dt)
	end
end

-- ===== 04_features_render_utility.lua =====
-- Render visuals, world ESP, utility features --------------------------------

local R = Rise.Runtime

local function destroyVisualEntry(entry)
	if entry == nil then
		return
	end
	for _, inst in ipairs({ entry.Box, entry.NameTag, entry.Highlight, entry.TracerPart, entry.Beam, entry.Att0, entry.Att1 }) do
		if inst then
			pcall(function()
				inst:Destroy()
			end)
		end
	end
end

local function makeLabel(parent, size, offsetY, color)
	local bb = Instance.new("BillboardGui")
	bb.Name = "RiseTag"
	bb.Size = size
	bb.StudsOffset = Vector3.new(0, offsetY, 0)
	bb.AlwaysOnTop = true
	if parent then
		bb.Parent = parent
	end
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = color or Color3.fromRGB(255, 255, 255)
	label.TextStrokeTransparency = 0.2
	label.Parent = bb
	return bb, label
end

local function visualsActive()
	return Rise.IsEnabled("ESP") or Rise.IsEnabled("Name Tags") or Rise.IsEnabled("Chams") or Rise.IsEnabled("Tracers")
end

function Rise.VisualsTick(dt)
	if not visualsActive() then
		for plr, entry in pairs(R.Visuals) do
			destroyVisualEntry(entry)
			R.Visuals[plr] = nil
		end
		R.WorldVisualsTickCleanup = true
	else
		R.WorldVisualsTickCleanup = false
	end

	local _, _, myRoot = Rise.GetCharacter()
	local cam = Rise.GetCamera()

	if visualsActive() and Rise.Players ~= nil and myRoot ~= nil then
		local ok, list = pcall(function()
			return Rise.Players:GetPlayers()
		end)
		if ok and type(list) == "table" then
			local seen = {}
			for _, plr in ipairs(list) do
				if plr ~= Rise.LocalPlayer and (Rise.IsEnemy(plr) or Rise.IsFriend(plr)) then
					seen[plr] = true
					local char = plr.Character
					local hum = char and char:FindFirstChildOfClass("Humanoid") or nil
					local root = char and char:FindFirstChild("HumanoidRootPart") or nil
					if char and hum and root and hum.Health > 0 then
						local dist = (root.Position - myRoot.Position).Magnitude
						local friend = Rise.IsFriend(plr)
						local entry = R.Visuals[plr]
						if entry == nil then
							entry = {}
							R.Visuals[plr] = entry
						end

						-- ESP 2D box
						if Rise.IsEnabled("ESP") and dist <= (Rise.Val("ESP", "Max Distance", 300) or 300) then
							if entry.Box == nil then
								local bb = Instance.new("BillboardGui")
								bb.Name = "RiseESP"
								bb.Size = UDim2.fromOffset(90, 130)
								bb.AlwaysOnTop = true
								bb.Parent = char
								local frame = Instance.new("Frame")
								frame.BackgroundTransparency = 1
								frame.Size = UDim2.fromScale(1, 1)
								frame.Parent = bb
								local stroke = Instance.new("UIStroke")
								stroke.Thickness = 1
								stroke.Parent = frame
								entry.Box = bb
								entry.BoxFrame = frame
								entry.BoxStroke = stroke
							end
							local color = friend and (Rise.Val("ESP", "Friends Color", Color3.fromRGB(80, 255, 120))) or (Rise.Val("ESP", "Enemy Color", Color3.fromRGB(255, 70, 70)))
							pcall(function()
								entry.Box.Enabled = Rise.Val("ESP", "Box", true)
								entry.BoxFrame.BackgroundColor3 = color
								entry.BoxFrame.BackgroundTransparency = Rise.Val("ESP", "Fill", false) and 0.65 or 1
								entry.BoxStroke.Color = color
								entry.BoxStroke.Enabled = Rise.Val("ESP", "Box", true)
							end)
						elseif entry.Box then
							pcall(function()
								entry.Box.Enabled = false
							end)
						end

						-- Name tags
						if Rise.IsEnabled("Name Tags") and dist <= (Rise.Val("Name Tags", "Max Distance", 200) or 200) then
							if entry.NameTag == nil then
								local bb, label = makeLabel(char, UDim2.fromOffset(160, 46), 2.9, Color3.fromRGB(255, 255, 255))
								entry.NameTag = bb
								entry.NameLabel = label
								local barBg = Instance.new("Frame")
								barBg.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
								barBg.BackgroundTransparency = 0.35
								barBg.BorderSizePixel = 0
								barBg.Position = UDim2.new(0.2, 0, 0.78, 0)
								barBg.Size = UDim2.new(0.6, 0, 0, 5)
								barBg.Parent = bb
								entry.HealthBar = barBg
								local bar = Instance.new("Frame")
								bar.BackgroundColor3 = Color3.fromRGB(80, 255, 100)
								bar.BorderSizePixel = 0
								bar.Size = UDim2.fromScale(1, 1)
								bar.Parent = barBg
								entry.HealthFill = bar
							end
							local text = plr.DisplayName and plr.DisplayName ~= "" and plr.DisplayName or plr.Name
							if Rise.Val("Name Tags", "Show Health", true) then
								text = text .. "  " .. tostring(math.ceil(hum.Health))
							end
							if Rise.Val("Name Tags", "Show Distance", true) then
								text = text .. "  " .. tostring(math.floor(dist)) .. "m"
							end
							pcall(function()
								entry.NameTag.Enabled = true
								entry.NameLabel.Text = text
								entry.NameLabel.TextColor3 = friend and Color3.fromRGB(120, 255, 150) or Color3.fromRGB(255, 255, 255)
								local pct = hum.MaxHealth > 0 and Rise.Clamp(hum.Health / hum.MaxHealth, 0, 1) or 0
								entry.HealthBar.Visible = Rise.Val("Name Tags", "Show Health", true)
								entry.HealthFill.Size = UDim2.fromScale(pct, 1)
								entry.HealthFill.BackgroundColor3 = Color3.fromRGB(255 - math.floor(pct * 160), 80 + math.floor(pct * 160), 90)
							end)
						elseif entry.NameTag then
							pcall(function()
								entry.NameTag.Enabled = false
							end)
						end

						-- Chams
						if Rise.IsEnabled("Chams") and dist <= 300 then
							if entry.Highlight == nil then
								local hl = Instance.new("Highlight")
								hl.Name = "RiseChams"
								entry.Highlight = hl
								hl.Parent = char
							end
							pcall(function()
								entry.Highlight.FillColor = Rise.Val("Chams", "Color", Color3.fromRGB(70, 140, 255))
								entry.Highlight.OutlineColor = Rise.Val("Chams", "Color", Color3.fromRGB(70, 140, 255))
								entry.Highlight.FillTransparency = Rise.Val("Chams", "Fill Transparency", 0.4)
								entry.Highlight.OutlineTransparency = 0
								entry.Highlight.Enabled = true
							end)
						elseif entry.Highlight then
							pcall(function()
								entry.Highlight.Enabled = false
							end)
						end

						-- Tracers (Beam camera -> player)
						if Rise.IsEnabled("Tracers") and dist <= (Rise.Val("Tracers", "Max Distance", 300) or 300) and cam then
							if entry.TracerPart == nil then
								local okMake = pcall(function()
									local part = Instance.new("Part")
									part.Name = "RiseTracer"
									part.Anchored = true
									part.CanCollide = false
									part.Transparency = 1
									part.Size = Vector3.new(1, 1, 1)
									part.Parent = Rise.Workspace
									local att0 = Instance.new("Attachment")
									att0.Parent = part
									local att1 = Instance.new("Attachment")
									att1.Parent = root
									local beam = Instance.new("Beam")
									beam.Attachment0 = att0
									beam.Attachment1 = att1
									beam.Width0 = 0.05
									beam.Width1 = 0.05
									beam.FaceCamera = true
									beam.Parent = part
									entry.TracerPart = part
									entry.Att0 = att0
									entry.Att1 = att1
									entry.Beam = beam
								end)
								if not okMake then
									entry.TracerPart = false
								end
							end
							if entry.TracerPart and entry.TracerPart ~= false then
								pcall(function()
									entry.TracerPart.CFrame = CFrame.new(cam.CFrame.Position)
									entry.Beam.Color = ColorSequence.new(Rise.Val("Tracers", "Color", Color3.fromRGB(255, 255, 255)))
									entry.Beam.Enabled = true
								end)
							end
						elseif entry.Beam then
							pcall(function()
								entry.Beam.Enabled = false
							end)
						end
					end
				end
			end
			for plr, entry in pairs(R.Visuals) do
				if not seen[plr] then
					destroyVisualEntry(entry)
					R.Visuals[plr] = nil
				end
			end
		end
	end

	Rise.WorldScanTick(dt)
	Rise.IndicatorsTick(dt, myRoot, cam)
end

-- World scanning (beds, storage, items) ---------------------------------------

local ITEM_KEYWORDS = { "iron", "gold", "diamond", "emerald", "pearl", "fireball", "arrow", "bow ", "snowball", "coin" }

local function rootPartOf(inst)
	if inst == nil then
		return nil
	end
	if inst:IsA("BasePart") then
		return inst
	end
	if inst:IsA("Model") then
		local ok, part = pcall(function()
			return inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
		end)
		if ok then
			return part
		end
	end
	return nil
end

local function isInCharacter(inst)
	local ancestor = inst
	while ancestor do
		local parent = ancestor.Parent
		if parent == nil then
			return false
		end
		if parent:IsA("Model") then
			local ok, hum = pcall(function()
				return parent:FindFirstChildOfClass("Humanoid")
			end)
			if ok and hum then
				return true
			end
		end
		ancestor = parent
	end
	return false
end

local function scanWorld()
	local beds, storages, items = {}, {}, {}
	local _, _, myRoot = Rise.GetCharacter()
	if myRoot == nil or Rise.Workspace == nil then
		return beds, storages, items
	end
	local ok, descendants = pcall(function()
		return Rise.Workspace:GetDescendants()
	end)
	if not ok or type(descendants) ~= "table" then
		return beds, storages, items
	end
	local checked = 0
	for _, inst in ipairs(descendants) do
		checked = checked + 1
		if checked > 6000 then
			break
		end
		local name = Rise.Lower(inst.Name)
		local isBed = string.find(name, "bed", 1, true) ~= nil and (inst:IsA("Model") or inst:IsA("BasePart"))
		local isStorage = (string.find(name, "chest", 1, true) ~= nil or string.find(name, "storage", 1, true) ~= nil or string.find(name, "vault", 1, true) ~= nil) and (inst:IsA("Model") or inst:IsA("BasePart"))
		local isItem = inst:IsA("Tool")
		if not isItem and inst:IsA("BasePart") and not isBed and not isStorage then
			for _, kw in ipairs(ITEM_KEYWORDS) do
				if string.find(name, kw, 1, true) then
					isItem = true
					break
				end
			end
		end
		if isBed or isStorage or isItem then
			local root = rootPartOf(inst)
			if root and not isInCharacter(inst) then
				local dist = (root.Position - myRoot.Position).Magnitude
				local entry = { Inst = inst, Target = inst, Root = root, Distance = dist, Kind = isBed and "Bed" or (isStorage and "Storage" or "Item") }
				if isBed then
					table.insert(beds, entry)
				elseif isStorage then
					table.insert(storages, entry)
				else
					table.insert(items, entry)
				end
			end
		end
	end
	local function byDist(a, b)
		return a.Distance < b.Distance
	end
	table.sort(beds, byDist)
	table.sort(storages, byDist)
	table.sort(items, byDist)
	return beds, storages, items
end

Rise.ScanWorld = scanWorld

function Rise.NearestBed(range)
	if R.BedList == nil or (os.clock() - (R.BedScannedAt or 0)) > 1 then
		R.BedList = scanWorld()
		R.BedScannedAt = os.clock()
	end
	for _, bed in ipairs(R.BedList) do
		if bed.Distance <= (range or math.huge) then
			return bed
		end
	end
	return nil
end

local function worldVisual(entry, color, labelText)
	local key = entry.Inst
	local visual = R.WorldVisuals[key]
	if visual == nil then
		visual = {}
		R.WorldVisuals[key] = visual
		pcall(function()
			local hl = Instance.new("Highlight")
			hl.Name = "RiseWorldESP"
			hl.FillColor = color
			hl.OutlineColor = color
			hl.FillTransparency = 0.5
			hl.OutlineTransparency = 0
			hl.Parent = entry.Target
			visual.Highlight = hl
			local bb = Instance.new("BillboardGui")
			bb.Name = "RiseWorldLabel"
			bb.Size = UDim2.fromOffset(120, 36)
			bb.StudsOffset = Vector3.new(0, 2.2, 0)
			bb.AlwaysOnTop = true
			bb.Parent = entry.Target
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.Font = Enum.Font.GothamBold
			label.TextSize = 13
			label.TextColor3 = color
			label.TextStrokeTransparency = 0.3
			label.Parent = bb
			visual.Billboard = bb
			visual.Label = label
		end)
	end
	if visual.Label then
		pcall(function()
			visual.Label.Text = labelText
			visual.Label.TextColor3 = color
			if visual.Highlight then
				visual.Highlight.FillColor = color
				visual.Highlight.OutlineColor = color
			end
		end)
	end
	return visual
end

function Rise.WorldScanTick(dt)
	local now = os.clock()
	local needBeds = Rise.IsEnabled("Bed ESP")
	local needStorage = Rise.IsEnabled("Storage ESP")
	local needItems = Rise.IsEnabled("Item ESP") or Rise.IsEnabled("Breaker") or Rise.IsEnabled("Bed Plates")
	if not (needBeds or needStorage or needItems) then
		if R.WorldVisualsTickCleanup and next(R.WorldVisuals) ~= nil then
			for key, visual in pairs(R.WorldVisuals) do
				if visual.Highlight then
					pcall(function()
						visual.Highlight:Destroy()
					end)
				end
				if visual.Billboard then
					pcall(function()
						visual.Billboard:Destroy()
					end)
				end
				R.WorldVisuals[key] = nil
			end
		end
		return
	end
	if now - R.LastWorldScan < 0.75 then
		return
	end
	R.LastWorldScan = now
	local beds, storages, items = scanWorld()
	R.BedList = beds
	R.BedScannedAt = now
	local alive = {}
	local function show(list, enabled, maxDist, limit, colorSetting, kindName)
		if not enabled then
			return
		end
		local shown = 0
		for _, entry in ipairs(list) do
			if shown >= limit then
				break
			end
			local maxD = Rise.Val(kindName, "Max Distance", 200) or 200
			if entry.Distance <= maxD then
				shown = shown + 1
				alive[entry.Inst] = true
				local color = Rise.Val(kindName, colorSetting, Color3.fromRGB(255, 255, 255))
				worldVisual(entry, color, entry.Inst.Name .. "  " .. tostring(math.floor(entry.Distance)) .. "m")
			end
		end
	end
	if needBeds then
		show(beds, true, nil, 12, "Color", "Bed ESP")
	end
	if needStorage then
		show(storages, true, nil, 20, "Color", "Storage ESP")
	end
	if needItems then
		local shown = 0
		for _, entry in ipairs(items) do
			if shown >= 40 then
				break
			end
			local maxD = Rise.Val("Item ESP", "Max Distance", 100) or 100
			if Rise.IsEnabled("Item ESP") and entry.Distance <= maxD then
				shown = shown + 1
				alive[entry.Inst] = true
				worldVisual(entry, Color3.fromRGB(255, 220, 100), entry.Inst.Name .. "  " .. tostring(math.floor(entry.Distance)) .. "m")
			end
		end
	end
	for key, visual in pairs(R.WorldVisuals) do
		local instAlive = alive[key]
		local parentGone = key.Parent == nil
		if not instAlive or parentGone then
			if visual.Highlight then
				pcall(function()
					visual.Highlight:Destroy()
				end)
			end
			if visual.Billboard then
				pcall(function()
					visual.Billboard:Destroy()
				end)
			end
			R.WorldVisuals[key] = nil
		end
	end
end

-- Bed plates -------------------------------------------------------------------

local HARDNESS = {
	wool = 1, cloth = 1, ["leather"] = 1,
	wood = 2, plank = 2, oak = 2,
	clay = 3, sandstone = 3, sand = 3,
	stone = 4, cobble = 4, brick = 4,
	iron = 5, metal = 5,
	diamond = 6,
	obsidian = 7, endstone = 8,
}

function Rise.ComputeBedPlates()
	local range = Rise.Val("Bed Plates", "Range", 40) or 40
	local bed = Rise.NearestBed(range)
	if bed == nil or Rise.Workspace == nil then
		R.BedPlatesText = nil
		return
	end
	local center = bed.Root.Position
	local ok, descendants = pcall(function()
		return Rise.Workspace:GetDescendants()
	end)
	if not ok or type(descendants) ~= "table" then
		R.BedPlatesText = nil
		return
	end
	local counts = {}
	local checked = 0
	for _, inst in ipairs(descendants) do
		checked = checked + 1
		if checked > 6000 then
			break
		end
		if inst:IsA("BasePart") and inst ~= bed.Root and not isInCharacter(inst) then
			if (inst.Position - center).Magnitude <= 7 then
				counts[inst.Name] = (counts[inst.Name] or 0) + 1
			end
		end
	end
	local weakestName, weakestScore, weakestCount = nil, math.huge, 0
	for name, count in pairs(counts) do
		local lower = Rise.Lower(name)
		if not string.find(lower, "bed", 1, true) then
			local score = 9
			for kw, hardness in pairs(HARDNESS) do
				if string.find(lower, kw, 1, true) then
					score = hardness
					break
				end
			end
			if score < weakestScore then
				weakestScore = score
				weakestName = name
				weakestCount = count
			end
		end
	end
	if weakestName then
		R.BedPlatesText = "Bed Plates: " .. weakestName .. " x" .. tostring(weakestCount) .. "  " .. tostring(math.floor(bed.Distance)) .. "m"
	else
		R.BedPlatesText = "Bed Plates: exposed  " .. tostring(math.floor(bed.Distance)) .. "m"
	end
end

-- Indicators -------------------------------------------------------------------

function Rise.IndicatorsTick(dt, myRoot, cam)
	if not Rise.IsEnabled("Indicators") or Rise.ScreenGui == nil or myRoot == nil or cam == nil then
		for _, label in pairs(R.Indicators) do
			pcall(function()
				label.Visible = false
			end)
		end
		return
	end
	local maxDist = Rise.Val("Indicators", "Max Distance", 300) or 300
	local enemies = Rise.GetEnemies(maxDist)
	local guiSize = Vector2.new(800, 600)
	pcall(function()
		guiSize = cam.ViewportSize
	end)
	local center = Vector2.new(guiSize.X / 2, guiSize.Y / 2)
	pcall(function()
		guiSize = Rise.ScreenGui.AbsoluteSize
		center = Vector2.new(guiSize.X / 2, guiSize.Y / 2)
	end)
	local used = {}
	for _, e in ipairs(enemies) do
		local onScreen = false
		local vp = nil
		pcall(function()
			vp = cam:WorldToViewportPoint(e.Root.Position)
		end)
		if vp and vp.Z > 0 and vp.X >= 0 and vp.X <= guiSize.X and vp.Y >= 0 and vp.Y <= guiSize.Y then
			onScreen = true
		end
		if not onScreen then
			used[e.Player] = true
			local label = R.Indicators[e.Player]
			if label == nil then
				label = Instance.new("TextLabel")
				label.Name = "RiseIndicator"
				label.BackgroundTransparency = 1
				label.Size = UDim2.fromOffset(26, 22)
				label.Font = Enum.Font.GothamBold
				label.TextSize = 18
				label.Text = "^"
				label.ZIndex = 40
				label.Parent = Rise.ScreenGui
				R.Indicators[e.Player] = label
			end
			local camSpace = nil
			pcall(function()
				camSpace = cam.CFrame:VectorToObjectSpace(e.Root.Position - cam.CFrame.Position)
			end)
			local angle = 0
			if camSpace then
				angle = math.deg(math.atan2(camSpace.X, -camSpace.Z))
			end
			local rad = math.rad(angle)
			local margin = 60
			local x = center.X + math.sin(rad) * (center.X - margin)
			local y = center.Y - math.cos(rad) * (center.Y - margin)
			x = Rise.Clamp(x, margin, guiSize.X - margin)
			y = Rise.Clamp(y, margin, guiSize.Y - margin)
			pcall(function()
				label.Position = UDim2.fromOffset(x - 13, y - 11)
				label.Rotation = angle
				label.TextColor3 = Rise.IsFriend(e.Player) and Color3.fromRGB(120, 255, 150) or (Rise.Theme and Rise.Theme.Accent or Color3.fromRGB(255, 255, 255))
				label.Visible = true
			end)
		end
	end
	for plr, label in pairs(R.Indicators) do
		if not used[plr] then
			pcall(function()
				label.Visible = false
			end)
			if not isAlivePlayer(plr) then
				pcall(function()
					label:Destroy()
				end)
				R.Indicators[plr] = nil
			end
		end
	end
end

-- Render features (non-visual ticks) ------------------------------------------

local function storeLighting()
	if R.LightingOrig ~= nil then
		return R.LightingOrig
	end
	local L = Rise.Lighting
	if L == nil then
		return nil
	end
	local orig = { Brightness = L.Brightness, Ambient = L.Ambient, OutdoorAmbient = L.OutdoorAmbient, FogEnd = L.FogEnd, FogStart = L.FogStart, ClockTime = L.ClockTime }
	R.LightingOrig = orig
	return orig
end

local function restoreLighting()
	local L = Rise.Lighting
	local orig = R.LightingOrig
	if L == nil or orig == nil then
		return
	end
	pcall(function()
		L.Brightness = orig.Brightness
		L.Ambient = orig.Ambient
		L.OutdoorAmbient = orig.OutdoorAmbient
		L.FogEnd = orig.FogEnd
		L.FogStart = orig.FogStart
		L.ClockTime = orig.ClockTime
	end)
end

Rise.Features["Interface"] = {
	OnEnable = function(mod)
		if Rise.RefreshHUDVisibility then
			Rise.RefreshHUDVisibility()
		end
	end,
	OnDisable = function(mod)
		if Rise.RefreshHUDVisibility then
			Rise.RefreshHUDVisibility()
		end
	end,
}

Rise.Features["Full Bright"] = {
	OnEnable = function(mod)
		storeLighting()
		local L = Rise.Lighting
		if L then
			pcall(function()
				L.Brightness = Rise.Val(mod, "Brightness", 2) or 2
				L.Ambient = Color3.fromRGB(180, 180, 180)
				L.OutdoorAmbient = Color3.fromRGB(180, 180, 180)
				L.FogEnd = 100000
			end)
		end
	end,
	OnDisable = function(mod)
		if not Rise.IsEnabled("Ambience") then
			restoreLighting()
		end
	end,
	Tick = function(mod, dt)
		local L = Rise.Lighting
		if L then
			pcall(function()
				L.Brightness = Rise.Val(mod, "Brightness", 2) or 2
			end)
		end
	end,
}

Rise.Features["Ambience"] = {
	OnEnable = function(mod)
		storeLighting()
		local L = Rise.Lighting
		if L then
			pcall(function()
				L.ClockTime = Rise.Val(mod, "Time", 14) or 14
				if Rise.Val(mod, "No Fog", true) then
					L.FogEnd = 100000
					L.FogStart = 100000
				end
			end)
		end
	end,
	OnDisable = function(mod)
		if not Rise.IsEnabled("Full Bright") then
			restoreLighting()
		end
	end,
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		if now < mod._next then
			return
		end
		mod._next = now + 1
		local L = Rise.Lighting
		if L then
			pcall(function()
				L.ClockTime = Rise.Val(mod, "Time", 14) or 14
			end)
		end
	end,
}

Rise.Features["Zoom"] = {
	OnEnable = function(mod)
		local cam = Rise.GetCamera()
		if cam and R.Original.FOV == nil then
			R.Original.FOV = cam.FieldOfView
		end
	end,
	OnDisable = function(mod)
		local cam = Rise.GetCamera()
		if cam and R.Original.FOV then
			cam.FieldOfView = R.Original.FOV
		end
	end,
}

function Rise.ZoomTick(dt)
	local cam = Rise.GetCamera()
	if cam == nil then
		return
	end
	local mod = Rise.ModulesByName["Zoom"]
	local keyName = mod and Rise.Val(mod, "Key", "KeyE") or "KeyE"
	local down = false
	local uis = Rise.UserInputService
	if uis then
		if Rise.Lower(keyName) == "mousebutton2" then
			pcall(function()
				down = uis:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
			end)
		else
			down = Rise.KeyDown(keyName)
		end
	end
	local target = down and (Rise.Val("Zoom", "Zoom FOV", 30) or 30) or (R.Original.FOV or cam.FieldOfView or 70)
	local alpha = Rise.Clamp(1 - math.exp(-12 * dt), 0, 1)
	cam.FieldOfView = Rise.Lerp(cam.FieldOfView, target, alpha)
end

Rise.Features["Free Cam"] = {
	OnEnable = function(mod)
		local cam = Rise.GetCamera()
		if cam == nil then
			return
		end
		local cf = cam.CFrame
		local look = cf.LookVector
		local yaw = math.atan2(-look.X, -look.Z)
		local pitch = math.asin(Rise.Clamp(look.Y, -1, 1))
		R.FreeCam = {
			Pos = cf.Position,
			Yaw = -yaw,
			Pitch = pitch,
			Type = cam.CameraType,
			Subject = cam.CameraSubject,
		}
		if cf then
			local ok, p2, y2 = pcall(function()
				return cf:ToEulerAnglesYXZ()
			end)
			if ok and p2 ~= nil then
				R.FreeCam.Pitch = -p2
				R.FreeCam.Yaw = y2
			end
		end
		pcall(function()
			cam.CameraType = Enum.CameraType.Scriptable
		end)
	end,
	OnDisable = function(mod)
		local cam = Rise.GetCamera()
		if cam == nil then
			return
		end
		local _, hum, root = Rise.GetCharacter()
		pcall(function()
			if hum then
				cam.CameraSubject = hum
			end
			cam.CameraType = Enum.CameraType.Custom
			if root then
				local back = root.CFrame.LookVector * -12
				cam.CFrame = CFrame.lookAt(root.Position + Vector3.new(0, 3, 0) + back, root.Position + Vector3.new(0, 2, 0))
			end
		end)
		R.FreeCam = nil
	end,
}

function Rise.FreeCamTick(dt)
	local state = R.FreeCam
	local cam = Rise.GetCamera()
	if state == nil or cam == nil then
		return
	end
	local uis = Rise.UserInputService
	if uis then
		local ok, delta = pcall(function()
			return uis:GetMouseDelta()
		end)
		if ok and delta then
			state.Yaw = state.Yaw - (delta.X * 0.0035)
			state.Pitch = Rise.Clamp(state.Pitch - (delta.Y * 0.0035), -1.5, 1.5)
		end
	end
	local mod = Rise.ModulesByName["Free Cam"]
	local speed = mod and (Rise.Val(mod, "Speed", 40) or 40) or 40
	local forward = Vector3.new(-math.sin(state.Yaw), 0, -math.cos(state.Yaw))
	local right = Vector3.new(math.cos(state.Yaw), 0, -math.sin(state.Yaw))
	local move = Vector3.new(0, 0, 0)
	if Rise.KeyDown("KeyW") then
		move = move + forward
	end
	if Rise.KeyDown("KeyS") then
		move = move - forward
	end
	if Rise.KeyDown("KeyA") then
		move = move - right
	end
	if Rise.KeyDown("KeyD") then
		move = move + right
	end
	if Rise.KeyDown("Space") or Rise.KeyDown("KeyE") then
		move = move + Vector3.new(0, 1, 0)
	end
	if Rise.KeyDown("LeftControl") or Rise.KeyDown("KeyQ") then
		move = move + Vector3.new(0, -1, 0)
	end
	state.Pos = state.Pos + move * speed * dt
	pcall(function()
		cam.CFrame = CFrame.new(state.Pos) * CFrame.Angles(-state.Pitch, state.Yaw, 0)
	end)
end

Rise.Features["Camera Clip"] = {}

function Rise.CameraClipTick(dt)
	if not Rise.IsEnabled("Camera Clip") then
		return
	end
	local char, hum, root = Rise.GetCharacter()
	local cam = Rise.GetCamera()
	if char == nil or root == nil or cam == nil then
		return
	end
	pcall(function()
		local headPos = root.Position + Vector3.new(0, 2, 0)
		local camPos = cam.CFrame.Position
		local dir = camPos - headPos
		local dist = dir.Magnitude
		if dist < 2 then
			return
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char }
		local hit = Rise.Workspace:Raycast(headPos, dir, params)
		if hit and hit.Position then
			local hitDist = (hit.Position - headPos).Magnitude
			if hitDist < dist - 1 then
				local newPos = headPos + dir.Unit * math.max(0.5, hitDist - 0.5)
				local look = cam.CFrame.LookVector
				cam.CFrame = CFrame.lookAt(newPos, newPos + look * 10)
			end
		end
	end)
end

Rise.Features["ESP"] = {}
Rise.Features["Name Tags"] = {}
Rise.Features["Tracers"] = {}
Rise.Features["Indicators"] = {}
Rise.Features["Item ESP"] = {}
Rise.Features["Bed ESP"] = {}
Rise.Features["Storage ESP"] = {}
Rise.Features["Chams"] = {}
Rise.Features["Crosshair"] = {}
Rise.Features["Target Info"] = {}

-- Chat sending / Auto GG --------------------------------------------------------

function Rise.SendChat(message)
	local TCS = svc("TextChatService")
	if TCS then
		local ok = pcall(function()
			local channels = TCS:WaitForChild("TextChannels", 2)
			local general = channels and channels:WaitForChild("RBXGeneral", 2)
			if general and general.SendAsync then
				general:SendAsync(message)
				return true
			end
			return false
		end)
		if ok then
			return true
		end
	end
	local RS = svc("ReplicatedStorage")
	if RS then
		local ok = pcall(function()
			local events = RS:WaitForChild("DefaultChatSystemChatEvents", 2)
			local say = events:WaitForChild("SayMessageRequest", 2)
			say:FireServer(message, "All")
			return true
		end)
		if ok then
			return true
		end
	end
	return false
end

local GG_PATTERNS = { "victory", "wins the game", "you win", "game over" }

Rise.Features["Auto GG"] = {
	OnEnable = function(mod)
		local TCS = svc("TextChatService")
		if TCS == nil then
			return
		end
		local conn
		local ok = pcall(function()
			if TCS.MessageReceived then
				conn = TCS.MessageReceived:Connect(function(msg)
					local text = ""
					pcall(function()
						text = msg.Text or ""
					end)
					local lower = Rise.Lower(text)
					for _, pat in ipairs(GG_PATTERNS) do
						if string.find(lower, pat, 1, true) then
							task.spawn(function()
								Rise.Wait(1)
								Rise.SendChat(Rise.Val(mod, "Message", "gg") or "gg")
							end)
							break
						end
					end
				end)
			end
		end)
		if ok and conn then
			mod._chatConn = conn
		end
	end,
	OnDisable = function(mod)
		if mod._chatConn then
			pcall(function()
				mod._chatConn:Disconnect()
			end)
			mod._chatConn = nil
		end
	end,
}

-- ===== 05_features_utility.lua =====
-- Utility features -------------------------------------------------------------

local R = Rise.Runtime

-- Scaffold: resolve BedWars' own placer (same paths cakeware uses) --------------

local BLOCK_KEYWORDS = { "wool", "wood", "plank", "stone", "cobble", "clay", "sandstone", "endstone", "obsidian", "iron", "brick" }

local function scaffoldItemType()
	local char, hum = Rise.GetCharacter()
	local backpack = Rise.LocalPlayer and Rise.LocalPlayer:FindFirstChild("Backpack") or nil
	for _, container in ipairs({ char, backpack }) do
		if container then
			for _, tool in ipairs(container:GetChildren()) do
				if tool:IsA("Tool") then
					local lower = Rise.Lower(tool.Name)
					for _, kw in ipairs(BLOCK_KEYWORDS) do
						if string.find(lower, kw, 1, true) then
							local itemType = nil
							pcall(function()
								itemType = tool:GetAttribute("ItemType")
							end)
							return itemType or tool.Name, tool
						end
					end
				end
			end
		end
	end
	return nil, nil
end

local function resolveScaffoldPlacer()
	if R.ScaffoldPlacer and R.ScaffoldEngine then
		return R.ScaffoldPlacer, R.ScaffoldEngine
	end
	local now = os.clock()
	if now < R.ScaffoldNextRetry then
		return nil, nil
	end
	R.ScaffoldNextRetry = now + 5
	local RS = svc("ReplicatedStorage")
	if RS == nil or Rise.LocalPlayer == nil then
		return nil, nil
	end
	local placer, engine = nil, nil
	local ok = pcall(function()
		local include = RS["rbxts_include"]
		local blockEngineOut = include["node_modules"]["@easy-games"]["block-engine"].out
		engine = require(blockEngineOut).BlockEngine
		local placerClass = require(blockEngineOut.client.placement["block-placer"]).BlockPlacer
		local clientEngine = require(Rise.LocalPlayer.PlayerScripts.TS.lib["block-engine"]["client-block-engine"]).ClientBlockEngine
		placer = placerClass.new(clientEngine, "wool_white")
	end)
	if ok and placer and engine then
		R.ScaffoldPlacer = placer
		R.ScaffoldEngine = engine
		return placer, engine
	end
	if not R.ScaffoldWarned then
		R.ScaffoldWarned = true
		if Rise.Notify then
			pcall(Rise.Notify, "Scaffold", "BedWars block placer not reachable in this build - not placing blocks", 6)
		end
	end
	return nil, nil
end

Rise.Features["Scaffold"] = {
	Tick = function(mod, dt)
		local char, hum, root = Rise.GetCharacter()
		if hum == nil or root == nil then
			return
		end
		local now = os.clock()
		mod._nextPlace = mod._nextPlace or 0
		if now < mod._nextPlace then
			return
		end
		local delayMs = Rise.Val(mod, "Delay", 30) or 30
		mod._nextPlace = now + math.max(0.01, delayMs / 1000)

		if Rise.Val(mod, "Tower", true) and Rise.KeyDown("Space") then
			pcall(function()
				local vel = root.AssemblyLinearVelocity
				root.AssemblyLinearVelocity = Vector3.new(vel.X, 38, vel.Z)
			end)
		end

		local moveDir = hum.MoveDirection
		if moveDir.Magnitude < 0.05 then
			return
		end
		local mode = Rise.Val(mod, "Mode", "Rise") or "Rise"
		if mode == "Legit" then
			-- only place when there is no floor under the spot ahead (sneak-at-edge style)
			local grounded = false
			pcall(function()
				local ahead = root.Position + moveDir * 3
				local params = RaycastParams.new()
				params.FilterType = Enum.RaycastFilterType.Exclude
				params.FilterDescendantsInstances = { char }
				local hit = Rise.Workspace:Raycast(ahead + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0), params)
				grounded = hit ~= nil
			end)
			if grounded then
				return
			end
		end

		local itemType, tool = scaffoldItemType()
		if itemType == nil then
			return
		end
		local placer, engine = resolveScaffoldPlacer()
		if placer == nil then
			return
		end
		local expand = Rise.Val(mod, "Expand", 1) or 1
		local down = 1.5
		if Rise.Val(mod, "Downwards", true) and Rise.KeyDown("LeftShift") then
			down = 4.5
		end
		local pos = root.Position - Vector3.new(0, (hum.HipHeight or 2) + down, 0) + moveDir * (expand * 3)
		pcall(function()
			placer.blockType = itemType
			placer:placeBlock(engine:getBlockPosition(pos))
		end)
	end,
}

Rise.Features["Breaker"] = {
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		if now < mod._next then
			return
		end
		local range = Rise.Val(mod, "Range", 14) or 14
		local bed = Rise.NearestBed(range)
		if bed == nil then
			return
		end
		local cam = Rise.GetCamera()
		if cam then
			pcall(function()
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, bed.Root.Position)
			end)
		end
		Rise.Swing()
		local cps = Rise.Val(mod, "CPS", 10) or 10
		mod._next = now + (1 / math.max(1, cps * Rise.TimerMult()))
	end,
}

Rise.Features["Bed Plates"] = {
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		if now < mod._next then
			return
		end
		mod._next = now + 0.5
		pcall(Rise.ComputeBedPlates)
		if Rise.RefreshBedPlates then
			pcall(Rise.RefreshBedPlates)
		end
	end,
	OnDisable = function(mod)
		R.BedPlatesText = nil
		if Rise.RefreshBedPlates then
			pcall(Rise.RefreshBedPlates)
		end
	end,
}

local TOOL_TIERS = {
	{ "sword" },
	{ "axe" },
	{ "pickaxe", "pick" },
	{ "shear" },
	{ "bow" },
}

Rise.Features["Auto Tool"] = {
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		local scanMs = Rise.Val(mod, "Scan", 200) or 200
		if now < mod._next then
			return
		end
		mod._next = now + scanMs / 1000
		local cam = Rise.GetCamera()
		if cam == nil then
			return
		end
		local hit = nil
		pcall(function()
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			local char = select(1, Rise.GetCharacter())
			params.FilterDescendantsInstances = { char }
			hit = Rise.Workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 30, params)
		end)
		if hit == nil or hit.Instance == nil then
			return
		end
		local name = Rise.Lower(hit.Instance.Name)
		local isBlockish = false
		for _, kw in ipairs(BLOCK_KEYWORDS) do
			if string.find(name, kw, 1, true) then
				isBlockish = true
				break
			end
		end
		if not isBlockish then
			return
		end
		for _, tier in ipairs(TOOL_TIERS) do
			local tool, held = Rise.FindTool(tier)
			if tool then
				if not held then
					local _, hum = Rise.GetCharacter()
					if hum then
						pcall(function()
							hum:EquipTool(tool)
						end)
					end
				end
				return
			end
		end
	end,
}

Rise.Features["Inventory Manager"] = {
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		local interval = Rise.Val(mod, "Interval", 5) or 5
		if now < mod._next then
			return
		end
		mod._next = now + interval
		task.spawn(function()
			local order = { "sword", "wool", "wood", "stone", "axe", "pick", "shear", "bow", "arrow", "pearl", "fireball", "pie", "apple", "stew", "soup" }
			for _, kw in ipairs(order) do
				if not Rise.IsEnabled("Inventory Manager") then
					return
				end
				local tool, held = Rise.FindTool({ kw })
				if tool and not held then
					local _, hum = Rise.GetCharacter()
					if hum then
						pcall(function()
							hum:EquipTool(tool)
						end)
					end
					Rise.Wait(0.06)
				end
			end
		end)
	end,
}

Rise.Features["Auto Respawn"] = {
	Tick = function(mod, dt)
		local char, hum = Rise.GetCharacter()
		if hum ~= nil and hum.Health > 0 then
			R.DeathAt = nil
			return
		end
		local now = os.clock()
		if R.DeathAt == nil then
			R.DeathAt = now
			return
		end
		local delay = Rise.Val(mod, "Delay", 3) or 3
		if now - R.DeathAt >= delay then
			R.DeathAt = now + 10
			pcall(function()
				if Rise.LocalPlayer then
					Rise.LocalPlayer:LoadCharacter()
				end
			end)
		end
	end,
}

Rise.Features["Anti AFK"] = {
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		if now < mod._next then
			return
		end
		local interval = Rise.Val(mod, "Interval", 60) or 60
		mod._next = now + interval
		local vu = nil
		pcall(function()
			vu = svc("VirtualUser")
		end)
		local done = false
		if vu then
			done = pcall(function()
				vu:CaptureController()
				vu:Button2Down(0, Vector2.new())
				vu:Button2Up(0, Vector2.new())
			end)
		end
		if not done then
			local _, hum = Rise.GetCharacter()
			if hum then
				pcall(function()
					hum.Jump = true
				end)
			end
		end
	end,
}

Rise.Features["Auto Eat"] = {
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		if now < mod._next then
			return
		end
		local _, hum = Rise.GetCharacter()
		if hum == nil or hum.MaxHealth == nil or hum.MaxHealth <= 0 then
			return
		end
		local pct = hum.Health / hum.MaxHealth * 100
		local threshold = Rise.Val(mod, "Health", 50) or 50
		if pct >= threshold then
			return
		end
		local tool, held = Rise.FindTool({ "pie", "food", "apple", "stew", "soup", "melon", "bread", "cookie", "cake", "chocolate" })
		if tool then
			mod._next = now + 2
			if not held then
				local _, h = Rise.GetCharacter()
				if h then
					pcall(function()
						h:EquipTool(tool)
					end)
				end
			end
			pcall(function()
				tool:Activate()
			end)
		end
	end,
}

Rise.Features["Auto Pearl Clutch"] = {
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		if now < mod._next then
			return
		end
		local _, hum, root = Rise.GetCharacter()
		if hum == nil or root == nil then
			return
		end
		local grounded = false
		pcall(function()
			grounded = hum.FloorMaterial ~= Enum.Material.Air
		end)
		if grounded then
			return
		end
		local vel = root.AssemblyLinearVelocity
		local fallSpeed = Rise.Val(mod, "Fall Speed", 70) or 70
		if vel.Y >= -fallSpeed then
			return
		end
		local tool, held = Rise.FindTool({ "pearl" })
		if tool == nil then
			return
		end
		mod._next = now + 3
		if not held then
			pcall(function()
				hum:EquipTool(tool)
			end)
		end
		local cam = Rise.GetCamera()
		if cam then
			pcall(function()
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + Vector3.new(0, -10, 0))
			end)
		end
		pcall(function()
			tool:Activate()
		end)
	end,
}

local STAFF_KEYWORDS = { "admin", "staff", "moderator", "helper", "owner", "developer" }

Rise.Features["Staff Detector"] = {
	Tick = function(mod, dt)
		mod._next = mod._next or 0
		local now = os.clock()
		if now < mod._next then
			return
		end
		mod._next = now + 2
		if Rise.Players == nil then
			return
		end
		local ok, list = pcall(function()
			return Rise.Players:GetPlayers()
		end)
		if not ok or type(list) ~= "table" then
			return
		end
		for _, plr in ipairs(list) do
			if plr ~= Rise.LocalPlayer and not R.StaffSeen[plr] then
				local hay = Rise.Lower(plr.Name) .. " " .. Rise.Lower(plr.DisplayName or "")
				for _, kw in ipairs(STAFF_KEYWORDS) do
					if string.find(hay, kw, 1, true) then
						R.StaffSeen[plr] = true
						if Rise.Val(mod, "Notify", true) and Rise.Notify then
							pcall(Rise.Notify, "Staff Detector", plr.Name .. " looks like staff (" .. kw .. ")", 8)
						end
						break
					end
				end
			end
		end
	end,
}

Rise.Features["Self Destruct"] = {
	OnEnable = function(mod)
		task.spawn(function()
			if Rise.SelfDestruct then
				Rise.SelfDestruct()
			end
		end)
	end,
}

-- ===== 06_gui_window.lua =====
-- Rise ClickGUI -----------------------------------------------------------------
-- Layout follows the modern Rise window: centred dark window, sidebar with the
-- Rise wordmark + nav, category title top-left, pill search top-right, module
-- cards with the name in accent when on and a pill switch on the right.
-- Left-click a switch (or the module bind) toggles; right-click / chevron
-- expands settings inline, like Rise's "right click for settings".

Rise.GUISettings = { Scale = 1, Blur = true, Bind = "RightShift" }
Rise.GUIOpen = false
Rise.GUIPage = "Combat"
Rise.Cards = {}
Rise.Themed = {}
Rise.NavButtons = {}

local function regTheme(inst, role)
	if inst == nil then
		return
	end
	table.insert(Rise.Themed, { Inst = inst, Role = role })
end

local function paintThemed(theme)
	if theme == nil then
		return
	end
	for _, entry in ipairs(Rise.Themed) do
		local inst = entry.Inst
		local role = entry.Role
		pcall(function()
			if role == "Bg" or role == "Sidebar" or role == "Card" or role == "CardHover" or role == "Track" or role == "SwitchOff" then
				inst.BackgroundColor3 = theme[role]
			elseif role == "AccentBg" then
				inst.BackgroundColor3 = theme.Accent
			elseif role == "Text" or role == "Subtle" or role == "AccentText" then
				inst.TextColor3 = role == "AccentText" and theme.Accent or theme[role]
			elseif role == "Border" then
				inst.Color = theme.Border
			end
		end)
	end
end

local function corner(parent, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 6)
	c.Parent = parent
	return c
end

local function stroke(parent, color, transparency)
	local s = Instance.new("UIStroke")
	if color then
		s.Color = color
	end
	s.Thickness = 1
	s.Transparency = transparency or 0.55
	s.Parent = parent
	regTheme(s, "Border")
	return s
end

local function label(parent, text, size, color, bold, alignment)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
	l.TextSize = size or 14
	l.Text = text or ""
	l.TextColor3 = color or Color3.fromRGB(255, 255, 255)
	l.TextXAlignment = alignment or Enum.TextXAlignment.Left
	l.Parent = parent
	regTheme(l, color == nil and "Text" or nil)
	return l
end

local function padding(parent, left, top, right, bottom)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, left or 0)
	p.PaddingTop = UDim.new(0, top or 0)
	p.PaddingRight = UDim.new(0, right or 0)
	p.PaddingBottom = UDim.new(0, bottom or 0)
	p.Parent = parent
	return p
end

local function textButton(parent, text, size, color)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.Font = Rise.FontSemibold
	b.TextSize = size or 14
	b.Text = text or ""
	b.TextColor3 = color or Color3.fromRGB(255, 255, 255)
	b.Parent = parent
	return b
end

Rise.GUIHelpers = { Corner = corner, Stroke = stroke, Label = label, Padding = padding, TextButton = textButton, Reg = regTheme, Paint = paintThemed }

-- Dragging -----------------------------------------------------------------------

function Rise.AddDragHandler(obj, onDragDelta)
	if obj == nil then
		return
	end
	obj.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		if not Rise.GUIOpen then
			return
		end
		local uis = Rise.UserInputService
		if uis == nil then
			return
		end
		local lastPos = nil
		pcall(function()
			lastPos = uis:GetMouseLocation()
		end)
		if lastPos == nil then
			return
		end
		local dragging = true
		local moveConn = uis.InputChanged:Connect(function(inp)
			if not dragging or inp.UserInputType ~= Enum.UserInputType.MouseMovement then
				return
			end
			local nowPos = nil
			pcall(function()
				nowPos = uis:GetMouseLocation()
			end)
			if nowPos == nil then
				return
			end
			onDragDelta(Vector2.new(nowPos.X - lastPos.X, nowPos.Y - lastPos.Y))
			lastPos = nowPos
		end)
		local endConn = uis.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
				pcall(function()
					moveConn:Disconnect()
					endConn:Disconnect()
				end)
			end
		end)
		Rise.Connect(moveConn, function() end)
		Rise.Connect(endConn, function() end)
	end)
end

-- Slider row builder --------------------------------------------------------------

local function buildSliderRow(parent, opts)
	-- opts: Label, Min, Max, Value, Unit, Step, Format, OnChange(value)
	local container = Instance.new("Frame")
	container.BackgroundTransparency = 1
	container.Size = UDim2.new(1, 0, 0, 40)
	container.Parent = parent

	local title = label(container, opts.Label or "", 13, nil, false)
	title.Position = UDim2.fromOffset(10, 2)
	title.Size = UDim2.new(1, -90, 0, 18)

	local valueLabel = label(container, "", 12, nil, false, Enum.TextXAlignment.Right)
	valueLabel.Position = UDim2.new(1, -76, 0, 2)
	valueLabel.Size = UDim2.fromOffset(64, 18)
	regTheme(valueLabel, "Subtle")

	local track = Instance.new("Frame")
	track.BackgroundColor3 = Rise.Theme.SliderTrack
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(10, 26)
	track.Size = UDim2.new(1, -20, 0, 6)
	track.Parent = container
	corner(track, 3)
	regTheme(track, "Track")

	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = Rise.Theme.Accent
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	corner(fill, 3)
	regTheme(fill, "AccentBg")

	local knob = Instance.new("Frame")
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.BorderSizePixel = 0
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	knob.Size = UDim2.fromOffset(12, 12)
	knob.Position = UDim2.fromScale(0, 0.5)
	knob.Parent = track
	corner(knob, 6)

	local step = opts.Step or 1
	local value = opts.Value or opts.Min or 0

	local function paint()
		local pct = 0
		local range = (opts.Max or 1) - (opts.Min or 0)
		if range > 0 then
			pct = Rise.Clamp((value - opts.Min) / range, 0, 1)
		end
		fill.Size = UDim2.fromScale(pct, 1)
		knob.Position = UDim2.fromScale(pct, 0.5)
		local text = Rise.FmtNum(Rise.Round(value, 2))
		if opts.Format then
			text = opts.Format(value)
		end
		if opts.Unit and opts.Unit ~= "" then
			text = text .. " " .. opts.Unit
		end
		valueLabel.Text = text
	end

	local function setFromPct(pct, fire)
		pct = Rise.Clamp(pct, 0, 1)
		local raw = (opts.Min or 0) + pct * ((opts.Max or 1) - (opts.Min or 0))
		local snapped = math.floor(raw / step + 0.5) * step
		snapped = Rise.Clamp(snapped, opts.Min or 0, opts.Max or 1)
		if snapped ~= value then
			value = snapped
			paint()
			if fire and opts.OnChange then
				opts.OnChange(value)
			end
		else
			paint()
			if fire and opts.OnChange then
				opts.OnChange(value)
			end
		end
	end

	local function pctFromMouse()
		local uis = Rise.UserInputService
		if uis == nil then
			return 0
		end
		local mouse = nil
		pcall(function()
			mouse = uis:GetMouseLocation()
		end)
		if mouse == nil or track.AbsoluteSize.X <= 0 then
			return 0
		end
		return (mouse.X - track.AbsolutePosition.X) / track.AbsoluteSize.X
	end

	track.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		setFromPct(pctFromMouse(), true)
		local dragging = true
		local uis = Rise.UserInputService
		if uis == nil then
			return
		end
		local moveConn = uis.InputChanged:Connect(function(inp)
			if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
				setFromPct(pctFromMouse(), true)
			end
		end)
		local endConn = uis.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
				pcall(function()
					moveConn:Disconnect()
					endConn:Disconnect()
				end)
			end
		end)
		Rise.Connect(moveConn, function() end)
		Rise.Connect(endConn, function() end)
	end)

	paint()
	return {
		Frame = container,
		SetValue = function(v, fire)
			value = Rise.Clamp(v, opts.Min or 0, opts.Max or 1)
			paint()
			if fire and opts.OnChange then
				opts.OnChange(value)
			end
		end,
		GetValue = function()
			return value
		end,
		Paint = paint,
	}
end

Rise.BuildSliderRow = buildSliderRow

-- Mini switch ---------------------------------------------------------------------

local function buildSwitch(parent, sizeW, sizeH, initial, onToggle)
	local track = Instance.new("TextButton")
	track.AutoButtonColor = false
	track.Text = ""
	track.Size = UDim2.fromOffset(sizeW or 24, sizeH or 14)
	track.BackgroundColor3 = Rise.Theme.SwitchOff
	track.Parent = parent
	corner(track, math.floor((sizeH or 14) / 2))
	regTheme(track, "SwitchOff")
	local knob = Instance.new("Frame")
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.BorderSizePixel = 0
	knob.Size = UDim2.fromOffset((sizeH or 14) - 4, (sizeH or 14) - 4)
	knob.Position = UDim2.fromOffset(2, 2)
	knob.Parent = track
	corner(knob, 50)
	local state = { On = initial == true }
	local function paint(animate)
		local theme = Rise.Theme
		pcall(function()
			track.BackgroundColor3 = state.On and theme.Accent or theme.SwitchOff
			local targetX = state.On and ((sizeW or 24) - (sizeH or 14) + 2) or 2
			if animate and TweenService then
				Rise.Tween(knob, { Position = UDim2.fromOffset(targetX, 2) }, 0.14)
			else
				knob.Position = UDim2.fromOffset(targetX, 2)
			end
		end)
	end
	paint(false)
	track.MouseButton1Click:Connect(function()
		state.On = not state.On
		paint(true)
		if onToggle then
			onToggle(state.On)
		end
	end)
	return {
		Track = track,
		Knob = knob,
		paint = paint,
		Set = function(v, fire)
			state.On = v == true
			paint(true)
			if fire and onToggle then
				onToggle(state.On)
			end
		end,
		Get = function()
			return state.On
		end,
	}
end

-- Setting rows ---------------------------------------------------------------------

local openDropdown = nil

function Rise.CloseDropdowns()
	if openDropdown then
		pcall(function()
			openDropdown.Visible = false
		end)
		openDropdown = nil
	end
end

local function sliderStep(setting)
	local range = (setting.Max or 1) - (setting.Min or 0)
	if range <= 3 then
		return 0.05
	end
	if range <= 30 then
		return 0.5
	end
	return 1
end

local function buildSettingRow(parent, mod, setting)
	local kind = setting.Kind
	if kind == "Bool" then
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 30)
		row.Parent = parent
		local title = label(row, setting.Name, 13, nil, false)
		title.Position = UDim2.fromOffset(10, 5)
		title.Size = UDim2.new(1, -60, 0, 20)
		local sw = buildSwitch(row, 28, 16, mod.Values[setting.Name] == true, function(on)
			mod.Values[setting.Name] = on
			if mod.Name == "Interface" and Rise.RefreshHUDVisibility then
				Rise.RefreshHUDVisibility()
			end
			if Rise.QueueSave then
				Rise.QueueSave()
			end
		end)
		sw.Track.Position = UDim2.new(1, -38, 0, 7)
		return { Refresh = function() sw.Set(mod.Values[setting.Name] == true, false) end }
	elseif kind == "Slider" then
		local ctl = buildSliderRow(parent, {
			Label = setting.Name,
			Min = setting.Min,
			Max = setting.Max,
			Value = mod.Values[setting.Name],
			Unit = setting.Unit or "",
			Step = setting.Step or sliderStep(setting),
			OnChange = function(v)
				mod.Values[setting.Name] = v
				if mod.Name == "Interface" and Rise.RefreshHUDVisibility then
					Rise.RefreshHUDVisibility()
				end
				if mod.Name == "Crosshair" and Rise.RefreshCrosshair then
					Rise.RefreshCrosshair()
				end
				if Rise.QueueSave then
					Rise.QueueSave()
				end
			end,
		})
		return { Refresh = function() ctl.SetValue(mod.Values[setting.Name], false) end }
	elseif kind == "Dropdown" then
		local container = Instance.new("Frame")
		container.BackgroundTransparency = 1
		container.AutomaticSize = Enum.AutomaticSize.Y
		container.Size = UDim2.new(1, 0, 0, 32)
		container.Parent = parent
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 32)
		row.Parent = container
		local title = label(row, setting.Name, 13, nil, false)
		title.Position = UDim2.fromOffset(10, 6)
		title.Size = UDim2.new(0.55, 0, 0, 20)
		local valueBtn = textButton(row, tostring(mod.Values[setting.Name]), 13, Rise.Theme.Subtle)
		valueBtn.Position = UDim2.new(1, -130, 0, 6)
		valueBtn.Size = UDim2.fromOffset(118, 20)
		local chev = label(row, "v", 12, Rise.Theme.Subtle, true, Enum.TextXAlignment.Center)
		chev.Position = UDim2.new(1, -20, 0, 6)
		chev.Size = UDim2.fromOffset(14, 20)
		regTheme(chev, "Subtle")

		local options = Instance.new("Frame")
		options.BackgroundColor3 = Rise.Theme.CardHover
		options.BorderSizePixel = 0
		options.AutomaticSize = Enum.AutomaticSize.Y
		options.Position = UDim2.fromOffset(10, 32)
		options.Size = UDim2.new(1, -20, 0, 0)
		options.Visible = false
		options.Parent = container
		corner(options, 4)
		regTheme(options, "CardHover")
		local list = Instance.new("UIListLayout")
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = options
		local order = 0
		for _, opt in ipairs(setting.List or {}) do
			order = order + 1
			local btn = textButton(options, tostring(opt), 13, nil)
			btn.Size = UDim2.new(1, 0, 0, 26)
			btn.LayoutOrder = order
			local captured = opt
			btn.MouseButton1Click:Connect(function()
				mod.Values[setting.Name] = captured
				valueBtn.Text = tostring(captured)
				options.Visible = false
				if openDropdown == options then
					openDropdown = nil
				end
				if Rise.QueueSave then
					Rise.QueueSave()
				end
			end)
		end
		valueBtn.MouseButton1Click:Connect(function()
			local was = options.Visible
			Rise.CloseDropdowns()
			options.Visible = not was
			openDropdown = options.Visible and options or nil
		end)
		return {
			Refresh = function()
				valueBtn.Text = tostring(mod.Values[setting.Name])
			end,
		}
	elseif kind == "Color" then
		local container = Instance.new("Frame")
		container.BackgroundTransparency = 1
		container.AutomaticSize = Enum.AutomaticSize.Y
		container.Size = UDim2.new(1, 0, 0, 32)
		container.Parent = parent
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 32)
		row.Parent = container
		local title = label(row, setting.Name, 13, nil, false)
		title.Position = UDim2.fromOffset(10, 6)
		title.Size = UDim2.new(1, -70, 0, 20)
		local swatch = Instance.new("TextButton")
		swatch.AutoButtonColor = false
		swatch.Text = ""
		swatch.Position = UDim2.new(1, -52, 0, 7)
		swatch.Size = UDim2.fromOffset(40, 18)
		swatch.BackgroundColor3 = mod.Values[setting.Name]
		swatch.Parent = row
		corner(swatch, 4)
		stroke(swatch, nil, 0.4)

		local picker = Instance.new("Frame")
		picker.BackgroundTransparency = 1
		picker.AutomaticSize = Enum.AutomaticSize.Y
		picker.Position = UDim2.fromOffset(0, 32)
		picker.Size = UDim2.new(1, 0, 0, 0)
		picker.Visible = false
		picker.Parent = container
		local plist = Instance.new("UIListLayout")
		plist.SortOrder = Enum.SortOrder.LayoutOrder
		plist.Padding = UDim.new(0, 2)
		plist.Parent = picker

		local function applyHSV(h, s, v, fire)
			local col = Color3.fromHSV(h, s, v)
			mod.Values[setting.Name] = col
			swatch.BackgroundColor3 = col
			if fire and Rise.QueueSave then
				Rise.QueueSave()
			end
		end
		local function hsvOf(col)
			local h, s, v = 0, 0, 1
			pcall(function()
				h, s, v = col:ToHSV()
			end)
			return h, s, v
		end
		local h0, s0, v0 = hsvOf(mod.Values[setting.Name])
		local cur = { H = h0, S = s0, V = v0 }
		local function mkSlider(name, key, min, max)
			local ctl = buildSliderRow(picker, {
				Label = name, Min = min, Max = max, Value = cur[key], Unit = "", Step = 0.01,
				OnChange = function(val)
					cur[key] = val
					applyHSV(cur.H, cur.S, cur.V, true)
				end,
			})
			ctl.Frame.LayoutOrder = key == "H" and 1 or (key == "S" and 2 or 3)
			return ctl
		end
		local hSlider = mkSlider("Hue", "H", 0, 1)
		local sSlider = mkSlider("Saturation", "S", 0, 1)
		local vSlider = mkSlider("Value", "V", 0, 1)
		Rise.Connect(swatch.MouseButton1Click, function()
			picker.Visible = not picker.Visible
			if picker.Visible then
				local h, s, v = hsvOf(mod.Values[setting.Name])
				cur = { H = h, S = s, V = v }
				hSlider.SetValue(h, false)
				sSlider.SetValue(s, false)
				vSlider.SetValue(v, false)
			end
		end)
		return {
			Refresh = function()
				swatch.BackgroundColor3 = mod.Values[setting.Name]
			end,
		}
	elseif kind == "Text" then
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 32)
		row.Parent = parent
		local title = label(row, setting.Name, 13, nil, false)
		title.Position = UDim2.fromOffset(10, 6)
		title.Size = UDim2.new(0.4, 0, 0, 20)
		local box = Instance.new("TextBox")
		box.BackgroundColor3 = Rise.Theme.CardHover
		box.BorderSizePixel = 0
		box.Font = Enum.Font.Gotham
		box.TextSize = 13
		box.TextColor3 = Rise.Theme.Text
		box.PlaceholderColor3 = Rise.Theme.Subtle
		box.PlaceholderText = "Type..."
		box.Text = tostring(mod.Values[setting.Name] or "")
		box.Position = UDim2.new(1, -190, 0, 5)
		box.Size = UDim2.fromOffset(178, 22)
		box.Parent = row
		corner(box, 4)
		regTheme(box, "CardHover")
		regTheme(box, "Text")
		box.FocusLost:Connect(function(entered)
			if entered then
				mod.Values[setting.Name] = box.Text
				if Rise.QueueSave then
					Rise.QueueSave()
				end
			end
		end)
		return { Refresh = function() box.Text = tostring(mod.Values[setting.Name] or "") end }
	end
	return { Refresh = function() end }
end

local function buildBindRow(parent, mod)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 30)
	row.Parent = parent
	local title = label(row, "Bind", 13, nil, false)
	title.Position = UDim2.fromOffset(10, 5)
	title.Size = UDim2.new(1, -110, 0, 20)
	local btn = textButton(row, shortKey(mod.Bind), 12, Rise.Theme.Subtle)
	btn.Position = UDim2.new(1, -96, 0, 5)
	btn.Size = UDim2.fromOffset(84, 20)
	btn.BackgroundTransparency = 0
	btn.BackgroundColor3 = Rise.Theme.CardHover
	corner(btn, 4)
	regTheme(btn, "CardHover")
	local function paint()
		btn.Text = (Rise.CapturingBind and Rise.CapturingBind.Mod == mod) and "..." or shortKey(mod.Bind)
	end
	btn.MouseButton1Click:Connect(function()
		Rise.CapturingBind = { Mod = mod, Paint = paint }
		paint()
	end)
	btn.MouseButton2Click:Connect(function()
		mod.Bind = nil
		paint()
		if Rise.QueueSave then
			Rise.QueueSave()
		end
	end)
	return { Refresh = paint, Paint = paint }
end

function shortKey(name)
	if name == nil or name == "" then
		return "None"
	end
	local s = tostring(name)
	s = string.gsub(s, "^Key", "")
	s = string.gsub(s, "^MouseButton", "Mouse")
	return s
end
Rise.ShortKey = shortKey

-- Module cards ---------------------------------------------------------------------

local function paintCard(card)
	local mod = card.Mod
	local theme = Rise.Theme
	pcall(function()
		card.NameLabel.TextColor3 = mod.Enabled and theme.Accent or theme.Text
		card.SwitchTrack.BackgroundColor3 = mod.Enabled and theme.Accent or theme.SwitchOff
		local targetX = mod.Enabled and 15 or 2
		card.Knob.Position = UDim2.fromOffset(targetX, 2)
		card.BindChip.Text = shortKey(mod.Bind)
		card.BindChip.Visible = mod.Bind ~= nil
	end)
end

function Rise.RefreshCard(mod)
	local card = Rise.Cards[mod.Name]
	if card then
		paintCard(card)
	end
end

local function buildModuleCard(parent, mod, layoutOrder)
	local cardFrame = Instance.new("Frame")
	cardFrame.Name = mod.Name
	cardFrame.BackgroundColor3 = Rise.Theme.Card
	cardFrame.BorderSizePixel = 0
	cardFrame.AutomaticSize = Enum.AutomaticSize.Y
	cardFrame.Size = UDim2.new(1, -24, 0, 40)
	cardFrame.LayoutOrder = layoutOrder or 0
	cardFrame.Parent = parent
	corner(cardFrame, 6)
	regTheme(cardFrame, "Card")
	stroke(cardFrame, nil, 0.7)

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 0)
	list.Parent = cardFrame

	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 40)
	header.LayoutOrder = 1
	header.Parent = cardFrame

	local nameLabel = label(header, mod.Name, 14, nil, false)
	nameLabel.Position = UDim2.fromOffset(12, 10)
	nameLabel.Size = UDim2.new(1, -150, 0, 20)

	if mod.Ghost then
		local pill = Instance.new("Frame")
		pill.BackgroundColor3 = Rise.Theme.AccentDark
		pill.BorderSizePixel = 0
		pill.Position = UDim2.new(1, -196, 0, 12)
		pill.Size = UDim2.fromOffset(46, 16)
		pill.Parent = header
		corner(pill, 4)
		regTheme(pill, "AccentBg")
		local pillText = label(pill, "GHOST", 9, Color3.fromRGB(255, 255, 255), true, Enum.TextXAlignment.Center)
		pillText.Size = UDim2.fromScale(1, 1)
		pillText.Position = UDim2.fromOffset(0, 2)
	end

	local bindChip = textButton(header, shortKey(mod.Bind), 11, Rise.Theme.Subtle)
	bindChip.Position = UDim2.new(1, -142, 0, 11)
	bindChip.Size = UDim2.fromOffset(40, 18)
	bindChip.BackgroundColor3 = Rise.Theme.CardHover
	bindChip.Visible = mod.Bind ~= nil
	corner(bindChip, 4)
	regTheme(bindChip, "CardHover")

	local chevron = textButton(header, ">", 14, Rise.Theme.Subtle)
	chevron.Position = UDim2.new(1, -52, 0, 9)
	chevron.Size = UDim2.fromOffset(20, 22)

	local switchTrack = Instance.new("TextButton")
	switchTrack.AutoButtonColor = false
	switchTrack.Text = ""
	switchTrack.Position = UDim2.new(1, -40, 0, 11)
	switchTrack.Size = UDim2.fromOffset(30, 17)
	switchTrack.BackgroundColor3 = Rise.Theme.SwitchOff
	switchTrack.Parent = header
	corner(switchTrack, 9)
	regTheme(switchTrack, "SwitchOff")
	local knob = Instance.new("Frame")
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.BorderSizePixel = 0
	knob.Size = UDim2.fromOffset(13, 13)
	knob.Position = UDim2.fromOffset(2, 2)
	knob.Parent = switchTrack
	corner(knob, 7)

	local settings = Instance.new("Frame")
	settings.BackgroundTransparency = 1
	settings.AutomaticSize = Enum.AutomaticSize.Y
	settings.Size = UDim2.new(1, 0, 0, 0)
	settings.LayoutOrder = 2
	settings.Visible = false
	settings.Parent = cardFrame
	local slist = Instance.new("UIListLayout")
	slist.SortOrder = Enum.SortOrder.LayoutOrder
	slist.Padding = UDim.new(0, 0)
	slist.Parent = settings

	local rows = {}
	table.insert(rows, buildBindRow(settings, mod))
	for _, setting in ipairs(mod.Settings) do
		table.insert(rows, buildSettingRow(settings, mod, setting))
	end

	local card = {
		Mod = mod,
		Frame = cardFrame,
		NameLabel = nameLabel,
		BindChip = bindChip,
		SwitchTrack = switchTrack,
		Knob = knob,
		Settings = settings,
		Chevron = chevron,
		Rows = rows,
		Expanded = false,
	}

	local function setExpanded(on)
		card.Expanded = on
		settings.Visible = on
		pcall(function()
			chevron.Rotation = on and 90 or 0
		end)
	end
	card.SetExpanded = setExpanded

	local function toggleFromCard()
		Rise.SetEnabled(mod, nil)
		paintCard(card)
	end

	switchTrack.MouseButton1Click:Connect(function()
		toggleFromCard()
	end)
	chevron.MouseButton1Click:Connect(function()
		setExpanded(not card.Expanded)
	end)
	nameLabel.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			toggleFromCard()
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			setExpanded(not card.Expanded)
		end
	end)
	header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			setExpanded(not card.Expanded)
		end
	end)
	bindChip.MouseButton1Click:Connect(function()
		Rise.CapturingBind = { Mod = mod, Paint = function() paintCard(card) end }
		if rows[1] and rows[1].Paint then
			rows[1].Paint()
		end
	end)
	bindChip.MouseButton2Click:Connect(function()
		mod.Bind = nil
		paintCard(card)
	end)

	paintCard(card)
	Rise.Cards[mod.Name] = card
	return card
end

Rise.BuildModuleCard = buildModuleCard

-- ===== 07_gui_pages.lua =====
-- Window, sidebar, pages (themes / configs / friends / settings) ---------------

local H = Rise.GUIHelpers
local PAGES = { "Combat", "Movement", "Render", "Utility", "Ghost", "Themes", "Configs", "Friends", "Settings" }

local function buildScrollPage(parent)
	local scroll = Instance.new("ScrollingFrame")
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 3
	scroll.ScrollBarImageTransparency = 0.6
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = parent
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = scroll
	Rise.Connect(list:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		pcall(function()
			scroll.CanvasSize = UDim2.fromOffset(0, list.AbsoluteContentSize.Y + 10)
		end)
	end)
	return scroll, list
end

local function pageButton(parent, text, accent)
	local btn = Instance.new("TextButton")
	btn.AutoButtonColor = false
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.Text = text
	btn.Size = UDim2.fromOffset(150, 32)
	btn.BackgroundColor3 = accent and Rise.Theme.Accent or Rise.Theme.CardHover
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.BorderSizePixel = 0
	btn.Parent = parent
	H.Corner(btn, 6)
	if accent then
		H.Reg(btn, "AccentBg")
	else
		H.Reg(btn, "CardHover")
	end
	return btn
end

function Rise.SetTheme(theme, silent)
	if theme == nil then
		return
	end
	Rise.Theme = theme
	H.Paint(theme)
	for _, card in pairs(Rise.Cards) do
		Rise.RefreshCard(card.Mod)
	end
	if Rise.RefreshArraylist then
		pcall(Rise.RefreshArraylist)
	end
	if Rise.RefreshNav then
		pcall(Rise.RefreshNav)
	end
	if Rise.RefreshThemeCards then
		pcall(Rise.RefreshThemeCards)
	end
	if Rise.RefreshCrosshair then
		pcall(Rise.RefreshCrosshair)
	end
	if not silent and Rise.QueueSave then
		Rise.QueueSave()
	end
end

local function buildThemesPage(parent)
	local scroll, list = buildScrollPage(parent)
	local cards = {}
	local order = 0
	local rowFrame = nil
	local col = 0
	for ti, theme in ipairs(Rise.Themes) do
		if col == 0 then
			order = order + 1
			rowFrame = Instance.new("Frame")
			rowFrame.BackgroundTransparency = 1
			rowFrame.Size = UDim2.new(1, -20, 0, 76)
			rowFrame.LayoutOrder = order
			rowFrame.Parent = scroll
			local rowList = Instance.new("UIListLayout")
			rowList.FillDirection = Enum.FillDirection.Horizontal
			rowList.SortOrder = Enum.SortOrder.LayoutOrder
			rowList.Padding = UDim.new(0, 8)
			rowList.HorizontalAlignment = Enum.HorizontalAlignment.Center
			rowList.Parent = rowFrame
		end
		col = col + 1
		local card = Instance.new("TextButton")
		card.AutoButtonColor = false
		card.Text = ""
		card.Size = UDim2.fromOffset(168, 72)
		card.LayoutOrder = col
		card.BackgroundColor3 = Rise.Theme.Card
		card.Parent = rowFrame
		H.Corner(card, 6)
		H.Reg(card, "Card")
		local strokeInst = H.Stroke(card, nil, 0.7)
		local swatchL = Instance.new("Frame")
		swatchL.BackgroundColor3 = theme.Accent
		swatchL.BorderSizePixel = 0
		swatchL.Position = UDim2.fromOffset(6, 6)
		swatchL.Size = UDim2.new(0.5, -9, 0, 30)
		swatchL.Parent = card
		H.Corner(swatchL, 4)
		local swatchR = Instance.new("Frame")
		swatchR.BackgroundColor3 = theme.AccentDark
		swatchR.BorderSizePixel = 0
		swatchR.Position = UDim2.new(0.5, 3, 0, 6)
		swatchR.Size = UDim2.new(0.5, -9, 0, 30)
		swatchR.Parent = card
		H.Corner(swatchR, 4)
		local nameLabel = H.Label(card, theme.Name, 13, nil, true)
		nameLabel.Position = UDim2.fromOffset(8, 44)
		nameLabel.Size = UDim2.new(1, -16, 0, 20)
		local capturedTheme = theme
		local capturedCard = card
		local capturedStroke = strokeInst
		card.MouseButton1Click:Connect(function()
			Rise.SetTheme(capturedTheme)
			if Rise.Notify then
				pcall(Rise.Notify, "Theme", capturedTheme.Name, 2)
			end
		end)
		table.insert(cards, { Theme = theme, Card = capturedCard, Stroke = capturedStroke })
		if col >= 3 then
			col = 0
		end
	end
	Rise.RefreshThemeCards = function()
		for _, entry in ipairs(cards) do
			local selected = Rise.Theme ~= nil and Rise.Theme.Name == entry.Theme.Name
			pcall(function()
				entry.Stroke.Color = selected and Rise.Theme.Accent or Rise.Theme.Border
				entry.Stroke.Thickness = selected and 2 or 1
				entry.Stroke.Transparency = selected and 0 or 0.55
			end)
		end
	end
	return scroll
end

local function buildConfigsPage(parent)
	local scroll, list = buildScrollPage(parent)
	local function addRow(height)
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -24, 0, height or 36)
		row.LayoutOrder = #scroll:GetChildren()
		row.Parent = scroll
		return row
	end
	local title = H.Label(scroll, "Save / load Rise configs for BedWars", 13, Rise.Theme.Subtle, false)
	title.Size = UDim2.new(1, -24, 0, 20)

	local inputRow = addRow(34)
	local nameBox = Instance.new("TextBox")
	nameBox.BackgroundColor3 = Rise.Theme.Card
	nameBox.BorderSizePixel = 0
	nameBox.Font = Enum.Font.Gotham
	nameBox.TextSize = 14
	nameBox.PlaceholderColor3 = Rise.Theme.Subtle
	nameBox.PlaceholderText = Rise.ConfigName or "default"
	nameBox.TextColor3 = Rise.Theme.Text
	nameBox.Text = Rise.ConfigName or "default"
	nameBox.Size = UDim2.fromOffset(240, 32)
	nameBox.Parent = inputRow
	H.Corner(nameBox, 6)
	H.Reg(nameBox, "Card")

	local btnRow = addRow(36)
	local saveBtn = pageButton(btnRow, "Save", true)
	saveBtn.Size = UDim2.fromOffset(120, 32)
	local loadBtn = pageButton(btnRow, "Load", false)
	loadBtn.Position = UDim2.fromOffset(132, 0)
	loadBtn.Size = UDim2.fromOffset(120, 32)
	local delBtn = pageButton(btnRow, "Delete", false)
	delBtn.Position = UDim2.fromOffset(264, 0)
	delBtn.Size = UDim2.fromOffset(120, 32)

	local listLabel = H.Label(scroll, "", 13, Rise.Theme.Subtle, false)
	listLabel.Size = UDim2.new(1, -24, 0, 120)
	listLabel.TextWrapped = true
	listLabel.TextYAlignment = Enum.TextYAlignment.Top

	local function refreshList()
		local names = Rise.ListProfiles()
		listLabel.Text = "Profiles: " .. table.concat(names, ", ") .. "\nCurrent: " .. tostring(Rise.ConfigName)
		nameBox.PlaceholderText = Rise.ConfigName or "default"
	end
	saveBtn.MouseButton1Click:Connect(function()
		local name = string.gsub(nameBox.Text or "", "%s+", "_")
		if name == "" then
			name = "default"
		end
		Rise.SaveProfileToDisk(name)
		Rise.ConfigName = name
		refreshList()
		if Rise.Notify then
			pcall(Rise.Notify, "Config", "Saved " .. name, 2)
		end
	end)
	loadBtn.MouseButton1Click:Connect(function()
		local name = string.gsub(nameBox.Text or "", "%s+", "_")
		if name == "" then
			name = "default"
		end
		local ok, err = Rise.LoadProfileFromDisk(name)
		refreshList()
		if Rise.Notify then
			pcall(Rise.Notify, "Config", ok and ("Loaded " .. name) or tostring(err), 3)
		end
	end)
	delBtn.MouseButton1Click:Connect(function()
		local name = string.gsub(nameBox.Text or "", "%s+", "_")
		local ok = Rise.DeleteProfileFromDisk(name)
		refreshList()
		if Rise.Notify then
			pcall(Rise.Notify, "Config", ok and ("Deleted " .. name) or "Cannot delete the default profile", 3)
		end
	end)
	refreshList()
	Rise.RefreshConfigsPage = refreshList
	return scroll
end

local function buildFriendsPage(parent)
	local scroll, list = buildScrollPage(parent)
	local title = H.Label(scroll, "Friends are excluded from targeting and recoloured in ESP", 13, Rise.Theme.Subtle, false)
	title.Size = UDim2.new(1, -24, 0, 20)
	local inputRow = Instance.new("Frame")
	inputRow.BackgroundTransparency = 1
	inputRow.Size = UDim2.new(1, -24, 0, 34)
	inputRow.Parent = scroll
	local nameBox = Instance.new("TextBox")
	nameBox.BackgroundColor3 = Rise.Theme.Card
	nameBox.BorderSizePixel = 0
	nameBox.Font = Enum.Font.Gotham
	nameBox.TextSize = 14
	nameBox.PlaceholderColor3 = Rise.Theme.Subtle
	nameBox.PlaceholderText = "Roblox username"
	nameBox.TextColor3 = Rise.Theme.Text
	nameBox.Text = ""
	nameBox.Size = UDim2.fromOffset(240, 32)
	nameBox.Parent = inputRow
	H.Corner(nameBox, 6)
	H.Reg(nameBox, "Card")
	local addBtn = pageButton(inputRow, "Add Friend", true)
	addBtn.Position = UDim2.fromOffset(252, 0)
	addBtn.Size = UDim2.fromOffset(130, 32)

	local listFrame = Instance.new("Frame")
	listFrame.BackgroundTransparency = 1
	listFrame.AutomaticSize = Enum.AutomaticSize.Y
	listFrame.Size = UDim2.new(1, -24, 0, 0)
	listFrame.Parent = scroll
	local flist = Instance.new("UIListLayout")
	flist.SortOrder = Enum.SortOrder.LayoutOrder
	flist.Padding = UDim.new(0, 4)
	flist.Parent = listFrame

	local function rebuild()
		for _, child in ipairs(listFrame:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local names = {}
		for name in pairs(Rise.Friends) do
			table.insert(names, name)
		end
		table.sort(names)
		for i, name in ipairs(names) do
			local row = Instance.new("Frame")
			row.BackgroundColor3 = Rise.Theme.Card
			row.BorderSizePixel = 0
			row.Size = UDim2.new(1, 0, 0, 32)
			row.LayoutOrder = i
			row.Parent = listFrame
			H.Corner(row, 6)
			H.Reg(row, "Card")
			local lab = H.Label(row, name, 14, nil, false)
			lab.Position = UDim2.fromOffset(12, 6)
			lab.Size = UDim2.new(1, -80, 0, 20)
			local rem = pageButton(row, "Remove", false)
			rem.Position = UDim2.new(1, -92, 0, 4)
			rem.Size = UDim2.fromOffset(80, 24)
			local captured = name
			rem.MouseButton1Click:Connect(function()
				Rise.Friends[captured] = nil
				rebuild()
				if Rise.QueueSave then
					Rise.QueueSave()
				end
			end)
		end
		if #names == 0 then
			local lab = H.Label(listFrame, "No friends yet.", 13, Rise.Theme.Subtle, false)
			lab.Size = UDim2.new(1, 0, 0, 20)
		end
	end
	local function add()
		local name = Rise.Lower(string.gsub(nameBox.Text or "", "%s+", ""))
		if name ~= "" then
			Rise.Friends[name] = true
			nameBox.Text = ""
			rebuild()
			if Rise.QueueSave then
				Rise.QueueSave()
			end
			if Rise.Notify then
				pcall(Rise.Notify, "Friends", "Added " .. name, 2)
			end
		end
	end
	addBtn.MouseButton1Click:Connect(add)
	nameBox.FocusLost:Connect(function(entered)
		if entered then
			add()
		end
	end)
	rebuild()
	Rise.RefreshFriendsPage = rebuild
	return scroll
end

local function buildSettingsPage(parent)
	local scroll, list = buildScrollPage(parent)
	local order = 0
	local function nextRow(height)
		order = order + 1
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -24, 0, height or 36)
		row.LayoutOrder = order
		row.Parent = scroll
		return row
	end

	local scaleCtl = Rise.BuildSliderRow(scroll, {
		Label = "GUI Scale", Min = 0.7, Max = 1.4, Value = Rise.GUISettings.Scale, Unit = "x", Step = 0.05,
		OnChange = function(v)
			Rise.GUISettings.Scale = v
			if Rise.WindowScale then
				pcall(function()
					Rise.WindowScale.Scale = v
				end)
			end
			if Rise.QueueSave then
				Rise.QueueSave()
			end
		end,
	})
	scaleCtl.Frame.LayoutOrder = 1

	local blurRow = nextRow(32)
	local blurLabel = H.Label(blurRow, "Blur Background", 14, nil, false)
	blurLabel.Position = UDim2.fromOffset(2, 6)
	blurLabel.Size = UDim2.new(1, -70, 0, 20)
	do
		-- mini switch built inline so it reads Rise.GUISettings
		local trackPos = UDim2.new(1, -38, 0, 8)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = trackPos
		holder.Size = UDim2.fromOffset(30, 16)
		holder.Parent = blurRow
		local sw = Instance.new("TextButton")
		sw.AutoButtonColor = false
		sw.Text = ""
		sw.Size = UDim2.fromOffset(30, 16)
		sw.BackgroundColor3 = Rise.GUISettings.Blur and Rise.Theme.Accent or Rise.Theme.SwitchOff
		sw.Parent = holder
		H.Corner(sw, 8)
		H.Reg(sw, "SwitchOff")
		local knob = Instance.new("Frame")
		knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		knob.BorderSizePixel = 0
		knob.Size = UDim2.fromOffset(12, 12)
		knob.Position = UDim2.fromOffset(Rise.GUISettings.Blur and 16 or 2, 2)
		knob.Parent = sw
		H.Corner(knob, 6)
		sw.MouseButton1Click:Connect(function()
			Rise.GUISettings.Blur = not Rise.GUISettings.Blur
			pcall(function()
				sw.BackgroundColor3 = Rise.GUISettings.Blur and Rise.Theme.Accent or Rise.Theme.SwitchOff
				knob.Position = UDim2.fromOffset(Rise.GUISettings.Blur and 16 or 2, 2)
			end)
			if Rise.UpdateBlur then
				Rise.UpdateBlur()
			end
			if Rise.QueueSave then
				Rise.QueueSave()
			end
		end)
		Rise.BlurSwitch = { Track = sw, Knob = knob }
	end

	local bindRow = nextRow(32)
	local bindLabel = H.Label(bindRow, "GUI Bind", 14, nil, false)
	bindLabel.Position = UDim2.fromOffset(2, 6)
	bindLabel.Size = UDim2.new(1, -120, 0, 20)
	local bindBtn = pageButton(bindRow, Rise.ShortKey(Rise.GUISettings.Bind), false)
	bindBtn.Position = UDim2.new(1, -110, 0, 2)
	bindBtn.Size = UDim2.fromOffset(100, 28)
	bindBtn.MouseButton1Click:Connect(function()
		Rise.CapturingBind = {
			GUI = true,
			Paint = function()
				bindBtn.Text = Rise.ShortKey(Rise.GUISettings.Bind)
			end,
		}
		bindBtn.Text = "..."
	end)
	Rise.GUIBindButton = bindBtn

	local hint = H.Label(scroll, "Press " .. Rise.ShortKey(Rise.GUISettings.Bind) .. " to open. Type .help in chat for commands, or search modules above (a leading . runs a command).", 12, Rise.Theme.Subtle, false)
	hint.Size = UDim2.new(1, -24, 0, 36)
	hint.TextWrapped = true
	hint.LayoutOrder = order + 1

	local destructBtn = pageButton(scroll, "Self Destruct", false)
	destructBtn.BackgroundColor3 = Color3.fromRGB(180, 50, 55)
	destructBtn.Size = UDim2.fromOffset(180, 34)
	destructBtn.LayoutOrder = order + 2
	destructBtn.MouseButton1Click:Connect(function()
		if Rise.SelfDestruct then
			Rise.SelfDestruct()
		end
	end)
	local uninjectBtn = pageButton(scroll, "Uninject", false)
	uninjectBtn.Size = UDim2.fromOffset(180, 34)
	uninjectBtn.LayoutOrder = order + 3
	uninjectBtn.MouseButton1Click:Connect(function()
		if Rise.Uninject then
			Rise.Uninject()
		end
	end)
	return scroll
end

-- Window ------------------------------------------------------------------------

function Rise.BuildGUI()
	if Rise.ScreenGui ~= nil then
		return
	end
	local parent = nil
	local gethuiFn = Rise.ExecGlobal("gethui")
	if gethuiFn then
		local ok, res = pcall(gethuiFn)
		if ok then
			parent = res
		end
	end
	if parent == nil then
		local ok, res = pcall(function()
			return game:GetService("CoreGui")
		end)
		if ok then
			parent = res
		end
	end
	if parent == nil and Rise.LocalPlayer then
		parent = Rise.LocalPlayer.PlayerGui
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "Rise"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 999999
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	pcall(function()
		gui.IgnoreGuiInset = true
	end)
	gui.Parent = parent
	Rise.ScreenGui = gui

	-- backdrop blur (Rise screenshots show the game blurred behind the GUI)
	if Rise.Lighting then
		pcall(function()
			local blur = Instance.new("BlurEffect")
			blur.Name = "RiseBlur"
			blur.Size = 12
			blur.Enabled = false
			blur.Parent = Rise.Lighting
			Rise.BlurEffect = blur
		end)
	end
	Rise.UpdateBlur = function()
		if Rise.BlurEffect then
			pcall(function()
				Rise.BlurEffect.Enabled = Rise.GUIOpen and Rise.GUISettings.Blur == true
			end)
		end
	end

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(760, 480)
	window.BackgroundColor3 = Rise.Theme.Bg
	window.BorderSizePixel = 0
	window.ClipsDescendants = true
	window.Visible = false
	window.Parent = gui
	H.Corner(window, 10)
	H.Reg(window, "Bg")
	H.Stroke(window, nil, 0.45)
	Rise.WindowFrame = window

	local scale = Instance.new("UIScale")
	scale.Scale = Rise.GUISettings.Scale or 1
	scale.Parent = window
	Rise.WindowScale = scale

	local sidebar = Instance.new("Frame")
	sidebar.BackgroundColor3 = Rise.Theme.Sidebar
	sidebar.BorderSizePixel = 0
	sidebar.Size = UDim2.new(0, 178, 1, 0)
	sidebar.Parent = window
	H.Reg(sidebar, "Sidebar")

	local title = H.Label(sidebar, "Rise", 30, nil, true)
	title.Position = UDim2.fromOffset(18, 12)
	title.Size = UDim2.fromOffset(90, 38)
	local version = H.Label(sidebar, "v" .. Rise.Version, 11, Rise.Theme.Accent, true)
	version.Position = UDim2.fromOffset(92, 22)
	version.Size = UDim2.fromOffset(80, 16)
	H.Reg(version, "AccentText")
	local sub = H.Label(sidebar, "bedwars", 11, Rise.Theme.Subtle, false)
	sub.Position = UDim2.fromOffset(20, 48)
	sub.Size = UDim2.fromOffset(120, 16)
	H.Reg(sub, "Subtle")

	local navHolder = Instance.new("Frame")
	navHolder.BackgroundTransparency = 1
	navHolder.Position = UDim2.fromOffset(0, 76)
	navHolder.Size = UDim2.new(1, 0, 1, -76)
	navHolder.Parent = sidebar
	local navList = Instance.new("UIListLayout")
	navList.SortOrder = Enum.SortOrder.LayoutOrder
	navList.Padding = UDim.new(0, 4)
	navList.Parent = navHolder

	local userLabel = H.Label(sidebar, Rise.LocalPlayer and Rise.LocalPlayer.Name or "", 12, Rise.Theme.Subtle, false)
	userLabel.Position = UDim2.new(0, 18, 1, -26)
	userLabel.Size = UDim2.fromOffset(150, 16)
	H.Reg(userLabel, "Subtle")

	-- main area
	local main = Instance.new("Frame")
	main.BackgroundTransparency = 1
	main.Position = UDim2.fromOffset(178, 0)
	main.Size = UDim2.new(1, -178, 1, 0)
	main.Parent = window

	local pageTitle = H.Label(main, "Combat", 20, nil, false)
	pageTitle.Position = UDim2.fromOffset(18, 12)
	pageTitle.Size = UDim2.fromOffset(300, 26)
	Rise.PageTitle = pageTitle

	local searchBox = Instance.new("TextBox")
	searchBox.BackgroundColor3 = Rise.Theme.Card
	searchBox.BorderSizePixel = 0
	searchBox.Font = Enum.Font.Gotham
	searchBox.TextSize = 13
	searchBox.PlaceholderColor3 = Rise.Theme.Subtle
	searchBox.PlaceholderText = "Search modules..."
	searchBox.TextColor3 = Rise.Theme.Text
	searchBox.Text = ""
	searchBox.Position = UDim2.new(1, -228, 0, 10)
	searchBox.Size = UDim2.fromOffset(208, 30)
	searchBox.Parent = main
	searchBox.ClearTextOnFocus = false
	H.Corner(searchBox, 15)
	H.Reg(searchBox, "Card")
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		if Rise.GUIPage == "Themes" or Rise.GUIPage == "Configs" or Rise.GUIPage == "Friends" or Rise.GUIPage == "Settings" then
			return
		end
		Rise.ApplyModuleFilter(searchBox.Text)
	end)
	searchBox.FocusLost:Connect(function(entered)
		if entered and Rise.StringStartsWithDot and Rise.StringStartsWithDot(searchBox.Text) then
			local cmd = searchBox.Text
			searchBox.Text = ""
			if Rise.RunCommand then
				Rise.RunCommand(cmd)
			end
		end
	end)
	Rise.SearchBox = searchBox

	local divider = Instance.new("Frame")
	divider.BackgroundColor3 = Rise.Theme.Border
	divider.BackgroundTransparency = 0.5
	divider.BorderSizePixel = 0
	divider.Position = UDim2.fromOffset(18, 46)
	divider.Size = UDim2.new(1, -36, 0, 1)
	divider.Parent = main
	H.Reg(divider, "Border")

	local content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.Position = UDim2.fromOffset(0, 52)
	content.Size = UDim2.new(1, 0, 1, -52)
	content.Parent = main

	-- modules page: one scrolling list, category headers + all cards
	local modulesScroll, modulesList = buildScrollPage(content)
	Rise.ModulesScroll = modulesScroll
	local order = 0
	local categoryHeaders = {}
	for ci, cat in ipairs(Rise.Categories) do
		order = order + 1
		local header = H.Label(modulesScroll, cat, 15, nil, true)
		header.Size = UDim2.new(1, -36, 0, 22)
		header.LayoutOrder = order
		categoryHeaders[cat] = header
		for mi, mod in ipairs(Rise.Modules) do
			if mod.Category == cat then
				order = order + 1
				local card = Rise.BuildModuleCard(modulesScroll, mod, order)
				card.Frame.LayoutOrder = order
			end
		end
	end
	Rise.CategoryHeaders = categoryHeaders

	local themesPage = buildThemesPage(content)
	local configsPage = buildConfigsPage(content)
	local friendsPage = buildFriendsPage(content)
	local settingsPage = buildSettingsPage(content)
	Rise.Pages = {
		Themes = themesPage,
		Configs = configsPage,
		Friends = friendsPage,
		Settings = settingsPage,
	}
	themesPage.Visible = false
	configsPage.Visible = false
	friendsPage.Visible = false
	settingsPage.Visible = false

	-- nav buttons
	local navOrder = 0
	for _, page in ipairs(PAGES) do
		navOrder = navOrder + 1
		local btn = Instance.new("TextButton")
		btn.AutoButtonColor = false
		btn.BackgroundTransparency = 1
		btn.Font = Rise.FontSemibold
		btn.TextSize = 15
		btn.Text = "  " .. page
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.TextColor3 = Rise.Theme.Subtle
		btn.Size = UDim2.new(1, -12, 0, 36)
		btn.LayoutOrder = navOrder
		btn.Parent = navHolder
		H.Reg(btn, "Text")
		local captured = page
		btn.MouseButton1Click:Connect(function()
			Rise.SetGUIPage(captured)
		end)
		Rise.NavButtons[page] = btn
	end

	Rise.RefreshNav = function()
		for page, btn in pairs(Rise.NavButtons) do
			local selected = Rise.GUIPage == page
			pcall(function()
				btn.BackgroundTransparency = selected and 0 or 1
				btn.BackgroundColor3 = Rise.Theme.Accent
				btn.TextColor3 = selected and Color3.fromRGB(255, 255, 255) or Rise.Theme.Subtle
			end)
		end
	end

	Rise.SetGUIPage = function(page)
		Rise.GUIPage = page
		local isModulePage = Rise.TableContains and Rise.TableContains(Rise.Categories, page)
		modulesScroll.Visible = isModulePage
		themesPage.Visible = page == "Themes"
		configsPage.Visible = page == "Configs"
		friendsPage.Visible = page == "Friends"
		settingsPage.Visible = page == "Settings"
		pageTitle.Text = page
		if page == "Themes" and Rise.RefreshThemeCards then
			Rise.RefreshThemeCards()
		end
		if page == "Configs" and Rise.RefreshConfigsPage then
			Rise.RefreshConfigsPage()
		end
		if page == "Friends" and Rise.RefreshFriendsPage then
			Rise.RefreshFriendsPage()
		end
		if Rise.RefreshNav then
			Rise.RefreshNav()
		end
		if page ~= "Themes" then
			Rise.CloseDropdowns()
		end
	end

	-- dragging by the title bar area
	local dragHandle = Instance.new("Frame")
	dragHandle.BackgroundTransparency = 1
	dragHandle.Position = UDim2.fromOffset(178, 0)
	dragHandle.Size = UDim2.fromOffset(330, 44)
	dragHandle.Parent = window
	dragHandle.ZIndex = 3
	pageTitle.ZIndex = 4
	Rise.AddDragHandler(dragHandle, function(delta)
		Rise.WindowDragOffset = Vector2.new((Rise.WindowDragOffset or Vector2.new(0, 0)).X + delta.X, (Rise.WindowDragOffset or Vector2.new(0, 0)).Y + delta.Y)
		if Rise.WindowFrame then
			Rise.WindowFrame.Position = UDim2.new(0.5, Rise.WindowDragOffset.X, 0.5, Rise.WindowDragOffset.Y)
		end
	end)
	Rise.WindowDragOffset = Vector2.new(0, 0)

	Rise.RefreshNav()
	Rise.ApplyModuleFilter("")
end

Rise.WindowDragOffset = Vector2.new(0, 0)

function Rise.TableContains(tbl, value)
	for _, v in ipairs(tbl) do
		if v == value then
			return true
		end
	end
	return false
end

function Rise.StringStartsWithDot(text)
	return type(text) == "string" and string.sub(text, 1, 1) == "."
end

function Rise.ApplyModuleFilter(text)
	local query = Rise.Lower(text or "")
	if query == "" then
		for _, mod in ipairs(Rise.Modules) do
			local card = Rise.Cards[mod.Name]
			local inCat = mod.Category == Rise.GUIPage
			if card then
				card.Frame.Visible = inCat
			end
		end
		for cat, header in pairs(Rise.CategoryHeaders) do
			header.Visible = cat == Rise.GUIPage
		end
		Rise.PageTitle.Text = Rise.GUIPage
		return
	end
	Rise.PageTitle.Text = "Search"
	local visibleByCat = {}
	for _, mod in ipairs(Rise.Modules) do
		local match = Rise.Contains(mod.Name, query) or Rise.Contains(mod.Desc, query)
		if not match then
			for _, setting in ipairs(mod.Settings) do
				if Rise.Contains(setting.Name, query) then
					match = true
					break
				end
			end
		end
		local card = Rise.Cards[mod.Name]
		if card then
			card.Frame.Visible = match
		end
		if match then
			visibleByCat[mod.Category] = true
		end
	end
	for cat, header in pairs(Rise.CategoryHeaders) do
		header.Visible = visibleByCat[cat] == true
	end
end

function Rise.GUISetVisible(on)
	if Rise.WindowFrame == nil then
		return
	end
	Rise.GUIOpen = on == true
	pcall(function()
		Rise.WindowFrame.Visible = Rise.GUIOpen
	end)
	if Rise.UpdateBlur then
		Rise.UpdateBlur()
	end
	if Rise.RefreshHUDVisibility then
		pcall(Rise.RefreshHUDVisibility)
	end
end

function Rise.GUIToggle()
	Rise.GUISetVisible(not Rise.GUIOpen)
end

-- ===== 08_hud.lua =====
-- HUD: arraylist, watermark, counters, keystrokes, target HUD, session,
-- crosshair, bed-plates pill, Tab GUI and notifications -------------------------

local H = Rise.GUIHelpers
local R = Rise.Runtime

local function hudFrame(name, size)
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = Rise.Theme.Card
	f.BorderSizePixel = 0
	f.Parent = Rise.ScreenGui
	f.ZIndex = 30
	H.Corner(f, 6)
	H.Reg(f, "Card")
	H.Stroke(f, nil, 0.65)
	return f
end

local function hudLabel(parent, text, size, bold)
	local l = H.Label(parent, text, size or 13, nil, bold)
	l.ZIndex = 31
	return l
end

function Rise.BuildHUD()
	if Rise.ScreenGui == nil or Rise.HUDBuilt then
		return
	end
	Rise.HUDBuilt = true

	-- Watermark
	local wm = hudFrame("Watermark", nil)
	wm.AutomaticSize = Enum.AutomaticSize.XY
	wm.Position = UDim2.fromOffset(10, 10)
	H.Padding(wm, 10, 6, 10, 6)
	local wmList = Instance.new("UIListLayout")
	wmList.FillDirection = Enum.FillDirection.Horizontal
	wmList.SortOrder = Enum.SortOrder.LayoutOrder
	wmList.Padding = UDim.new(0, 6)
	wmList.Parent = wm
	local wmTitle = hudLabel(wm, "Rise", 15, true)
	H.Reg(wmTitle, "AccentText")
	local wmText = hudLabel(wm, Rise.Version, 12, false)
	H.Reg(wmText, "Subtle")
	Rise.HUDWatermark = wm
	Rise.HUDWatermarkText = wmText

	-- Counters + session stack (under watermark)
	local counters = Instance.new("Frame")
	counters.BackgroundTransparency = 1
	counters.Position = UDim2.fromOffset(10, 48)
	counters.Size = UDim2.fromOffset(170, 86)
	counters.Parent = Rise.ScreenGui
	counters.ZIndex = 30
	local clist = Instance.new("UIListLayout")
	clist.SortOrder = Enum.SortOrder.LayoutOrder
	clist.Padding = UDim.new(0, 3)
	clist.Parent = counters
	Rise.HUDCounters = counters
	Rise.HUDCounterLabels = {}
	for i, name in ipairs({ "FPS", "CPS", "BPS", "Ping" }) do
		local pill = Instance.new("Frame")
		pill.BackgroundColor3 = Rise.Theme.Card
		pill.BackgroundTransparency = 0.25
		pill.BorderSizePixel = 0
		pill.Size = UDim2.fromOffset(150, 18)
		pill.LayoutOrder = i
		pill.Parent = counters
		H.Corner(pill, 4)
		H.Reg(pill, "Card")
		local lab = hudLabel(pill, name .. ": 0", 12, false)
		lab.Position = UDim2.fromOffset(8, 2)
		lab.Size = UDim2.fromOffset(140, 15)
		Rise.HUDCounterLabels[name] = lab
	end
	local sessionPill = Instance.new("Frame")
	sessionPill.BackgroundColor3 = Rise.Theme.Card
	sessionPill.BackgroundTransparency = 0.25
	sessionPill.BorderSizePixel = 0
	sessionPill.Size = UDim2.fromOffset(190, 18)
	sessionPill.LayoutOrder = 5
	sessionPill.Parent = counters
	H.Corner(sessionPill, 4)
	H.Reg(sessionPill, "Card")
	local sessionLabel = hudLabel(sessionPill, "Session 0:00", 12, false)
	sessionLabel.Position = UDim2.fromOffset(8, 2)
	sessionLabel.Size = UDim2.fromOffset(180, 15)
	Rise.HUDSessionLabel = sessionLabel

	-- Bed plates pill (under counters)
	local bp = hudFrame("BedPlates", nil)
	bp.AutomaticSize = Enum.AutomaticSize.XY
	bp.Position = UDim2.fromOffset(10, 172)
	bp.Visible = false
	H.Padding(bp, 10, 6, 10, 6)
	local bpLabel = hudLabel(bp, "", 12, false)
	Rise.HUDBedPlates = bp
	Rise.HUDBedPlatesLabel = bpLabel

	-- Arraylist (top right)
	local arr = Instance.new("Frame")
	arr.BackgroundTransparency = 1
	arr.Position = UDim2.new(1, -12, 0, 10)
	arr.AnchorPoint = Vector2.new(1, 0)
	arr.AutomaticSize = Enum.AutomaticSize.XY
	arr.Parent = Rise.ScreenGui
	arr.ZIndex = 30
	local arrList = Instance.new("UIListLayout")
	arrList.SortOrder = Enum.SortOrder.LayoutOrder
	arrList.Padding = UDim.new(0, 2)
	arrList.HorizontalAlignment = Enum.HorizontalAlignment.Right
	arrList.Parent = arr
	Rise.HUDArraylist = arr

	-- Keystrokes (bottom left)
	local ks = Instance.new("Frame")
	ks.BackgroundTransparency = 1
	ks.Position = UDim2.fromOffset(12, -196)
	ks.AnchorPoint = Vector2.new(0, 1)
	ks.Size = UDim2.fromOffset(112, 112)
	ks.Parent = Rise.ScreenGui
	ks.ZIndex = 30
	Rise.HUDKeystrokes = ks
	Rise.HUDKeys = {}
	local keyDefs = {
		{ Name = "W", X = 39, Y = 0 },
		{ Name = "A", X = 2, Y = 36 },
		{ Name = "S", X = 39, Y = 36 },
		{ Name = "D", X = 76, Y = 36 },
		{ Name = " ", X = 2, Y = 72, Wide = true },
	}
	for _, def in ipairs(keyDefs) do
		local box = Instance.new("Frame")
		box.BackgroundColor3 = Rise.Theme.Card
		box.BorderSizePixel = 0
		box.Position = UDim2.fromOffset(def.X, def.Y)
		box.Size = UDim2.fromOffset(def.Wide and 110 or 34, 34)
		box.Parent = ks
		box.ZIndex = 30
		H.Corner(box, 5)
		H.Reg(box, "Card")
		local lab = hudLabel(box, def.Name == " " and "Space" or def.Name, 12, true)
		lab.Size = UDim2.fromScale(1, 1)
		lab.TextXAlignment = Enum.TextXAlignment.Center
		lab.Position = UDim2.fromOffset(0, 8)
		lab.ZIndex = 31
		Rise.HUDKeys[def.Name] = { Box = box, Label = lab, Code = def.Name == " " and "Space" or ("Key" .. def.Name) }
	end

	-- Target HUD (right centre) — Rise-style card: avatar headshot,
	-- display name + @username, health bar, HP / distance / held item, combo.
	local th = hudFrame("TargetHUD", nil)
	th.AnchorPoint = Vector2.new(1, 0.5)
	th.Position = UDim2.new(1, -24, 0.62, 0)
	th.Size = UDim2.fromOffset(232, 104)
	th.Visible = false
	local thHead = Instance.new("ImageLabel")
	thHead.Name = "Headshot"
	thHead.BackgroundColor3 = Rise.Theme.Accent
	thHead.BackgroundTransparency = 0.35
	thHead.BorderSizePixel = 0
	thHead.Position = UDim2.fromOffset(10, 10)
	thHead.Size = UDim2.fromOffset(44, 44)
	thHead.ZIndex = 31
	thHead.ScaleType = Enum.ScaleType.Crop
	thHead.Image = ""
	thHead.Parent = th
	H.Corner(thHead, 6)
	H.Reg(thHead, "AccentBg")
	local thName = hudLabel(th, "Target", 15, true)
	thName.Position = UDim2.fromOffset(62, 8)
	thName.Size = UDim2.fromOffset(160, 18)
	local thUser = hudLabel(th, "", 11, false)
	thUser.Position = UDim2.fromOffset(62, 27)
	thUser.Size = UDim2.fromOffset(160, 14)
	H.Reg(thUser, "Subtle")
	local thBarBg = Instance.new("Frame")
	thBarBg.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
	thBarBg.BorderSizePixel = 0
	thBarBg.Position = UDim2.fromOffset(62, 44)
	thBarBg.Size = UDim2.new(1, -72, 0, 7)
	thBarBg.Parent = th
	H.Corner(thBarBg, 3)
	local thBar = Instance.new("Frame")
	thBar.BackgroundColor3 = Rise.Theme.Accent
	thBar.BorderSizePixel = 0
	thBar.Size = UDim2.fromScale(1, 1)
	thBar.Parent = thBarBg
	H.Corner(thBar, 3)
	H.Reg(thBar, "AccentBg")
	local thInfo = hudLabel(th, "", 12, false)
	thInfo.Position = UDim2.fromOffset(10, 64)
	thInfo.Size = UDim2.fromOffset(212, 18)
	H.Reg(thInfo, "Subtle")
	local thCombo = hudLabel(th, "", 12, true)
	thCombo.Position = UDim2.fromOffset(10, 84)
	thCombo.Size = UDim2.fromOffset(212, 18)
	H.Reg(thCombo, "AccentText")
	Rise.HUDTarget = th
	Rise.HUDTargetHead = thHead
	Rise.HUDTargetName = thName
	Rise.HUDTargetUser = thUser
	Rise.HUDTargetBar = thBar
	Rise.HUDTargetInfo = thInfo
	Rise.HUDTargetCombo = thCombo

	-- Crosshair
	local cross = Instance.new("Frame")
	cross.BackgroundTransparency = 1
	cross.AnchorPoint = Vector2.new(0.5, 0.5)
	cross.Position = UDim2.fromScale(0.5, 0.5)
	cross.Size = UDim2.fromOffset(48, 48)
	cross.Parent = Rise.ScreenGui
	cross.ZIndex = 35
	cross.Visible = false
	Rise.Crosshair = cross
	Rise.CrosshairArms = {}
	for _, side in ipairs({ "Top", "Bottom", "Left", "Right" }) do
		local arm = Instance.new("Frame")
		arm.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		arm.BorderSizePixel = 0
		arm.Parent = cross
		arm.ZIndex = 36
		Rise.CrosshairArms[side] = arm
	end

	-- Tab GUI (left, keyboard driven)
	local tab = hudFrame("TabGUI", nil)
	tab.Position = UDim2.fromOffset(10, 220)
	tab.Size = UDim2.fromOffset(200, 200)
	tab.AutomaticSize = Enum.AutomaticSize.Y
	tab.Visible = false
	local tabTitle = hudLabel(tab, "TabGUI", 13, true)
	tabTitle.Position = UDim2.fromOffset(10, 6)
	tabTitle.Size = UDim2.fromOffset(180, 18)
	local tabList = Instance.new("Frame")
	tabList.BackgroundTransparency = 1
	tabList.Position = UDim2.fromOffset(0, 28)
	tabList.AutomaticSize = Enum.AutomaticSize.Y
	tabList.Size = UDim2.new(1, 0, 0, 0)
	tabList.Parent = tab
	local tabLayout = Instance.new("UIListLayout")
	tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tabLayout.Padding = UDim.new(0, 2)
	tabLayout.Parent = tabList
	Rise.HUDTabGUI = tab
	Rise.HUDTabList = tabList
	Rise.TabGUI = { Open = false, Cat = 1, Mod = 1, Expanded = false }

	-- Notifications (bottom right)
	local notifHost = Instance.new("Frame")
	notifHost.BackgroundTransparency = 1
	notifHost.AnchorPoint = Vector2.new(1, 1)
	notifHost.Position = UDim2.new(1, -14, 1, -14)
	notifHost.AutomaticSize = Enum.AutomaticSize.XY
	notifHost.Size = UDim2.fromOffset(280, 0)
	notifHost.Parent = Rise.ScreenGui
	notifHost.ZIndex = 50
	local notifList = Instance.new("UIListLayout")
	notifList.SortOrder = Enum.SortOrder.LayoutOrder
	notifList.Padding = UDim.new(0, 6)
	notifList.HorizontalAlignment = Enum.HorizontalAlignment.Right
	notifList.VerticalAlignment = Enum.VerticalAlignment.Bottom
	notifList.Parent = notifHost
	Rise.NotifyHost = notifHost
	Rise.NotificationCount = 0

	-- Draggable HUD elements while the GUI is open (Rise HUD-editor feel)
	local function dragFrame(frame)
		if frame == nil then
			return
		end
		Rise.AddDragHandler(frame, function(delta)
			pcall(function()
				local pos = frame.Position
				frame.Position = UDim2.new(pos.X.Scale, pos.X.Offset + delta.X, pos.Y.Scale, pos.Y.Offset + delta.Y)
			end)
		end)
	end
	dragFrame(wm)
	dragFrame(th)
	dragFrame(ks)

	Rise.RefreshHUDVisibility()
end

function Rise.RefreshBedPlates()
	if Rise.HUDBedPlates == nil then
		return
	end
	local show = Rise.IsEnabled("Bed Plates") and R.BedPlatesText ~= nil
	pcall(function()
		Rise.HUDBedPlates.Visible = show
		if show then
			Rise.HUDBedPlatesLabel.Text = R.BedPlatesText
		end
	end)
end

function Rise.RefreshCrosshair()
	if Rise.Crosshair == nil then
		return
	end
	local on = Rise.IsEnabled("Crosshair")
	pcall(function()
		Rise.Crosshair.Visible = on
	end)
	if not on then
		return
	end
	local size = Rise.Val("Crosshair", "Size", 18) or 18
	local armLen = math.max(4, size / 3)
	local gap = 3
	local arms = Rise.CrosshairArms
	local c = 24
	pcall(function()
		arms.Top.Position = UDim2.fromOffset(c - 1, c - gap - armLen)
		arms.Top.Size = UDim2.fromOffset(2, armLen)
		arms.Bottom.Position = UDim2.fromOffset(c - 1, c + gap)
		arms.Bottom.Size = UDim2.fromOffset(2, armLen)
		arms.Left.Position = UDim2.fromOffset(c - gap - armLen, c - 1)
		arms.Left.Size = UDim2.fromOffset(armLen, 2)
		arms.Right.Position = UDim2.fromOffset(c + gap, c - 1)
		arms.Right.Size = UDim2.fromOffset(armLen, 2)
	end)
end

function Rise.RefreshArraylist()
	if Rise.HUDArraylist == nil then
		return
	end
	for _, child in ipairs(Rise.HUDArraylist:GetChildren()) do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local enabled = {}
	for _, mod in ipairs(Rise.Modules) do
		if mod.Enabled and mod.Name ~= "Interface" then
			table.insert(enabled, mod)
		end
	end
	table.sort(enabled, function(a, b)
		return #a.Name > #b.Name
	end)
	local theme = Rise.Theme
	for i, mod in ipairs(enabled) do
		local lab = Instance.new("TextLabel")
		lab.BackgroundTransparency = 1
		lab.Font = Enum.Font.GothamBold
		lab.TextSize = 13
		lab.TextStrokeTransparency = 0.35
		local text = mod.Name
		if mod.ExtraText and mod.ExtraText ~= "" then
			text = text .. " " .. mod.ExtraText
		end
		lab.Text = text
		lab.Size = UDim2.fromOffset(220, 17)
		lab.TextXAlignment = Enum.TextXAlignment.Right
		lab.LayoutOrder = i
		lab.ZIndex = 30
		local t = #enabled > 1 and (i - 1) / (#enabled - 1) or 0
		pcall(function()
			lab.TextColor3 = theme.Accent:Lerp(theme.Text, t * 0.85)
		end)
		lab.Parent = Rise.HUDArraylist
	end
end

function Rise.RefreshHUDVisibility()
	if not Rise.HUDBuilt then
		return
	end
	local iface = Rise.ModulesByName["Interface"]
	local ifaceOn = iface ~= nil and iface.Enabled == true
	local function val(name)
		return ifaceOn and iface.Values[name] == true
	end
	pcall(function()
		if Rise.HUDArraylist then
			Rise.HUDArraylist.Visible = val("Arraylist")
		end
		if Rise.HUDWatermark then
			Rise.HUDWatermark.Visible = val("Watermark")
		end
		if Rise.HUDCounters then
			Rise.HUDCounters.Visible = val("Counters") or val("Session Stats")
		end
		if Rise.HUDKeystrokes then
			Rise.HUDKeystrokes.Visible = val("Keystrokes")
		end
		if Rise.HUDTabGUI then
			Rise.HUDTabGUI.Visible = val("Tab GUI") and Rise.TabGUI ~= nil and Rise.TabGUI.Open == true
		end
	end)
	if Rise.RefreshCrosshair then
		Rise.RefreshCrosshair()
	end
	if Rise.RefreshBedPlates then
		Rise.RefreshBedPlates()
	end
	if Rise.RefreshArraylist then
		Rise.RefreshArraylist()
	end
end

-- Notifications ------------------------------------------------------------------

function Rise.Notify(title, text, duration)
	if Rise.NotifyHost == nil then
		return
	end
	Rise.NotificationCount = (Rise.NotificationCount or 0) + 1
	local card = Instance.new("Frame")
	card.BackgroundColor3 = Rise.Theme.Card
	card.BorderSizePixel = 0
	card.Size = UDim2.fromOffset(272, 56)
	card.LayoutOrder = Rise.NotificationCount
	card.ZIndex = 50
	card.Parent = Rise.NotifyHost
	H.Corner(card, 6)
	local accentBar = Instance.new("Frame")
	accentBar.BackgroundColor3 = Rise.Theme.Accent
	accentBar.BorderSizePixel = 0
	accentBar.Size = UDim2.fromOffset(3, 56)
	accentBar.Parent = card
	accentBar.ZIndex = 51
	H.Corner(accentBar, 2)
	H.Reg(accentBar, "AccentBg")
	local titleLabel = H.Label(card, tostring(title or "Rise"), 13, nil, true)
	titleLabel.Position = UDim2.fromOffset(12, 7)
	titleLabel.Size = UDim2.fromOffset(250, 18)
	titleLabel.ZIndex = 51
	local textLabel = H.Label(card, tostring(text or ""), 12, Rise.Theme.Subtle, false)
	textLabel.Position = UDim2.fromOffset(12, 26)
	textLabel.Size = UDim2.fromOffset(250, 22)
	textLabel.TextWrapped = true
	textLabel.ZIndex = 51
	H.Reg(textLabel, "Subtle")
	local progress = Instance.new("Frame")
	progress.BackgroundColor3 = Rise.Theme.Accent
	progress.BorderSizePixel = 0
	progress.Position = UDim2.fromOffset(0, 53)
	progress.Size = UDim2.fromOffset(272, 3)
	progress.Parent = card
	progress.ZIndex = 51
	H.Corner(progress, 1)
	H.Reg(progress, "AccentBg")

	local dur = duration or 4
	if TweenService then
		Rise.Tween(progress, { Size = UDim2.fromOffset(0, 3) }, dur)
	end
	task.delay(dur, function()
		pcall(function()
			card:Destroy()
		end)
	end)
	-- cap stack at 6
	local children = Rise.NotifyHost:GetChildren()
	local count = 0
	for _, child in ipairs(children) do
		if child:IsA("Frame") then
			count = count + 1
		end
	end
	if count > 6 then
		for _, child in ipairs(children) do
			if child:IsA("Frame") then
				child:Destroy()
				break
			end
		end
	end
end

-- Tab GUI --------------------------------------------------------------------------

function Rise.RenderTabGUI()
	if Rise.HUDTabList == nil or Rise.TabGUI == nil then
		return
	end
	for _, child in ipairs(Rise.HUDTabList:GetChildren()) do
		if child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	local state = Rise.TabGUI
	local order = 0
	for ci, cat in ipairs(Rise.Categories) do
		order = order + 1
		local selected = state.Cat == ci and not state.Expanded
		local lab = H.Label(Rise.HUDTabList, (selected and "> " or "  ") .. cat, 13, nil, selected)
		lab.Size = UDim2.new(1, -16, 0, 18)
		lab.Position = UDim2.fromOffset(10, 0)
		lab.LayoutOrder = order
		if selected then
			H.Reg(lab, "AccentText")
		end
		if state.Expanded and ci == state.Cat then
			local mods = {}
			for _, mod in ipairs(Rise.Modules) do
				if mod.Category == cat then
					table.insert(mods, mod)
				end
			end
			for mi, mod in ipairs(mods) do
				order = order + 1
				local mSelected = state.Mod == mi
				local text = (mSelected and "> " or "  ") .. mod.Name .. (mod.Enabled and " [on]" or "")
				local mlab = H.Label(Rise.HUDTabList, text, 12, nil, mSelected)
				mlab.Size = UDim2.new(1, -32, 0, 17)
				mlab.Position = UDim2.fromOffset(26, 0)
				mlab.LayoutOrder = order
				if mSelected then
					H.Reg(mlab, "AccentText")
				end
			end
		end
	end
end

function Rise.TabGUIKey(keyName)
	local state = Rise.TabGUI
	if state == nil or not state.Open then
		return false
	end
	if keyName == "Up" or keyName == "Down" then
		local delta = keyName == "Up" and -1 or 1
		if state.Expanded then
			local cat = Rise.Categories[state.Cat]
			local count = 0
			for _, mod in ipairs(Rise.Modules) do
				if mod.Category == cat then
					count = count + 1
				end
			end
			state.Mod = Rise.Clamp(state.Mod + delta, 1, math.max(1, count))
		else
			state.Cat = Rise.Clamp(state.Cat + delta, 1, #Rise.Categories)
			state.Mod = 1
		end
		Rise.RenderTabGUI()
		return true
	elseif keyName == "Right" then
		state.Expanded = true
		state.Mod = 1
		Rise.RenderTabGUI()
		return true
	elseif keyName == "Left" then
		state.Expanded = false
		Rise.RenderTabGUI()
		return true
	elseif keyName == "Return" then
		if not state.Expanded then
			state.Expanded = true
		else
			local cat = Rise.Categories[state.Cat]
			local mods = {}
			for _, mod in ipairs(Rise.Modules) do
				if mod.Category == cat then
					table.insert(mods, mod)
				end
			end
			if mods[state.Mod] then
				Rise.SetEnabled(mods[state.Mod].Name, nil)
			end
		end
		Rise.RenderTabGUI()
		return true
	end
	return false
end

-- HUD tick ---------------------------------------------------------------------------

local fpsCounter = { Frames = 0, Last = os.clock(), Value = 0 }
local lastHudUpdate = 0
local lastKeysUpdate = 0

function Rise.HudTick(dt)
	fpsCounter.Frames = fpsCounter.Frames + 1
	local now = os.clock()
	if now - fpsCounter.Last >= 0.5 then
		fpsCounter.Value = math.floor(fpsCounter.Frames / math.max(0.01, now - fpsCounter.Last) + 0.5)
		fpsCounter.Frames = 0
		fpsCounter.Last = now
	end

	-- session stats: deaths + kills by health polling
	do
		local char, hum = Rise.GetCharacter()
		if hum then
			local prev = R.PrevHealth[Rise.LocalPlayer]
			if prev ~= nil and prev > 0 and hum.Health <= 0 then
				R.Stats.Deaths = R.Stats.Deaths + 1
				R.Combo = 0
			end
			R.PrevHealth[Rise.LocalPlayer] = hum.Health
		end
		if Rise.Players then
			local ok, list = pcall(function()
				return Rise.Players:GetPlayers()
			end)
			if ok and type(list) == "table" then
				for _, plr in ipairs(list) do
					if plr ~= Rise.LocalPlayer and plr.Character then
						local h = plr.Character:FindFirstChildOfClass("Humanoid")
						if h then
							local prev = R.PrevHealth[plr]
							if prev ~= nil and prev > 0 and h.Health <= 0 then
								if plr == R.LastHitTarget and (now - R.TargetHealthDropAt) < 10 then
									R.Stats.Kills = R.Stats.Kills + 1
								end
							end
							R.PrevHealth[plr] = h.Health
						end
					end
				end
			end
		end
	end

	if now - lastHudUpdate < 0.1 then
		return
	end
	lastHudUpdate = now

	local iface = Rise.ModulesByName["Interface"]
	local ifaceOn = iface ~= nil and iface.Enabled == true
	local function val(name)
		return ifaceOn and iface.Values[name] == true
	end

	if val("Watermark") and Rise.HUDWatermarkText then
		local text = Rise.Version
		if val("Counters") then
			text = text .. " | " .. tostring(fpsCounter.Value) .. " fps"
		end
		pcall(function()
			Rise.HUDWatermarkText.Text = text
		end)
	end

	if Rise.HUDCounterLabels and (val("Counters") or val("Session Stats")) then
		local char, hum, root = Rise.GetCharacter()
		local bps = 0
		if root then
			local vel = root.AssemblyLinearVelocity
			if vel then
				bps = math.floor(Vector3.new(vel.X, 0, vel.Z).Magnitude / 3 + 0.5)
			end
		end
		local ping = 0
		if Rise.LocalPlayer then
			local ok, value = pcall(function()
				return Rise.LocalPlayer:GetNetworkPing()
			end)
			if ok and type(value) == "number" then
				ping = math.floor(value * 1000 + 0.5)
			end
		end
		pcall(function()
			if Rise.HUDCounterLabels["FPS"] then
				Rise.HUDCounterLabels["FPS"].Text = "FPS: " .. tostring(fpsCounter.Value)
			end
			if Rise.HUDCounterLabels["CPS"] then
				Rise.HUDCounterLabels["CPS"].Text = "CPS: " .. tostring(Rise.CPS())
			end
			if Rise.HUDCounterLabels["BPS"] then
				Rise.HUDCounterLabels["BPS"].Text = "BPS: " .. tostring(bps)
			end
			if Rise.HUDCounterLabels["Ping"] then
				Rise.HUDCounterLabels["Ping"].Text = "Ping: " .. tostring(ping) .. "ms"
			end
		end)
	end

	if val("Session Stats") and Rise.HUDSessionLabel then
		local elapsed = math.floor(now - R.Stats.StartedAt)
		local mm = math.floor(elapsed / 60)
		local ss = elapsed % 60
		pcall(function()
			Rise.HUDSessionLabel.Text = "Session " .. tostring(mm) .. ":" .. string.format("%02d", ss) .. "  K " .. tostring(R.Stats.Kills) .. "  D " .. tostring(R.Stats.Deaths)
		end)
	end

	if now - lastKeysUpdate >= 0.05 then
		lastKeysUpdate = now
		if val("Keystrokes") and Rise.HUDKeys then
			for _, key in pairs(Rise.HUDKeys) do
				local down = Rise.KeyDown(key.Code)
				pcall(function()
					key.Box.BackgroundColor3 = down and Rise.Theme.Accent or Rise.Theme.Card
					key.Label.TextColor3 = down and Color3.fromRGB(20, 20, 24) or Rise.Theme.Text
				end)
			end
		end
	end

	-- Target HUD
	local showTarget = val("Target HUD") or Rise.IsEnabled("Target Info")
	if showTarget and Rise.HUDTarget then
		local targetPlayer = R.CurrentTarget
		local targetRoot = nil
		local targetHum = nil
		if targetPlayer and targetPlayer.Character then
			targetRoot = targetPlayer.Character:FindFirstChild("HumanoidRootPart")
			targetHum = targetPlayer.Character:FindFirstChildOfClass("Humanoid")
		end
		if (targetRoot == nil or targetHum == nil or targetHum.Health <= 0) and Rise.IsEnabled("Target Info") then
			local nearest = Rise.NearestEnemy(25, 360, true)
			if nearest then
				targetPlayer = nearest.Player
				targetRoot = nearest.Root
				targetHum = nearest.Character and nearest.Character:FindFirstChildOfClass("Humanoid") or nil
			end
		end
		if targetPlayer and targetRoot and targetHum and targetHum.Health > 0 then
			local _, _, myRoot = Rise.GetCharacter()
			local dist = myRoot and (targetRoot.Position - myRoot.Position).Magnitude or 0
			local pct = targetHum.MaxHealth > 0 and Rise.Clamp(targetHum.Health / targetHum.MaxHealth, 0, 1) or 0
			local heldName = nil
			if targetPlayer.Character then
				local heldTool = targetPlayer.Character:FindFirstChildOfClass("Tool")
				if heldTool and heldTool.Name and heldTool.Name ~= "" then
					heldName = heldTool.Name
				end
			end
			pcall(function()
				Rise.HUDTarget.Visible = true
				Rise.HUDTargetName.Text = targetPlayer.DisplayName and targetPlayer.DisplayName ~= "" and targetPlayer.DisplayName or targetPlayer.Name
				if Rise.HUDTargetUser then
					Rise.HUDTargetUser.Text = "@" .. tostring(targetPlayer.Name or "")
				end
				if Rise.HUDTargetHead then
					Rise.HUDTargetHead.Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(targetPlayer.UserId or 1) .. "&w=150&h=150"
				end
				Rise.HUDTargetBar.Size = UDim2.fromScale(pct, 1)
				Rise.HUDTargetBar.BackgroundColor3 = Color3.fromRGB(255 - math.floor(pct * 160), 80 + math.floor(pct * 160), 90)
				local parts = {}
				local showHealth = (not Rise.IsEnabled("Target Info")) or Rise.Val("Target Info", "Show Health", true)
				if showHealth then
					table.insert(parts, tostring(math.ceil(targetHum.Health)) .. " / " .. tostring(math.ceil(targetHum.MaxHealth)) .. " HP")
				end
				if Rise.IsEnabled("Target Info") and Rise.Val("Target Info", "Show Distance", true) then
					table.insert(parts, tostring(math.floor(dist)) .. "m")
				end
				if heldName and ((not Rise.IsEnabled("Target Info")) or Rise.Val("Target Info", "Show Held Item", true)) then
					table.insert(parts, heldName)
				end
				Rise.HUDTargetInfo.Text = table.concat(parts, "  \194\183  ")
				Rise.HUDTargetCombo.Text = R.Combo > 1 and ("Combo x" .. tostring(R.Combo)) or ""
			end)
		else
			pcall(function()
				Rise.HUDTarget.Visible = false
			end)
			R.Combo = 0
		end
	end

	-- crosshair dynamic colour
	if Rise.IsEnabled("Crosshair") and Rise.CrosshairArms then
		local col = Rise.Val("Crosshair", "Color", Color3.fromRGB(255, 255, 255))
		if Rise.Val("Crosshair", "Dynamic Color", true) and R.CurrentTarget ~= nil then
			col = Color3.fromRGB(255, 70, 70)
		end
		for _, arm in pairs(Rise.CrosshairArms) do
			pcall(function()
				arm.BackgroundColor3 = col
			end)
		end
	end
end

function Rise.RefreshTargetHUD()
	-- HudTick does the work; this exists for feature call sites.
end

function Rise.TrackClick()
	-- clicks are counted in Rise.ClickTimes via noteSwing / TrackClicks
end

-- ===== 09_main.lua =====
-- Bootstrap, config, commands, binds, loops ------------------------------------
-- Script API: getgenv().Rise.RegisterModule({Name=..., Category=..., Desc=...,
-- Settings={{Kind="Slider",Name="Speed",Min=1,Max=10,Default=3,Unit="x"}}})
-- then getgenv().Rise.SetEnabled(name, true). Same shape as the registry above.

local R = Rise.Runtime

local function colorToData(col)
	if col == nil then
		return nil
	end
	local r, g, b = 1, 1, 1
	pcall(function()
		r, g, b = col.R, col.G, col.B
	end)
	return { Rise.Round(r, 3), Rise.Round(g, 3), Rise.Round(b, 3) }
end

local function dataToColor(data)
	if type(data) ~= "table" then
		return nil
	end
	return Color3.fromRGB(math.floor((data[1] or 1) * 255 + 0.5), math.floor((data[2] or 1) * 255 + 0.5), math.floor((data[3] or 1) * 255 + 0.5))
end

function Rise.CollectConfig()
	local modulesData = {}
	for _, mod in ipairs(Rise.Modules) do
		local settings = {}
		for key, value in pairs(mod.Values) do
			local isColor = false
			for _, setting in ipairs(mod.Settings) do
				if setting.Name == key and setting.Kind == "Color" then
					isColor = true
					break
				end
			end
			if isColor then
				settings[key] = colorToData(value)
			else
				settings[key] = value
			end
		end
		modulesData[mod.Name] = { Enabled = mod.Enabled, Bind = mod.Bind, Settings = settings }
	end
	local friendList = {}
	for name in pairs(Rise.Friends) do
		table.insert(friendList, name)
	end
	return {
		Version = Rise.Version,
		Theme = Rise.Theme and Rise.Theme.Name or nil,
		GUISettings = { Scale = Rise.GUISettings.Scale, Blur = Rise.GUISettings.Blur, Bind = Rise.GUISettings.Bind },
		Friends = friendList,
		Modules = modulesData,
	}
end

function Rise.ApplyConfigData(data)
	if type(data) ~= "table" then
		return
	end
	Rise.ApplyingConfig = true
	if type(data.Friends) == "table" then
		Rise.Friends = {}
		for _, name in ipairs(data.Friends) do
			Rise.Friends[Rise.Lower(name)] = true
		end
		if Rise.RefreshFriendsPage then
			pcall(Rise.RefreshFriendsPage)
		end
	end
	if type(data.GUISettings) == "table" then
		local g = data.GUISettings
		if type(g.Scale) == "number" then
			Rise.GUISettings.Scale = g.Scale
		end
		if type(g.Blur) == "boolean" then
			Rise.GUISettings.Blur = g.Blur
		end
		if type(g.Bind) == "string" and g.Bind ~= "" then
			Rise.GUISettings.Bind = g.Bind
		end
		if Rise.WindowScale then
			pcall(function()
				Rise.WindowScale.Scale = Rise.GUISettings.Scale
			end)
		end
		if Rise.GUIBindButton then
			pcall(function()
				Rise.GUIBindButton.Text = Rise.ShortKey(Rise.GUISettings.Bind)
			end)
		end
		if Rise.BlurSwitch then
			pcall(function()
				Rise.BlurSwitch.Track.BackgroundColor3 = Rise.GUISettings.Blur and Rise.Theme.Accent or Rise.Theme.SwitchOff
				Rise.BlurSwitch.Knob.Position = UDim2.fromOffset(Rise.GUISettings.Blur and 16 or 2, 2)
			end)
		end
	end
	if type(data.Modules) == "table" then
		for _, mod in ipairs(Rise.Modules) do
			local saved = data.Modules[mod.Name]
			if type(saved) == "table" then
				if type(saved.Settings) == "table" then
					for _, setting in ipairs(mod.Settings) do
						local v = saved.Settings[setting.Name]
						if v ~= nil then
							if setting.Kind == "Color" then
								local col = dataToColor(v)
								if col then
									mod.Values[setting.Name] = col
								end
							else
								mod.Values[setting.Name] = v
							end
						end
					end
				end
				if saved.Bind == nil then
					mod.Bind = mod.Def.Bind
				else
					mod.Bind = saved.Bind
				end
			end
		end
		for _, mod in ipairs(Rise.Modules) do
			local saved = data.Modules[mod.Name]
			local card = Rise.Cards[mod.Name]
			if card then
				for _, row in ipairs(card.Rows) do
					if row.Refresh then
						pcall(row.Refresh)
					end
				end
				Rise.RefreshCard(mod)
			end
			local want = type(saved) == "table" and saved.Enabled == true
			if want ~= mod.Enabled then
				Rise.SetEnabled(mod.Name, want, true)
			end
		end
	end
	if data.Theme and Rise.ThemeByName(data.Theme) then
		Rise.SetTheme(Rise.ThemeByName(data.Theme), true)
	end
	if Rise.RefreshHUDVisibility then
		pcall(Rise.RefreshHUDVisibility)
	end
	Rise.ApplyingConfig = false
end

local saveQueued = false
function Rise.QueueSave()
	if Rise.ApplyingConfig or saveQueued then
		return
	end
	saveQueued = true
	task.spawn(function()
		Rise.Wait(0.5)
		saveQueued = false
		if Rise.Alive then
			pcall(Rise.SaveProfileToDisk, Rise.ConfigName or "default")
		end
	end)
end

-- Commands --------------------------------------------------------------------------

local function normalizeKeyName(raw)
	if raw == nil or raw == "" then
		return nil
	end
	local s = tostring(raw)
	local lower = Rise.Lower(s)
	if lower == "none" then
		return nil
	end
	if string.sub(lower, 1, 5) == "mouse" then
		return "MouseButton" .. string.sub(s, 6)
	end
	if string.sub(lower, 1, 3) == "key" then
		return "Key" .. string.upper(string.sub(s, 4, 4)) .. string.sub(s, 5)
	end
	if #s == 1 then
		return "Key" .. string.upper(s)
	end
	return string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)
end

function Rise.FindModuleByQuery(query)
	if query == nil or query == "" then
		return nil
	end
	local q = Rise.Lower(query)
	if Rise.ModulesByName[query] then
		return Rise.ModulesByName[query]
	end
	for _, mod in ipairs(Rise.Modules) do
		if Rise.Lower(mod.Name) == q then
			return mod
		end
	end
	for _, mod in ipairs(Rise.Modules) do
		if Rise.Lower(mod.Name) == Rise.Lower(string.gsub(query, "%s+", "")) then
			return mod
		end
	end
	local found = nil
	for _, mod in ipairs(Rise.Modules) do
		if Rise.Lower(mod.Name) == q or string.sub(Rise.Lower(mod.Name), 1, #q) == q then
			if found ~= nil then
				return found
			end
			found = mod
		end
	end
	if found ~= nil then
		return found
	end
	for _, mod in ipairs(Rise.Modules) do
		if Rise.Contains(mod.Name, query) then
			return mod
		end
	end
	return nil
end

local HELP_TEXT = table.concat({
	".toggle <module>  .bind <module> <key>  .unbind <module>",
	".theme <name>  .gui  .search <query>",
	".config save|load|list|delete <name>",
	".friend add|remove <name>  .friends",
	".modules [category]  .selfdestruct",
}, "\n")

function Rise.RunCommand(raw)
	if type(raw) ~= "string" then
		return false
	end
	local text = string.gsub(raw, "^%s+", "")
	if string.sub(text, 1, 1) ~= "." then
		return false
	end
	text = string.sub(text, 2)
	local words = {}
	for word in string.gmatch(text, "%S+") do
		table.insert(words, word)
	end
	if #words == 0 then
		Rise.GUISetVisible(true)
		if Rise.SearchBox then
			pcall(function()
				Rise.SearchBox:CaptureFocus()
			end)
		end
		return true
	end
	local cmd = Rise.Lower(words[1])
	local rest = table.concat(words, " ", 2)
	local function notify(title, body, dur)
		if Rise.Notify then
			pcall(Rise.Notify, title, body, dur or 3)
		end
	end
	if cmd == "help" then
		print("[Rise] " .. HELP_TEXT)
		notify("Rise commands", ".help | .toggle | .bind | .theme | .config | .friend | .gui | .search", 6)
	elseif cmd == "toggle" then
		local mod = Rise.FindModuleByQuery(rest)
		if mod then
			Rise.SetEnabled(mod.Name, nil)
			notify(mod.Name, mod.Enabled and "Enabled" or "Disabled", 2)
		else
			notify("Rise", "No module matches '" .. rest .. "'", 3)
		end
	elseif cmd == "bind" then
		local parts = {}
		for word in string.gmatch(rest, "%S+") do
			table.insert(parts, word)
		end
		local keyRaw = parts[#parts]
		table.remove(parts, #parts)
		local mod = Rise.FindModuleByQuery(table.concat(parts, " "))
		if mod and keyRaw then
			mod.Bind = normalizeKeyName(keyRaw)
			Rise.RefreshCard(mod)
			notify(mod.Name, "Bound to " .. Rise.ShortKey(mod.Bind), 2)
			Rise.QueueSave()
		else
			notify("Rise", "Usage: .bind <module> <key>", 3)
		end
	elseif cmd == "unbind" then
		local mod = Rise.FindModuleByQuery(rest)
		if mod then
			mod.Bind = nil
			Rise.RefreshCard(mod)
			notify(mod.Name, "Unbound", 2)
			Rise.QueueSave()
		end
	elseif cmd == "theme" then
		local theme = Rise.ThemeByName(rest)
		if theme == nil then
			for _, t in ipairs(Rise.Themes) do
				if Rise.Contains(t.Name, rest) then
					theme = t
					break
				end
			end
		end
		if theme then
			Rise.SetTheme(theme)
			notify("Theme", theme.Name, 2)
		else
			notify("Rise", "No theme matches '" .. rest .. "'", 3)
		end
	elseif cmd == "gui" then
		Rise.GUIToggle()
	elseif cmd == "search" then
		Rise.GUISetVisible(true)
		if Rise.SearchBox then
			pcall(function()
				Rise.SearchBox.Text = rest
				Rise.ApplyModuleFilter(rest)
			end)
		end
	elseif cmd == "config" then
		local sub = Rise.Lower(words[2] or "list")
		local name = string.gsub(words[3] or Rise.ConfigName or "default", "%s+", "_")
		if sub == "save" then
			Rise.SaveProfileToDisk(name)
			Rise.ConfigName = name
			notify("Config", "Saved " .. name, 2)
		elseif sub == "load" then
			local ok, err = Rise.LoadProfileFromDisk(name)
			notify("Config", ok and ("Loaded " .. name) or tostring(err), 3)
		elseif sub == "delete" then
			local ok = Rise.DeleteProfileFromDisk(name)
			notify("Config", ok and ("Deleted " .. name) or "Cannot delete default", 3)
		else
			local names = Rise.ListProfiles()
			print("[Rise] configs: " .. table.concat(names, ", "))
			notify("Configs", table.concat(names, ", "), 4)
		end
	elseif cmd == "friend" or cmd == "friends" then
		local sub = Rise.Lower(words[2] or "")
		local name = Rise.Lower(words[3] or "")
		if cmd == "friends" or (sub ~= "add" and sub ~= "remove") then
			local names = {}
			for key in pairs(Rise.Friends) do
				table.insert(names, key)
			end
			notify("Friends", #names > 0 and table.concat(names, ", ") or "No friends", 3)
		elseif sub == "add" and name ~= "" then
			Rise.Friends[name] = true
			if Rise.RefreshFriendsPage then
				Rise.RefreshFriendsPage()
			end
			notify("Friends", "Added " .. name, 2)
			Rise.QueueSave()
		elseif sub == "remove" and name ~= "" then
			Rise.Friends[name] = nil
			if Rise.RefreshFriendsPage then
				Rise.RefreshFriendsPage()
			end
			notify("Friends", "Removed " .. name, 2)
			Rise.QueueSave()
		end
	elseif cmd == "modules" then
		local cat = rest
		local lines = {}
		for _, mod in ipairs(Rise.Modules) do
			if cat == "" or Rise.Lower(mod.Category) == Rise.Lower(cat) then
				table.insert(lines, mod.Name .. (mod.Enabled and " [on]" or ""))
			end
		end
		print("[Rise] modules:\n" .. table.concat(lines, "\n"))
		notify("Modules", #lines .. " modules (see F9 console)", 3)
	elseif cmd == "selfdestruct" then
		Rise.SelfDestruct()
	elseif cmd == "uninject" then
		Rise.Uninject()
	else
		notify("Rise", "Unknown command ." .. cmd .. " - try .help", 3)
	end
	return true
end

-- Uninject / self destruct -----------------------------------------------------------

function Rise.Uninject()
	if Rise._Uninjected then
		return
	end
	Rise._Uninjected = true
	Rise.Alive = false
	for _, mod in ipairs(Rise.Modules) do
		if mod.Enabled then
			pcall(Rise.SetEnabled, mod.Name, false, true)
		end
	end
	Rise.RestoreSpeed()
	for i = #Rise.Cleanups, 1, -1 do
		pcall(Rise.Cleanups[i])
	end
	for i = #Rise.Connections, 1, -1 do
		pcall(function()
			Rise.Connections[i]:Disconnect()
		end)
	end
	if Rise.BlurEffect then
		pcall(function()
			Rise.BlurEffect.Enabled = false
			Rise.BlurEffect:Destroy()
		end)
	end
	if Rise.ScreenGui then
		pcall(function()
			Rise.ScreenGui:Destroy()
		end)
		Rise.ScreenGui = nil
	end
	local env = getgenv and getgenv() or nil
	if env ~= nil and env.RiseClient == Rise then
		env.RiseClient = nil
		env.Rise = nil
	end
	if shared ~= nil and shared.RiseClient == Rise then
		shared.RiseClient = nil
	end
	print("[Rise] unloaded")
end

function Rise.SelfDestruct()
	if Rise._Uninjected then
		return
	end
	if Rise.Notify then
		pcall(Rise.Notify, "Rise", "Self destructed", 1)
	end
	task.delay(0.25, function()
		Rise.Uninject()
	end)
end

-- Script API ----------------------------------------------------------------------------

function Rise.AddModule(def)
	local mod = Rise.RegisterModule(def)
	if Rise.ScreenGui ~= nil and Rise.BuildModuleCard ~= nil and Rise.ModulesScroll ~= nil then
		local card = Rise.BuildModuleCard(Rise.ModulesScroll, mod, 100000 + #Rise.Modules)
		card.Frame.LayoutOrder = 100000 + #Rise.Modules
		if Rise.SearchBox then
			Rise.ApplyModuleFilter(Rise.SearchBox.Text)
		end
	end
	return mod
end
Rise.RegisterModuleAPI = Rise.AddModule

-- Input, binds, capture ------------------------------------------------------------------

local function installInput()
	local uis = Rise.UserInputService
	if uis == nil then
		return
	end
	Rise.Connect(uis.InputBegan, function(input, gameProcessed)
		if not Rise.Alive then
			return
		end
		-- bind capture wins over everything
		if Rise.CapturingBind ~= nil then
			local capture = Rise.CapturingBind
			local keyName = nil
			if input.KeyCode ~= nil and input.KeyCode ~= Enum.KeyCode.Unknown then
				keyName = input.KeyCode.Name
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
				keyName = "MouseButton1"
			elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
				keyName = "MouseButton2"
			end
			if keyName == "Escape" then
				Rise.CapturingBind = nil
				if capture.Paint then
					pcall(capture.Paint)
				end
				return
			end
			if keyName ~= nil then
				Rise.CapturingBind = nil
				if capture.GUI then
					Rise.GUISettings.Bind = keyName
					if capture.Paint then
						pcall(capture.Paint)
					end
					if Rise.QueueSave then
						Rise.QueueSave()
					end
				elseif capture.Mod then
					capture.Mod.Bind = keyName
					Rise.RefreshCard(capture.Mod)
					if capture.Paint then
						pcall(capture.Paint)
					end
					if Rise.QueueSave then
						Rise.QueueSave()
					end
				end
			end
			return
		end

		local focused = nil
		pcall(function()
			focused = uis:GetFocusedTextBox()
		end)
		if focused ~= nil and focused ~= Rise.SearchBox then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Rise.TrackClicks()
		end

		local keyName = nil
		if input.KeyCode ~= nil then
			pcall(function()
				keyName = input.KeyCode.Name
			end)
		end
		if keyName == nil then
			return
		end

		if keyName == Rise.GUISettings.Bind then
			Rise.GUIToggle()
			return
		end

		if keyName == "RightBracket" then
			local iface = Rise.ModulesByName["Interface"]
			if iface ~= nil and iface.Enabled and iface.Values["Tab GUI"] == true and Rise.TabGUI ~= nil then
				Rise.TabGUI.Open = not Rise.TabGUI.Open
				if Rise.HUDTabGUI then
					pcall(function()
						Rise.HUDTabGUI.Visible = Rise.TabGUI.Open
					end)
				end
				if Rise.TabGUI.Open then
					Rise.RenderTabGUI()
				end
				return
			end
		end

		if Rise.TabGUI ~= nil and Rise.TabGUI.Open then
			if Rise.TabGUIKey(keyName) then
				return
			end
		end

		for _, mod in ipairs(Rise.Modules) do
			if mod.Bind ~= nil and mod.Bind == keyName then
				Rise.SetEnabled(mod.Name, nil)
			end
		end
	end)
end

local function installChatHook()
	if not (hookmetamethod and getnamecallmethod and checkcaller and newcclosure) then
		return
	end
	if Rise._chatHookInstalled then
		return
	end
	local ok = pcall(function()
		local old
		old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
			if Rise.Alive and not checkcaller() and getnamecallmethod() == "FireServer" then
				local args = { ... }
				local first = args[1]
				if type(first) == "string" and string.sub(first, 1, 1) == "." then
					local selfName = ""
					pcall(function()
						selfName = tostring(self.Name)
					end)
					if string.find(selfName, "Chat", 1, true) or selfName == "SayMessageRequest" then
						task.spawn(function()
							local okRun, err = pcall(Rise.RunCommand, first)
							if not okRun then
								warn("[Rise] command error: " .. tostring(err))
							end
						end)
						return
					end
				end
			end
			return old(self, ...)
		end))
		Rise._chatHookInstalled = true
	end)
	if not ok then
		Rise._chatHookInstalled = false
	end
end

-- Character watching (ToolActive for No Slow, originals per spawn) -----------------------

local charConns = {}

local function disconnectCharConns()
	for _, conn in ipairs(charConns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	charConns = {}
end

local function watchTool(tool)
	if tool == nil or not tool:IsA("Tool") then
		return
	end
	local function mark()
		R.ToolActive = true
		task.delay(0.35, function()
			R.ToolActive = false
		end)
	end
	local c1 = tool.Activated:Connect(mark)
	local c2 = tool.Deactivated:Connect(function()
		R.ToolActive = false
	end)
	table.insert(charConns, c1)
	table.insert(charConns, c2)
end

local function setupCharacter(char)
	disconnectCharConns()
	if char == nil then
		return
	end
	task.spawn(function()
		Rise.Wait(0.1)
		if Rise.Alive then
			Rise.CaptureOriginals()
		end
	end)
	for _, tool in ipairs(char:GetChildren()) do
		watchTool(tool)
	end
	local c = char.DescendantAdded:Connect(function(desc)
		watchTool(desc)
	end)
	table.insert(charConns, c)
	if Rise.LocalPlayer then
		local backpack = Rise.LocalPlayer:FindFirstChild("Backpack")
		if backpack then
			for _, tool in ipairs(backpack:GetChildren()) do
				watchTool(tool)
			end
			local c2 = backpack.DescendantAdded:Connect(function(desc)
				watchTool(desc)
			end)
			table.insert(charConns, c2)
		end
	end
	-- re-apply Step hip height for the new character
	if Rise.IsEnabled("Step") and Rise.Features["Step"].OnEnable then
		pcall(Rise.Features["Step"].OnEnable, Rise.ModulesByName["Step"])
	end
end

-- Init --------------------------------------------------------------------------------------

function Rise.Init()
	if Rise._Uninjected then
		return Rise
	end
	-- take over from a previous Rise load in this session
	local env = getgenv and getgenv() or nil
	if env ~= nil and env.RiseClient ~= nil and env.RiseClient ~= Rise and env.RiseClient.Uninject then
		pcall(function()
			env.RiseClient.Uninject()
		end)
	end

	Rise.BuildGUI()
	Rise.BuildHUD()
	Rise.RefreshHUDVisibility()
	Rise.RefreshArraylist()

	local savedDefault = Rise.StorageRead(Rise.ProfilePath("default"))
	if savedDefault ~= nil then
		local data = Rise.Deserialize(savedDefault)
		if data ~= nil then
			Rise.ApplyConfigData(data)
		end
	end
	if Rise.Theme == nil or Rise.Theme.Name == nil then
		Rise.Theme = Rise.Themes[1]
	end
	if Rise.RefreshThemeCards then
		pcall(Rise.RefreshThemeCards)
	end

	if Rise.LocalPlayer ~= nil then
		Rise.Connect(Rise.LocalPlayer.CharacterAdded, function(char)
			setupCharacter(char)
		end)
		local char = Rise.GetCharacter()
		if char then
			setupCharacter(char)
		end
	end

	if Rise.RunService ~= nil then
		local heartbeatWarned = false
		Rise.Connect(Rise.RunService.Heartbeat, function(dt)
			if not Rise.Alive then
				return
			end
			local ok, err = pcall(Rise.FeaturesTick, dt)
			if not ok and not heartbeatWarned then
				heartbeatWarned = true
				warn("[Rise] tick error: " .. tostring(err))
			end
		end)
		Rise.Connect(Rise.RunService.RenderStepped, function(dt)
			if not Rise.Alive then
				return
			end
			pcall(Rise.FeaturesRender, dt)
		end)
	end

	installInput()
	installChatHook()

	local env2 = getgenv and getgenv() or nil
	if env2 ~= nil then
		env2.RiseClient = Rise
		env2.Rise = Rise
	end
	if shared ~= nil then
		shared.RiseClient = Rise
	end

	Rise.CaptureOriginals()
	if Rise.Notify then
		pcall(Rise.Notify, "Rise", "Loaded - press " .. Rise.ShortKey(Rise.GUISettings.Bind) .. " to open, .help for commands", 5)
	end
	print("[Rise] loaded (BedWars) - press " .. Rise.ShortKey(Rise.GUISettings.Bind) .. " to open the ClickGUI")
	return Rise
end

Rise.Init()
return Rise
