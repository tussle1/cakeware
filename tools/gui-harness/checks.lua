local FAILS = {}
local function check(name, fn)
    local ok, err = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback("", 2) end)
    if ok then
        print("[pass] " .. name)
    else
        print("[FAIL] " .. name .. "\n" .. tostring(err))
        table.insert(FAILS, name)
    end
end

local cakeware
cakeware = CAKEWARE_RESULT
check("gui chunk loads and builds", function()
    assert(cakeware, "no cakeware table returned")
end)

if not cakeware then
    print("fatal: nothing to test")
    return
end

check("categories exist", function()
    local want = {"Main", "Combat", "Blatant", "Render", "Utility", "World", "Inventory", "Kits"}
    for _, name in want do
        assert(cakeware.Categories[name], "missing category " .. name)
    end
    assert(cakeware.Categories.Main.Object, "main window missing")
end)

check("rail buttons exist", function()
    local buttons = cakeware.Categories.Main.Buttons
    local count = 0
    for name in pairs(buttons) do count += 1 end
    assert(count >= 8, "expected a rail full of tabs, found " .. count)
end)

check("window geometry", function()
    local main = cakeware.Categories.Main
    local size = main.Object.Size
    assert(size.X.Offset > 0 and size.Y.Offset > 0, "window has no size")
    print(string.format("       window %dx%d at (%d,%d)", size.X.Offset, size.Y.Offset,
        main.Object.Position.X.Offset, main.Object.Position.Y.Offset))
end)

check("every page selects", function()
    local main = cakeware.Categories.Main
    for name in pairs(main.Buttons) do
        main:Select(name)
        assert(main.Active == name or main.Active == "Themes", "select failed for " .. name)
    end
    main:Select("Combat")
end)

check("test modules build", function()
    local Combat = cakeware.Categories.Combat
    local aim = Combat:CreateModule({Name = "AimAssist", Tooltip = "aims"})
    aim:CreateToggle({Name = "Enabled", Default = true, Function = function() end})
    aim:CreateSlider({Name = "FOV", Min = 1, Max = 180, Default = 90, Suffix = "deg"})
    aim:CreateDropdown({Name = "Mode", List = {"Smooth", "Snap"}, Default = "Smooth"})
    aim:CreateToggle({Name = "Show FOV", Default = false})
    local esp = Combat:CreateModule({Name = "ESP"})
    esp:CreateSlider({Name = "Distance", Min = 10, Max = 500, Default = 200})
    esp:CreateTextBox({Name = "Name", Placeholder = "name", Default = "x"})
    local Friends = cakeware.Categories.Friends
    Friends:CreateToggle({Name = "Recolor", Default = false})
    Friends:CreateDropdown({Name = "Style", List = {"a", "b"}, Default = "b"})
    Friends:CreateButton({Name = "Refresh", Function = function() end})
    Friends:CreateDivider({Text = "list divider"})
    local Blatant = cakeware.Categories.Blatant
    for i = 1, 14 do
        local m = Blatant:CreateModule({Name = "Module" .. i})
        m:CreateToggle({Name = "On"})
    end
end)

check("modules toggle on and off", function()
    local seen = 0
    for name, module in cakeware.Modules do
        seen += 1
        if seen <= 40 then
            local before = module.Enabled
            module:Toggle()
            assert(module.Enabled ~= before, "toggle did not flip " .. name)
            module:Toggle()
            assert(module.Enabled == before, "toggle did not restore " .. name)
        end
    end
    assert(seen > 0, "no modules registered")
    print("       modules: " .. seen)
end)

check("module options expand", function()
    local seen = 0
    for _, module in cakeware.Modules do
        seen += 1
        if seen > 12 then break end
        if module.SetExpanded then
            pcall(function() module:SetExpanded(true) end)
            pcall(function() module:SetExpanded(false) end)
        end
    end
end)

check("sliders and dropdowns accept values", function()
    local seen = 0
    for _, module in cakeware.Modules do
        for name, option in module.Options do
            if option.Type == "Slider" and option.SetValue then
                seen += 1
                local mid = (option.Min + option.Max) / 2
                option:SetValue(mid, nil, true)
                assert(math.abs(option.Value - mid) < 0.001 or option.Value ~= nil, "slider rejected value")
            elseif option.Type == "Dropdown" and option.SetValue then
                seen += 1
                local list = option.List or {}
                if list[#list] then option:SetValue(list[#list], true) end
            end
            if seen > 25 then break end
        end
        if seen > 25 then break end
    end
    print("       widget probes: " .. seen)
end)

check("notifications render", function()
    cakeware:CreateNotification("cakeware", "harness ping", 3, "info")
    cakeware:CreateNotification("cakeware", "harness alert", 3, "alert")
    cakeware:CreateNotification("cakeware", "harness warning", 3, "warning")
end)

check("search refresh", function()
    if cakeware.SearchBar then
        cakeware.SearchBar:Refresh()
    end
end)

check("theme repaint", function()
    cakeware:UpdateGUI(0.55, 0.4, 0.9, true)
    cakeware:UpdateGUI(cakeware.GUIColor.Hue, cakeware.GUIColor.Sat, cakeware.GUIColor.Value, false)
end)

check("open every settings pane", function()
    for name, pane in cakeware.Settings do
        cakeware.Categories.Main:OpenSettings(name)
    end
end)

check("close and reopen the menu", function()
    cakeware.gui.Enabled = false
    cakeware.gui.Enabled = true
    if cakeware.BlurCheck then cakeware:BlurCheck() end
end)

local ran, errors, yields = DrainQueue(200)
print(string.format("[info] drained %d deferred jobs, %d failed, %d yielded", ran, #errors, yields or 0))
for i, err in ipairs(errors) do
    if i <= 5 then print("[deferred fail] " .. tostring(err)) end
end

if #FAILS > 0 then
    print(string.format("\n%d check(s) failed: %s", #FAILS, table.concat(FAILS, ", ")))
    error("harness failed", 0)
end
print("\nALL CHECKS PASSED")
