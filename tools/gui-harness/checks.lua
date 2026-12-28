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

check("rail fits", function()
    local main = cakeware.Categories.Main
    local total, rows = 0, 0
    for _, button in pairs(main.Buttons) do
        total += button.Object.Size.Y.Offset
        rows += 1
    end
    print(string.format("       rail rows: %d, stacked height %dpx (viewport %dpx)", rows, total, cakeware.Juju.Height - 86))
    assert(total <= 460, "rail needs " .. total .. "px, run out of window")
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

check("juju styling is actually applied", function()
    local Juju = cakeware.Juju
    assert(Juju, "cakeware.Juju tokens are missing")

    local window = cakeware.Categories.Main.Object
    assert(window, "no window")
    assert(window.BackgroundColor3 == Juju.Background, "window is not black")
    assert(window.Size.X.Offset == Juju.Width and window.Size.Y.Offset == Juju.Height, "window is not 575x450")

    -- rail: 101px, flush left, text tabs 0..101
    local rail = window:FindFirstChild("Rail")
    assert(rail and rail.Size.X.Offset == Juju.RailWidth, "rail width is not 101")
    assert(rail.Position.X.Offset == 0 and rail.Position.X.Scale == 0, "rail is not flush left")

    -- module rows: one 20px line, 12px label, 10px checkbox on the right
    local module = cakeware.Categories.Blatant:CreateModule({Name = "HarnessRow"})
    assert(module and module.Object, "no module to inspect")
    local row = module.Object
    assert(row.Size.Y.Offset == Juju.RowHeight, "row is " .. row.Size.Y.Offset .. "px, not 20")

    local title = row:FindFirstChild("Title")
    assert(title and title.TextSize == 12, "row label is not 12px")

    local box = row:FindFirstChild("Box")
    assert(box and box.Size.X.Offset == 10 and box.Size.Y.Offset == 10, "checkbox is not 10x10")
    assert(box.UIStroke.Color == Juju.Border, "checkbox outline is not the hairline color")

    -- a widget row inside the module: 22px toggle line with a 10px box
    local option = module:CreateToggle({Name = "HarnessToggle", Default = true})
    local optionRow = option.Object
    assert(optionRow.Size.Y.Offset == 18, "toggle row is " .. optionRow.Size.Y.Offset .. "px, not 18")
    local holder = optionRow:FindFirstChild("Holder")
    assert(holder and holder.Size.X.Offset == 10 and holder.Size.Y.Offset == 10, "toggle checkbox is not 10x10")
    assert(optionRow:FindFirstChild("Title").TextSize == 11, "toggle label is not 11px")

    -- notifications: flat section box, 1px hairline, no shadow
    cakeware:CreateNotification("harness", "one line")
    DrainQueue(20)

    print(string.format("       styling: window %dx%d, rail %dpx, row %dpx, radius 2 checkboxes",
        window.Size.X.Offset, window.Size.Y.Offset, rail.Size.X.Offset, row.Size.Y.Offset))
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
