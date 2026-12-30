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
