-- >>> based-hub menu checks >>> runs inside the same chunk as the stub + gui source
local fails = 0
local function check(name, ok, extra)
	if not ok then fails = fails + 1 end
	print(string.format("%-42s %s%s", name, ok and "ok" or "FAIL", extra and ("  " .. tostring(extra)) or ""))
end

local B = getgenv().BASED
check("based core loaded", B ~= nil and B.Window ~= nil)
check("cakeware returned", CAKEWARE_RESULT ~= nil and CAKEWARE_PREMIUM ~= nil)
check("categories present", CAKEWARE_RESULT and CAKEWARE_RESULT.Categories.Combat ~= nil and CAKEWARE_RESULT.Categories.Legit ~= nil)

local fired = {}
local mod = CAKEWARE_RESULT.Categories.Combat:CreateModule({
	Name = "HarnessModule",
	Tooltip = "harness",
	Function = function(on) fired[#fired + 1] = "module:" .. tostring(on) end,
})
mod:CreateToggle({ Name = "HarnessToggle", Default = true, Function = function(v) fired[#fired + 1] = "toggle:" .. tostring(v) end })
mod:CreateSlider({ Name = "HarnessSlider", Min = 1, Max = 100, Default = 50, Function = function(v) fired[#fired + 1] = "slider:" .. tostring(v) end })
mod:CreateDropdown({ Name = "HarnessDrop", List = { "A", "B" }, Default = "A" })
mod:CreateTextBox({ Name = "HarnessText", Placeholder = "text" })
mod:CreateButton({ Name = "HarnessButton", Function = function() fired[#fired + 1] = "button" end })
check("module rows made", #mod.Options == 5, #mod.Options)

local loadOk, loadErr = pcall(function() CAKEWARE_RESULT:Load() end)
check("Load builds the window", loadOk and B.Window.root ~= nil, loadErr)
check("menu is on screen after Load", B.Window.open == true)

-- a module made after Load (as every game file is) must inherit its default/saved state
local late = CAKEWARE_RESULT.Categories.Combat:CreateModule({ Name = "LateModule", Default = true })
check("late module picks up its default", late.Enabled == true)
local page = B.Window.pages.Combat
check("combat page exists", page ~= nil)
local ok, err = pcall(function() page.build(page) end)
check("combat page builds", ok, err)

mod:Toggle()
check("module enables", mod.Enabled == true)
mod:Toggle()
check("module disables", mod.Enabled == false)
mod:SetEnabled(true)
check("options sit in the module", mod.Options.HarnessSlider ~= nil)
check("handlers ran", #fired >= 1, table.concat(fired, ","))

local ok2, err2 = pcall(function()
	B.Window.toast({ title = "harness", text = "toast", tone = "accent" })
	CAKEWARE_RESULT:LoadGUI()
end)
check("toast", ok2, err2)
local ok3, err3 = pcall(function() CAKEWARE_RESULT:LoadGUI() end)
check("LoadGUI idempotent", ok3, err3)

-- the corner icon: present, parented to the overlay, and one click toggles the menu
check("cakeware icon exists", CAKEWARE_RESULT.ToggleIcon ~= nil)
check("icon sits on the overlay", CAKEWARE_RESULT.ToggleIcon and CAKEWARE_RESULT.ToggleIcon.Parent == CAKEWARE_RESULT.gui)
local Icon = CAKEWARE_RESULT.ToggleIcon
if Icon then
	check("icon named", Icon.Name == "cakewareToggle", Icon.Name)
	local before = B.Window.open
	Icon:_fire("Activated")
	check("icon click closes the menu", B.Window.open == not before, tostring(B.Window.open))
	Icon:_fire("Activated")
	check("icon click reopens it", B.Window.open == before)
end

-- every option kind must hand something back, even when the core is unhappy
do
	local wide = CAKEWARE_RESULT.Categories.Utility:CreateModule({ Name = "EveryOption" })
	local kinds = {
		{"CreateToggle", { Name = "t", Default = true }},
		{"CreateSlider", { Name = "s", Min = 1, Max = 10, Default = 5 }},
		{"CreateDropdown", { Name = "d", List = { "a" } }},
		{"CreateTwoSlider", { Name = "ts", Min = 1, Max = 10, DefaultMin = 2, DefaultMax = 8 }},
		{"CreateTextBox", { Name = "tb" }},
		{"CreateTextList", { Name = "tl", List = { "a" } }},
		{"CreateColorSlider", { Name = "cs" }},
		{"CreateButton", { Name = "b" }},
		{"CreateDivider", { Text = "div" }},
		{"CreateTargets", { Name = "tg" }},
		{"CreateFont", { Name = "f" }},
		{"CreateBind", { Name = "bd" }},
		{"CreateStat", { Name = "st", Default = true }},
	}
	local made, nilCount = 0, 0
	for _, kind in kinds do
		local ok, control = pcall(wide[kind[1]], wide, kind[2])
		if ok and control ~= nil then made += 1 else nilCount += 1 end
	end
	check("all 13 option kinds return a control", made == #kinds, made .. " made, " .. nilCount .. " nil")
end

print(fails == 0 and "HARNESS PASS" or ("HARNESS FAIL " .. fails))
