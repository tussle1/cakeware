-- Rise bridge GUI for cakeware
--
-- Loads after cakeware's own GUI engine (src/guis/new.lua) and game modules.
-- When cakeware/profiles/gui.txt contains "rise", cakeware.RiseMode is set and
-- the GUI bind (RightShift by default) opens this Rise-styled window instead
-- of the cakeware windows. Cards drive the real module registry:
-- Module:Toggle(), Module.Enabled and Module.Options components
-- (Toggle/Slider/TwoSlider/Dropdown/ColorSlider/TextBox/Targets/Bind), so
-- the full BedWars module set gets the Rise face with no logic changes.
--
-- Fallback: the Settings page can switch back to the legacy cakeware GUI,
-- and any option type this bridge cannot drive safely is labelled as such
-- instead of being faked.

local cakeware = shared.cakeware
if cakeware == nil then
	warn("[Rise bridge] cakeware not loaded yet, not starting")
	return
end
if cakeware.RiseBridgeLoaded then
	return
end
cakeware.RiseBridgeLoaded = true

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
local Lighting = svc("Lighting")
local LocalPlayer = Players and Players.LocalPlayer or nil

local CATEGORIES = {
	{ Page = "Combat", Sources = { "Combat", "Blatant" } },
	{ Page = "Render", Sources = { "Render" } },
	{ Page = "Utility", Sources = { "Utility", "World", "Inventory", "Kits" } },
	{ Page = "Ghost", Sources = {} },
}
local PAGES = { "Combat", "Render", "Utility", "Ghost", "Themes", "Configs", "Settings" }

local function accentColor()
	if cakeware.GUIColor ~= nil then
		return Color3.fromHSV(cakeware.GUIColor.Hue or 0.58, cakeware.GUIColor.Sat or 0.85, cakeware.GUIColor.Value or 1)
	end
	return Color3.fromRGB(70, 140, 255)
end

local PAL = {
	Bg = Color3.fromRGB(22, 22, 26),
	Sidebar = Color3.fromRGB(16, 16, 20),
	Card = Color3.fromRGB(34, 34, 40),
	CardHover = Color3.fromRGB(44, 44, 52),
	Track = Color3.fromRGB(54, 54, 62),
	Text = Color3.fromRGB(240, 241, 245),
	Subtle = Color3.fromRGB(152, 154, 162),
	SwitchOff = Color3.fromRGB(72, 74, 82),
}

local setPage, setOpen, applyFilter

local state = {
	Open = false,
	Page = "Combat",
	Cards = {},
	BuiltFor = -1,
	Search = "",
	connections = {},
}

local function connect(signal, fn)
	if signal == nil then
		return nil
	end
	local ok, conn = pcall(function()
		return signal:Connect(fn)
	end)
	if ok and conn then
		table.insert(state.connections, conn)
		if cakeware.Clean then
			pcall(cakeware.Clean, cakeware, conn)
		end
		return conn
	end
	return nil
end

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 6)
	c.Parent = parent
	return c
end

local function stroke(parent, transparency)
	local s = Instance.new("UIStroke")
	s.Color = accentColor():Lerp(Color3.fromRGB(0, 0, 0), 0.55)
	s.Thickness = 1
	s.Transparency = transparency or 0.55
	s.Parent = parent
	return s
end

local function makeLabel(parent, text, size, color, bold, align)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = bold and Enum.Font.GothamBold or Enum.Font.Gotham
	l.TextSize = size or 14
	l.Text = text or ""
	l.TextColor3 = color or PAL.Text
	l.TextXAlignment = align or Enum.TextXAlignment.Left
	l.Parent = parent
	return l
end

local function makeTextButton(parent, text, size, color)
	local b = Instance.new("TextButton")
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.Font = Enum.Font.Gotham
	b.TextSize = size or 14
	b.Text = text or ""
	b.TextColor3 = color or PAL.Text
	b.Parent = parent
	return b
end

local function tween(obj, props, dur)
	if TweenService == nil then
		return
	end
	local ok, tw = pcall(function()
		return TweenService:Create(obj, TweenInfo.new(dur or 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	end)
	if ok and tw then
		pcall(function()
			tw:Play()
		end)
	end
end

local function shortKey(name)
	if name == nil or name == "" then
		return "None"
	end
	local s = tostring(name)
	s = string.gsub(s, "^Key", "")
	s = string.gsub(s, "^MouseButton", "Mouse")
	return s
end

local function moduleBindText(mod)
	local bind = mod.Bind
	if bind == nil then
		return ""
	end
	local keys = bind.Keys
	if type(keys) ~= "table" or #keys == 0 then
		return ""
	end
	local parts = {}
	for _, k in ipairs(keys) do
		table.insert(parts, shortKey(k))
	end
	return table.concat(parts, "+")
end

-- Slider row (shared by module settings + pages) --------------------------------

local function buildSliderRow(parent, opts)
	local container = Instance.new("Frame")
	container.BackgroundTransparency = 1
	container.Size = UDim2.new(1, 0, 0, 40)
	container.Parent = parent
	local title = makeLabel(container, opts.Label or "", 13, PAL.Text, false)
	title.Position = UDim2.fromOffset(10, 2)
	title.Size = UDim2.new(1, -90, 0, 18)
	local valueLabel = makeLabel(container, "", 12, PAL.Subtle, false, Enum.TextXAlignment.Right)
	valueLabel.Position = UDim2.new(1, -110, 0, 2)
	valueLabel.Size = UDim2.fromOffset(98, 18)
	local track = Instance.new("Frame")
	track.BackgroundColor3 = PAL.Track
	track.BorderSizePixel = 0
	track.Position = UDim2.fromOffset(10, 26)
	track.Size = UDim2.new(1, -20, 0, 6)
	track.Parent = container
	corner(track, 3)
	local fill = Instance.new("Frame")
	fill.BackgroundColor3 = accentColor()
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	corner(fill, 3)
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
	local function fmt(v)
		if opts.Format then
			return opts.Format(v)
		end
		local s
		if v == math.floor(v) then
			s = tostring(math.floor(v))
		else
			s = string.format("%.2f", v)
			s = string.gsub(s, "0+$", "")
			s = string.gsub(s, "%.$", "")
		end
		if opts.Unit and opts.Unit ~= "" then
			s = s .. " " .. opts.Unit
		end
		return s
	end
	local function paint()
		local range = (opts.Max or 1) - (opts.Min or 0)
		local pct = 0
		if range > 0 then
			pct = (value - opts.Min) / range
		end
		if pct < 0 then pct = 0 end
		if pct > 1 then pct = 1 end
		fill.Size = UDim2.fromScale(pct, 1)
		knob.Position = UDim2.fromScale(pct, 0.5)
		valueLabel.Text = fmt(value)
	end
	local function setFromPct(pct, fire)
		if pct < 0 then pct = 0 end
		if pct > 1 then pct = 1 end
		local raw = (opts.Min or 0) + pct * ((opts.Max or 1) - (opts.Min or 0))
		local snapped = math.floor(raw / step + 0.5) * step
		if snapped < (opts.Min or 0) then snapped = opts.Min end
		if snapped > (opts.Max or 1) then snapped = opts.Max end
		value = snapped
		paint()
		if fire and opts.OnChange then
			opts.OnChange(value)
		end
	end
	local function pctFromMouse()
		if UserInputService == nil then return 0 end
		local mouse = nil
		pcall(function() mouse = UserInputService:GetMouseLocation() end)
		if mouse == nil or track.AbsoluteSize.X <= 0 then return 0 end
		return (mouse.X - track.AbsolutePosition.X) / track.AbsoluteSize.X
	end
	track.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		setFromPct(pctFromMouse(), true)
		local dragging = true
		local moveConn = UserInputService.InputChanged:Connect(function(inp)
			if dragging and inp.UserInputType == Enum.UserInputType.MouseMovement then
				setFromPct(pctFromMouse(), true)
			end
		end)
		local endConn = UserInputService.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
				pcall(function() moveConn:Disconnect() end)
				pcall(function() endConn:Disconnect() end)
			end
		end)
	end)
	paint()
	return {
		Frame = container,
		SetValue = function(v)
			if type(v) == "number" then
				value = v
				paint()
			end
		end,
	}
end

local function sliderStepFor(min, max)
	local range = (max or 1) - (min or 0)
	if range <= 3 then return 0.01 end
	if range <= 30 then return 0.5 end
	return 1
end

-- Option rows ----------------------------------------------------------------------

local function buildSwitchRow(parent, name, getOn, onSet)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 30)
	row.Parent = parent
	local title = makeLabel(row, name, 13, PAL.Text, false)
	title.Position = UDim2.fromOffset(10, 5)
	title.Size = UDim2.new(1, -60, 0, 20)
	local track = Instance.new("TextButton")
	track.AutoButtonColor = false
	track.Text = ""
	track.Size = UDim2.fromOffset(28, 16)
	track.Position = UDim2.new(1, -38, 0, 7)
	track.BackgroundColor3 = PAL.SwitchOff
	track.Parent = row
	corner(track, 8)
	local knob = Instance.new("Frame")
	knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	knob.BorderSizePixel = 0
	knob.Size = UDim2.fromOffset(12, 12)
	knob.Position = UDim2.fromOffset(2, 2)
	knob.Parent = track
	corner(knob, 6)
	local function paint()
		local on = getOn() == true
		pcall(function()
			track.BackgroundColor3 = on and accentColor() or PAL.SwitchOff
			knob.Position = UDim2.fromOffset(on and 14 or 2, 2)
		end)
	end
	track.MouseButton1Click:Connect(function()
		onSet(not (getOn() == true))
		paint()
	end)
	paint()
	return { Refresh = paint }
end

local function buildBindButtonRow(parent, name, comp)
	local row = Instance.new("Frame")
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, 30)
	row.Parent = parent
	local title = makeLabel(row, name, 13, PAL.Text, false)
	title.Position = UDim2.fromOffset(10, 5)
	title.Size = UDim2.new(1, -110, 0, 20)
	local btn = makeTextButton(row, "None", 12, PAL.Subtle)
	btn.Position = UDim2.new(1, -96, 0, 5)
	btn.Size = UDim2.fromOffset(84, 20)
	btn.BackgroundColor3 = PAL.CardHover
	corner(btn, 4)
	local function paint()
		local txt = "None"
		if comp ~= nil and type(comp.Keys) == "table" and #comp.Keys > 0 then
			local parts = {}
			for _, k in ipairs(comp.Keys) do table.insert(parts, shortKey(k)) end
			txt = table.concat(parts, "+")
		end
		btn.Text = txt
	end
	btn.MouseButton1Click:Connect(function()
		-- cakeware's own InputEnded handler completes the bind from HeldKeybinds
		cakeware.Binding = comp
		btn.Text = "..."
	end)
	btn.MouseButton2Click:Connect(function()
		pcall(function() comp:SetBind({}, true) end)
		paint()
	end)
	paint()
	connect(btn:GetPropertyChangedSignal("Text"), function() end)
	return { Refresh = paint }
end

local function buildOptionRow(parent, mod, optionName, spec)
	local comp = nil
	pcall(function()
		comp = mod.Options and mod.Options[optionName] or nil
	end)
	local kind = spec.Type
	local name = spec.Settings and spec.Settings.Name or optionName

	if kind == "Toggle" and comp ~= nil then
		return buildSwitchRow(parent, name, function()
			return comp.Enabled
		end, function(on)
			if (comp.Enabled == true) ~= on then
				pcall(function() comp:Toggle() end)
			end
		end)
	elseif kind == "Slider" and comp ~= nil then
		local minV = comp.Min or spec.Settings.Min or 0
		local maxV = comp.Max or spec.Settings.Max or 1
		local ctl = buildSliderRow(parent, {
			Label = name, Min = minV, Max = maxV, Value = comp.Value or minV, Unit = spec.Settings.Unit or "",
			Step = sliderStepFor(minV, maxV),
			OnChange = function(v)
				pcall(function() comp:SetValue(v) end)
			end,
		})
		return { Refresh = function() ctl.SetValue(comp.Value) end }
	elseif kind == "TwoSlider" and comp ~= nil then
		local minV = comp.Min or spec.Settings.Min or 0
		local maxV = comp.Max or spec.Settings.Max or 1
		local ctlMin = buildSliderRow(parent, {
			Label = name .. " (min)", Min = minV, Max = maxV, Value = comp.ValueMin or minV, Unit = "",
			Step = sliderStepFor(minV, maxV),
			OnChange = function(v)
				pcall(function() comp:SetValue(false, v) end)
			end,
		})
		local ctlMax = buildSliderRow(parent, {
			Label = name .. " (max)", Min = minV, Max = maxV, Value = comp.ValueMax or maxV, Unit = "",
			Step = sliderStepFor(minV, maxV),
			OnChange = function(v)
				pcall(function() comp:SetValue(true, v) end)
			end,
		})
		return { Refresh = function()
			ctlMin.SetValue(comp.ValueMin)
			ctlMax.SetValue(comp.ValueMax)
		end }
	elseif kind == "Dropdown" and comp ~= nil then
		local container = Instance.new("Frame")
		container.BackgroundTransparency = 1
		container.AutomaticSize = Enum.AutomaticSize.Y
		container.Size = UDim2.new(1, 0, 0, 32)
		container.Parent = parent
		local title = makeLabel(container, name, 13, PAL.Text, false)
		title.Position = UDim2.fromOffset(10, 6)
		title.Size = UDim2.new(0.55, 0, 0, 20)
		local valueBtn = makeTextButton(container, tostring(comp.Value or ""), 13, PAL.Subtle)
		valueBtn.Position = UDim2.new(1, -140, 0, 6)
		valueBtn.Size = UDim2.fromOffset(118, 20)
		local options = Instance.new("Frame")
		options.BackgroundColor3 = PAL.CardHover
		options.BorderSizePixel = 0
		options.AutomaticSize = Enum.AutomaticSize.Y
		options.Position = UDim2.fromOffset(10, 32)
		options.Size = UDim2.new(1, -20, 0, 0)
		options.Visible = false
		options.Parent = container
		corner(options, 4)
		local olist = Instance.new("UIListLayout")
		olist.SortOrder = Enum.SortOrder.LayoutOrder
		olist.Parent = options
		local order = 0
		for _, opt in ipairs(comp.List or spec.Settings.List or {}) do
			order = order + 1
			local btn = makeTextButton(options, tostring(opt), 13, PAL.Text)
			btn.Size = UDim2.new(1, 0, 0, 26)
			btn.LayoutOrder = order
			local captured = opt
			btn.MouseButton1Click:Connect(function()
				pcall(function() comp:SetValue(captured) end)
				valueBtn.Text = tostring(captured)
				options.Visible = false
			end)
		end
		valueBtn.MouseButton1Click:Connect(function()
			options.Visible = not options.Visible
		end)
		return { Refresh = function() valueBtn.Text = tostring(comp.Value or "") end }
	elseif kind == "ColorSlider" and comp ~= nil then
		local container = Instance.new("Frame")
		container.BackgroundTransparency = 1
		container.AutomaticSize = Enum.AutomaticSize.Y
		container.Size = UDim2.new(1, 0, 0, 32)
		container.Parent = parent
		local title = makeLabel(container, name, 13, PAL.Text, false)
		title.Position = UDim2.fromOffset(10, 6)
		title.Size = UDim2.new(1, -70, 0, 20)
		local swatch = Instance.new("TextButton")
		swatch.AutoButtonColor = false
		swatch.Text = ""
		swatch.Position = UDim2.new(1, -52, 0, 7)
		swatch.Size = UDim2.fromOffset(40, 18)
		swatch.BackgroundColor3 = Color3.fromHSV(comp.Hue or 0, comp.Sat or 0, comp.Value or 1)
		swatch.Parent = container
		corner(swatch, 4)
		local picker = Instance.new("Frame")
		picker.BackgroundTransparency = 1
		picker.AutomaticSize = Enum.AutomaticSize.Y
		picker.Position = UDim2.fromOffset(0, 32)
		picker.Size = UDim2.new(1, 0, 0, 0)
		picker.Visible = false
		picker.Parent = container
		local cur = { H = comp.Hue or 0, S = comp.Sat or 0, V = comp.Value or 1, O = comp.Opacity or 1 }
		local function apply(fire)
			swatch.BackgroundColor3 = Color3.fromHSV(cur.H, cur.S, cur.V)
			if fire then
				pcall(function() comp:SetValue(cur.H, cur.S, cur.V, cur.O) end)
			end
		end
		local function mk(labelText, key)
			local ctl = buildSliderRow(picker, {
				Label = labelText, Min = 0, Max = 1, Value = cur[key], Unit = "", Step = 0.01,
				OnChange = function(v)
					cur[key] = v
					apply(true)
				end,
			})
			return ctl
		end
		local hCtl = mk("Hue", "H")
		local sCtl = mk("Saturation", "S")
		local vCtl = mk("Value", "V")
		swatch.MouseButton1Click:Connect(function()
			picker.Visible = not picker.Visible
			if picker.Visible then
				cur = { H = comp.Hue or 0, S = comp.Sat or 0, V = comp.Value or 1, O = comp.Opacity or 1 }
				hCtl.SetValue(cur.H)
				sCtl.SetValue(cur.S)
				vCtl.SetValue(cur.V)
			end
		end)
		return { Refresh = function() apply(false) end }
	elseif kind == "TextBox" and comp ~= nil then
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 32)
		row.Parent = parent
		local title = makeLabel(row, name, 13, PAL.Text, false)
		title.Position = UDim2.fromOffset(10, 6)
		title.Size = UDim2.new(0.4, 0, 0, 20)
		local box = Instance.new("TextBox")
		box.BackgroundColor3 = PAL.CardHover
		box.BorderSizePixel = 0
		box.Font = Enum.Font.Gotham
		box.TextSize = 13
		box.TextColor3 = PAL.Text
		box.PlaceholderColor3 = PAL.Subtle
		box.PlaceholderText = "Click to set"
		box.Text = tostring(comp.Value or "")
		box.Position = UDim2.new(1, -190, 0, 5)
		box.Size = UDim2.fromOffset(178, 22)
		box.Parent = row
		corner(box, 4)
		box.FocusLost:Connect(function(entered)
			if entered then
				pcall(function() comp:SetValue(box.Text, true) end)
			end
		end)
		return { Refresh = function() box.Text = tostring(comp.Value or "") end }
	elseif kind == "Targets" and comp ~= nil then
		local container = Instance.new("Frame")
		container.BackgroundTransparency = 1
		container.AutomaticSize = Enum.AutomaticSize.Y
		container.Size = UDim2.new(1, 0, 0, 32)
		container.Parent = parent
		local title = makeLabel(container, name, 13, PAL.Text, false)
		title.Position = UDim2.fromOffset(10, 6)
		title.Size = UDim2.new(1, -20, 0, 20)
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(0, 30)
		row.Size = UDim2.new(1, 0, 0, 28)
		row.Parent = container
		local rlist = Instance.new("UIListLayout")
		rlist.FillDirection = Enum.FillDirection.Horizontal
		rlist.SortOrder = Enum.SortOrder.LayoutOrder
		rlist.Padding = UDim.new(0, 6)
		rlist.Parent = row
		local painters = {}
		local order = 0
		for _, partName in ipairs({ "Players", "NPCs", "Invisible", "Walls" }) do
			local sub = comp[partName]
			if sub ~= nil then
				order = order + 1
				local btn = Instance.new("TextButton")
				btn.AutoButtonColor = false
				btn.Font = Enum.Font.Gotham
				btn.TextSize = 12
				btn.Text = partName
				btn.Size = UDim2.fromOffset(86, 24)
				btn.LayoutOrder = order
				btn.Parent = row
				corner(btn, 4)
				local capturedSub = sub
				local function paintBtn()
					pcall(function()
						btn.BackgroundColor3 = capturedSub.Enabled and accentColor() or PAL.CardHover
						btn.TextColor3 = Color3.fromRGB(255, 255, 255)
					end)
				end
				btn.MouseButton1Click:Connect(function()
					pcall(function() capturedSub:Toggle() end)
					paintBtn()
				end)
				paintBtn()
				table.insert(painters, paintBtn)
			end
		end
		return { Refresh = function()
			for _, paintBtn in ipairs(painters) do paintBtn() end
		end }
	elseif kind == "Bind" and comp ~= nil then
		return buildBindButtonRow(parent, name, comp)
	elseif kind == "TextList" and comp ~= nil then
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 32)
		row.Parent = parent
		local title = makeLabel(row, name, 13, PAL.Text, false)
		title.Position = UDim2.fromOffset(10, 6)
		title.Size = UDim2.new(0.4, 0, 0, 20)
		local box = Instance.new("TextBox")
		box.BackgroundColor3 = PAL.CardHover
		box.BorderSizePixel = 0
		box.Font = Enum.Font.Gotham
		box.TextSize = 13
		box.TextColor3 = PAL.Text
		box.PlaceholderColor3 = PAL.Subtle
		box.PlaceholderText = "Add..."
		box.Text = ""
		box.Position = UDim2.new(1, -190, 0, 5)
		box.Size = UDim2.fromOffset(178, 22)
		box.Parent = row
		corner(box, 4)
		box.FocusLost:Connect(function(entered)
			if entered and box.Text ~= "" then
				pcall(function() comp:ChangeValue(box.Text) end)
				box.Text = ""
			end
		end)
		return { Refresh = function() end }
	elseif kind == "Divider" then
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 22)
		row.Parent = parent
		local lab = makeLabel(row, string.upper(name or ""), 11, PAL.Subtle, true)
		lab.Position = UDim2.fromOffset(10, 4)
		lab.Size = UDim2.new(1, -20, 0, 16)
		return { Refresh = function() end }
	else
		-- Button / unknown types: cakeware exposes no callable we can drive
		-- safely from here (the click handler lives inside its component).
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 28)
		row.Parent = parent
		local lab = makeLabel(row, name .. "  (legacy GUI)", 12, PAL.Subtle, false)
		lab.Position = UDim2.fromOffset(10, 5)
		lab.Size = UDim2.new(1, -20, 0, 18)
		return { Refresh = function() end }
	end
end

-- Cards -----------------------------------------------------------------------------

local function paintCard(card)
	local mod = card.Mod
	pcall(function()
		card.NameLabel.TextColor3 = mod.Enabled and accentColor() or PAL.Text
		card.SwitchTrack.BackgroundColor3 = mod.Enabled and accentColor() or PAL.SwitchOff
		card.Knob.Position = UDim2.fromOffset(mod.Enabled and 15 or 2, 2)
		local bindText = moduleBindText(mod)
		card.BindChip.Text = bindText
		card.BindChip.Visible = bindText ~= ""
	end)
end

local function buildCard(parent, mod, layoutOrder)
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = PAL.Card
	frame.BorderSizePixel = 0
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.Size = UDim2.new(1, -24, 0, 40)
	frame.LayoutOrder = layoutOrder
	frame.Parent = parent
	corner(frame, 6)
	stroke(frame, 0.7)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = frame

	local header = Instance.new("Frame")
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, 40)
	header.LayoutOrder = 1
	header.Parent = frame

	local nameLabel = makeLabel(header, mod.Name, 14, PAL.Text, false)
	nameLabel.Position = UDim2.fromOffset(12, 10)
	nameLabel.Size = UDim2.new(1, -150, 0, 20)

	local bindChip = makeTextButton(header, "", 11, PAL.Subtle)
	bindChip.Position = UDim2.new(1, -142, 0, 11)
	bindChip.Size = UDim2.fromOffset(44, 18)
	bindChip.BackgroundColor3 = PAL.CardHover
	bindChip.Visible = false
	corner(bindChip, 4)

	local chevron = makeTextButton(header, ">", 14, PAL.Subtle)
	chevron.Position = UDim2.new(1, -52, 0, 9)
	chevron.Size = UDim2.fromOffset(20, 22)

	local switchTrack = Instance.new("TextButton")
	switchTrack.AutoButtonColor = false
	switchTrack.Text = ""
	switchTrack.Position = UDim2.new(1, -40, 0, 11)
	switchTrack.Size = UDim2.fromOffset(30, 17)
	switchTrack.BackgroundColor3 = PAL.SwitchOff
	switchTrack.Parent = header
	corner(switchTrack, 9)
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
	settings.Parent = frame
	local slist = Instance.new("UIListLayout")
	slist.SortOrder = Enum.SortOrder.LayoutOrder
	slist.Parent = settings

	local card = {
		Mod = mod,
		Frame = frame,
		NameLabel = nameLabel,
		BindChip = bindChip,
		SwitchTrack = switchTrack,
		Knob = knob,
		Settings = settings,
		Rows = {},
		Expanded = false,
		SettingsBuilt = false,
	}

	local function setExpanded(on)
		card.Expanded = on
		settings.Visible = on
		pcall(function()
			chevron.Rotation = on and 90 or 0
		end)
		if on and not card.SettingsBuilt then
			card.SettingsBuilt = true
			-- mount cakeware's deferred options so values are live
			pcall(function()
				if mod.SetExpanded then mod:SetExpanded(true) end
			end)
			if mod.Bind ~= nil then
				table.insert(card.Rows, buildBindButtonRow(settings, "Bind", mod.Bind))
			end
			for _, spec in ipairs(mod.OptionSpecs or {}) do
				local optionName = spec.Settings and (spec.Settings.Name or spec.Type) or spec.Type
				table.insert(card.Rows, buildOptionRow(settings, mod, optionName, spec))
			end
		end
	end
	card.SetExpanded = setExpanded

	local function toggleModule()
		pcall(function()
			mod:Toggle()
		end)
		paintCard(card)
	end

	switchTrack.MouseButton1Click:Connect(toggleModule)
	chevron.MouseButton1Click:Connect(function()
		setExpanded(not card.Expanded)
	end)
	nameLabel.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			toggleModule()
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			setExpanded(not card.Expanded)
		end
	end)
	bindChip.MouseButton1Click:Connect(function()
		if mod.Bind ~= nil then
			cakeware.Binding = mod.Bind
			bindChip.Text = "..."
		end
	end)

	paintCard(card)
	state.Cards[mod] = card
	return card
end

local function refreshAllCards()
	for _, card in pairs(state.Cards) do
		paintCard(card)
	end
end

local function collectModules()
	local out = {}
	local legitSet = {}
	if cakeware.Legit ~= nil and type(cakeware.Legit.Modules) == "table" then
		for _, mod in ipairs(cakeware.Legit.Modules) do
			legitSet[mod] = true
			table.insert(out, { Mod = mod, Page = "Ghost" })
		end
	end
	if type(cakeware.Modules) == "table" then
		for _, mod in ipairs(cakeware.Modules) do
			if not legitSet[mod] then
				local page = "Utility"
				for _, cat in ipairs(CATEGORIES) do
					for _, src in ipairs(cat.Sources) do
						if mod.Category == src then
							page = cat.Page
						end
					end
				end
				table.insert(out, { Mod = mod, Page = page })
			end
		end
	end
	return out
end

local function pageOfMod(mod)
	if state.PageByMod ~= nil and state.PageByMod[mod] ~= nil then
		return state.PageByMod[mod]
	end
	for _, entry in ipairs(collectModules()) do
		if entry.Mod == mod then
			return entry.Page
		end
	end
	return "Utility"
end

-- Window ------------------------------------------------------------------------------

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
	connect(list:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		pcall(function()
			scroll.CanvasSize = UDim2.fromOffset(0, list.AbsoluteContentSize.Y + 10)
		end)
	end)
	return scroll
end

local function pageButton(parent, text, accent)
	local btn = Instance.new("TextButton")
	btn.AutoButtonColor = false
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.Text = text
	btn.Size = UDim2.fromOffset(150, 32)
	btn.BackgroundColor3 = accent and accentColor() or PAL.CardHover
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.BorderSizePixel = 0
	btn.Parent = parent
	corner(btn, 6)
	return btn
end

local THEME_PRESETS = {
	{ "Deep Blue Rise", 0.58, 0.85, 1 },
	{ "Orchid Aqua", 0.52, 0.65, 1 },
	{ "Blend", 0.62, 0.55, 1 },
	{ "Nebula", 0.75, 0.7, 1 },
	{ "Sunset", 0.07, 0.85, 1 },
	{ "Crimson", 0.98, 0.85, 0.95 },
	{ "Toxic", 0.26, 0.9, 0.9 },
	{ "Gold", 0.12, 0.85, 1 },
	{ "Sakura", 0.95, 0.45, 1 },
	{ "Mono", 0.6, 0, 0.85 },
	{ "Aurora", 0.42, 0.7, 1 },
	{ "Lava", 0.02, 0.95, 0.95 },
}

local function buildWindow()
	if state.Window ~= nil then
		return
	end
	local parent = nil
	local gethuiFn = nil
	pcall(function() gethuiFn = gethui end)
	if gethuiFn then
		local ok, res = pcall(gethuiFn)
		if ok then parent = res end
	end
	if parent == nil then
		parent = svc("CoreGui")
	end
	if parent == nil and LocalPlayer ~= nil then
		parent = LocalPlayer.PlayerGui
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "RiseBridge"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9999998
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	pcall(function() gui.IgnoreGuiInset = true end)
	gui.Parent = parent
	state.Gui = gui

	if Lighting ~= nil then
		pcall(function()
			local blur = Instance.new("BlurEffect")
			blur.Name = "RiseBridgeBlur"
			blur.Size = 12
			blur.Enabled = false
			blur.Parent = Lighting
			state.Blur = blur
		end)
	end

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(760, 480)
	window.BackgroundColor3 = PAL.Bg
	window.BorderSizePixel = 0
	window.ClipsDescendants = true
	window.Visible = false
	window.Parent = gui
	corner(window, 10)
	stroke(window, 0.45)
	state.Window = window
	state.WindowOffset = Vector2.new(0, 0)

	local windowScale = Instance.new("UIScale")
	windowScale.Scale = 1
	windowScale.Parent = window
	state.WindowScale = windowScale

	local sidebar = Instance.new("Frame")
	sidebar.BackgroundColor3 = PAL.Sidebar
	sidebar.BorderSizePixel = 0
	sidebar.Size = UDim2.new(0, 178, 1, 0)
	sidebar.Parent = window

	local title = makeLabel(sidebar, "Rise", 30, PAL.Text, true)
	title.Position = UDim2.fromOffset(18, 12)
	title.Size = UDim2.fromOffset(90, 38)
	local version = makeLabel(sidebar, "bridge", 11, accentColor(), true)
	version.Position = UDim2.fromOffset(88, 22)
	version.Size = UDim2.fromOffset(80, 16)
	local sub = makeLabel(sidebar, "cakeware bedwars", 11, PAL.Subtle, false)
	sub.Position = UDim2.fromOffset(20, 48)
	sub.Size = UDim2.fromOffset(140, 16)

	local navHolder = Instance.new("Frame")
	navHolder.BackgroundTransparency = 1
	navHolder.Position = UDim2.fromOffset(0, 76)
	navHolder.Size = UDim2.new(1, 0, 1, -76)
	navHolder.Parent = sidebar
	local navList = Instance.new("UIListLayout")
	navList.SortOrder = Enum.SortOrder.LayoutOrder
	navList.Padding = UDim.new(0, 4)
	navList.Parent = navHolder

	local userLabel = makeLabel(sidebar, LocalPlayer ~= nil and LocalPlayer.Name or "", 12, PAL.Subtle, false)
	userLabel.Position = UDim2.new(0, 18, 1, -26)
	userLabel.Size = UDim2.fromOffset(150, 16)

	local main = Instance.new("Frame")
	main.BackgroundTransparency = 1
	main.Position = UDim2.fromOffset(178, 0)
	main.Size = UDim2.new(1, -178, 1, 0)
	main.Parent = window

	local pageTitle = makeLabel(main, "Combat", 20, PAL.Text, false)
	pageTitle.Position = UDim2.fromOffset(18, 12)
	pageTitle.Size = UDim2.fromOffset(300, 26)
	pageTitle.ZIndex = 4
	state.PageTitle = pageTitle

	local searchBox = Instance.new("TextBox")
	searchBox.BackgroundColor3 = PAL.Card
	searchBox.BorderSizePixel = 0
	searchBox.Font = Enum.Font.Gotham
	searchBox.TextSize = 13
	searchBox.PlaceholderColor3 = PAL.Subtle
	searchBox.PlaceholderText = "Search modules..."
	searchBox.TextColor3 = PAL.Text
	searchBox.Text = ""
	searchBox.Position = UDim2.new(1, -228, 0, 10)
	searchBox.Size = UDim2.fromOffset(208, 30)
	searchBox.Parent = main
	searchBox.ClearTextOnFocus = false
	corner(searchBox, 15)
	state.SearchBox = searchBox
	connect(searchBox:GetPropertyChangedSignal("Text"), function()
		state.Search = string.lower(searchBox.Text or "")
		applyFilter()
	end)

	local divider = Instance.new("Frame")
	divider.BackgroundColor3 = PAL.CardHover
	divider.BorderSizePixel = 0
	divider.Position = UDim2.fromOffset(18, 46)
	divider.Size = UDim2.new(1, -36, 0, 1)
	divider.Parent = main

	local content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.Position = UDim2.fromOffset(0, 52)
	content.Size = UDim2.new(1, 0, 1, -52)
	content.Parent = main

	-- modules page
	local modulesScroll = buildScrollPage(content)
	state.ModulesScroll = modulesScroll

	-- themes page (drives cakeware.GUIColor)
	local themesScroll = buildScrollPage(content)
	local themeOrder = 0
	local rowFrame = nil
	local col = 0
	for _, preset in ipairs(THEME_PRESETS) do
		if col == 0 then
			themeOrder = themeOrder + 1
			rowFrame = Instance.new("Frame")
			rowFrame.BackgroundTransparency = 1
			rowFrame.Size = UDim2.new(1, -20, 0, 76)
			rowFrame.LayoutOrder = themeOrder
			rowFrame.Parent = themesScroll
			local rowList = Instance.new("UIListLayout")
			rowList.FillDirection = Enum.FillDirection.Horizontal
			rowList.SortOrder = Enum.SortOrder.LayoutOrder
			rowList.Padding = UDim.new(0, 8)
			rowList.HorizontalAlignment = Enum.HorizontalAlignment.Center
			rowList.Parent = rowFrame
		end
		col = col + 1
		local accent = Color3.fromHSV(preset[2], preset[3], preset[4])
		local card = Instance.new("TextButton")
		card.AutoButtonColor = false
		card.Text = ""
		card.Size = UDim2.fromOffset(168, 72)
		card.LayoutOrder = col
		card.BackgroundColor3 = PAL.Card
		card.Parent = rowFrame
		corner(card, 6)
		local swL = Instance.new("Frame")
		swL.BackgroundColor3 = accent
		swL.BorderSizePixel = 0
		swL.Position = UDim2.fromOffset(6, 6)
		swL.Size = UDim2.new(0.5, -9, 0, 30)
		swL.Parent = card
		corner(swL, 4)
		local swR = Instance.new("Frame")
		swR.BackgroundColor3 = accent:Lerp(Color3.fromRGB(0, 0, 0), 0.35)
		swR.BorderSizePixel = 0
		swR.Position = UDim2.new(0.5, 3, 0, 6)
		swR.Size = UDim2.new(0.5, -9, 0, 30)
		swR.Parent = card
		corner(swR, 4)
		local nameLab = makeLabel(card, preset[1], 13, PAL.Text, true)
		nameLab.Position = UDim2.fromOffset(8, 44)
		nameLab.Size = UDim2.new(1, -16, 0, 20)
		local captured = preset
		card.MouseButton1Click:Connect(function()
			cakeware.GUIColor.Hue = captured[2]
			cakeware.GUIColor.Sat = captured[3]
			cakeware.GUIColor.Value = captured[4]
			pcall(function()
				if cakeware.UpdateGUI then cakeware:UpdateGUI(captured[2], captured[3], captured[4]) end
			end)
			refreshAllCards()
			refreshAccentBound()
		end)
		if col >= 3 then col = 0 end
	end

	-- configs page
	local configsScroll = buildScrollPage(content)
	local cfgTitle = makeLabel(configsScroll, "Cakeware profiles", 13, PAL.Subtle, false)
	cfgTitle.Size = UDim2.new(1, -24, 0, 20)
	local cfgRow = Instance.new("Frame")
	cfgRow.BackgroundTransparency = 1
	cfgRow.Size = UDim2.new(1, -24, 0, 34)
	cfgRow.Parent = configsScroll
	local cfgBox = Instance.new("TextBox")
	cfgBox.BackgroundColor3 = PAL.Card
	cfgBox.BorderSizePixel = 0
	cfgBox.Font = Enum.Font.Gotham
	cfgBox.TextSize = 14
	cfgBox.PlaceholderColor3 = PAL.Subtle
	cfgBox.PlaceholderText = cakeware.Profile or "default"
	cfgBox.TextColor3 = PAL.Text
	cfgBox.Text = cakeware.Profile or "default"
	cfgBox.Size = UDim2.fromOffset(240, 32)
	cfgBox.Parent = cfgRow
	corner(cfgBox, 6)
	local cfgBtnRow = Instance.new("Frame")
	cfgBtnRow.BackgroundTransparency = 1
	cfgBtnRow.Size = UDim2.new(1, -24, 0, 36)
	cfgBtnRow.Parent = configsScroll
	local saveBtn = pageButton(cfgBtnRow, "Save", false)
	saveBtn.Size = UDim2.fromOffset(120, 32)
	local loadBtn = pageButton(cfgBtnRow, "Save + Load", false)
	loadBtn.Position = UDim2.fromOffset(132, 0)
	loadBtn.Size = UDim2.fromOffset(140, 32)
	saveBtn.MouseButton1Click:Connect(function()
		pcall(function()
			if cakeware.Save then cakeware:Save() end
		end)
		if cakeware.CreateNotification then
			pcall(cakeware.CreateNotification, cakeware, "Rise bridge", "Saved profile " .. tostring(cakeware.Profile), 3)
		end
	end)
	loadBtn.MouseButton1Click:Connect(function()
		local name = string.gsub(cfgBox.Text or "", "%s+", "_")
		if name == "" then name = "default" end
		pcall(function()
			if cakeware.Save then cakeware:Save(name) end
			if cakeware.Load then cakeware:Load(true, name) end
		end)
		refreshAllCards()
	end)

	-- settings page
	local settingsScroll = buildScrollPage(content)
	local legacyRow = Instance.new("Frame")
	legacyRow.BackgroundTransparency = 1
	legacyRow.Size = UDim2.new(1, -24, 0, 36)
	legacyRow.Parent = settingsScroll
	local legacyBtn = pageButton(legacyRow, "Open legacy cakeware GUI", true)
	legacyBtn.Size = UDim2.fromOffset(240, 32)
	legacyBtn.MouseButton1Click:Connect(function()
		cakeware.RiseMode = false
		setOpen(false)
		pcall(function()
			if cakeware.GUIBind and cakeware.GUIBind.Triggered then
				cakeware.GUIBind.Triggered:Fire(true)
			end
		end)
	end)
	local scaleCtl = buildSliderRow(settingsScroll, {
		Label = "Legacy GUI Scale", Min = 0.4, Max = 2, Value = 1, Unit = "x", Step = 0.05,
		OnChange = function(v)
			pcall(function()
				if cakeware.guiscale then cakeware.guiscale.Scale = v end
			end)
		end,
	})
	scaleCtl.Frame.LayoutOrder = 50
	local hint = makeLabel(settingsScroll, "Bridge settings render from Module.Options live values. Buttons with no callable surface show as (legacy GUI).", 12, PAL.Subtle, false)
	hint.Size = UDim2.new(1, -24, 0, 40)
	hint.TextWrapped = true

	state.Pages = {
		Combat = modulesScroll,
		Render = modulesScroll,
		Utility = modulesScroll,
		Ghost = modulesScroll,
		Themes = themesScroll,
		Configs = configsScroll,
		Settings = settingsScroll,
	}
	state.ModulesPage = modulesScroll
	themesScroll.Visible = false
	configsScroll.Visible = false
	settingsScroll.Visible = false

	-- nav
	state.NavButtons = {}
	local navOrder = 0
	for _, page in ipairs(PAGES) do
		navOrder = navOrder + 1
		local btn = Instance.new("TextButton")
		btn.AutoButtonColor = false
		btn.BackgroundTransparency = 1
		btn.Font = Enum.Font.Gotham
		btn.TextSize = 15
		btn.Text = "  " .. page
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.TextColor3 = PAL.Subtle
		btn.Size = UDim2.new(1, -12, 0, 36)
		btn.LayoutOrder = navOrder
		btn.Parent = navHolder
		local captured = page
		btn.MouseButton1Click:Connect(function()
			setPage(captured)
		end)
		state.NavButtons[page] = btn
	end

	-- drag handle (top-left of the main area)
	local dragHandle = Instance.new("Frame")
	dragHandle.BackgroundTransparency = 1
	dragHandle.Position = UDim2.fromOffset(178, 0)
	dragHandle.Size = UDim2.fromOffset(330, 44)
	dragHandle.ZIndex = 3
	dragHandle.Parent = window
	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if UserInputService == nil then return end
		local lastPos = nil
		pcall(function() lastPos = UserInputService:GetMouseLocation() end)
		if lastPos == nil then return end
		local dragging = true
		local moveConn = UserInputService.InputChanged:Connect(function(inp)
			if not dragging or inp.UserInputType ~= Enum.UserInputType.MouseMovement then return end
			local nowPos = nil
			pcall(function() nowPos = UserInputService:GetMouseLocation() end)
			if nowPos == nil then return end
			state.WindowOffset = Vector2.new(state.WindowOffset.X + (nowPos.X - lastPos.X), state.WindowOffset.Y + (nowPos.Y - lastPos.Y))
			lastPos = nowPos
			window.Position = UDim2.new(0.5, state.WindowOffset.X, 0.5, state.WindowOffset.Y)
		end)
		local endConn = UserInputService.InputEnded:Connect(function(inp)
			if inp.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
				pcall(function() moveConn:Disconnect() end)
				pcall(function() endConn:Disconnect() end)
			end
		end)
	end)

	setPage("Combat")
end

local function refreshNav()
	for page, btn in pairs(state.NavButtons or {}) do
		local selected = state.Page == page
		pcall(function()
			btn.BackgroundTransparency = selected and 0 or 1
			btn.BackgroundColor3 = accentColor()
			btn.TextColor3 = selected and Color3.fromRGB(255, 255, 255) or PAL.Subtle
		end)
	end
end
state.RefreshNav = refreshNav

function refreshAccentBound()
	-- theme preset clicks re-accent nav + window stroke is static; nav matters most
	refreshNav()
end

local function rebuildCards()
	local scroll = state.ModulesScroll
	if scroll == nil then return end
	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("Frame") or (child:IsA("TextLabel") and string.sub(child.Name, 1, 12) == "PageHeader-") then
			child:Destroy()
		end
	end
	state.Cards = {}
	state.PageByMod = {}
	local entries = collectModules()
	for _, entry in ipairs(entries) do
		state.PageByMod[entry.Mod] = entry.Page
	end
	local order = 0
	local currentPage = nil
	for _, entry in ipairs(entries) do
		if entry.Page ~= currentPage then
			currentPage = entry.Page
			order = order + 1
			local header = makeLabel(scroll, entry.Page, 15, PAL.Text, true)
			header.Size = UDim2.new(1, -36, 0, 22)
			header.LayoutOrder = order
			header.Name = "PageHeader-" .. entry.Page
		end
		order = order + 1
		buildCard(scroll, entry.Mod, order)
	end
	state.BuiltFor = #entries
	applyFilter()
end

applyFilter = function()
	local query = state.Search or ""
	local isModulesPage = state.Page == "Combat" or state.Page == "Render" or state.Page == "Utility" or state.Page == "Ghost"
	if state.PageTitle then
		state.PageTitle.Text = query ~= "" and "Search" or state.Page
	end
	if not isModulesPage then return end
	local visiblePages = {}
	for mod, card in pairs(state.Cards) do
		local match = false
		if query == "" then
			match = pageOfMod(mod) == state.Page
		else
			local hay = string.lower(mod.Name .. " " .. tostring(mod.Tooltip or ""))
			match = string.find(hay, query, 1, true) ~= nil
			if not match then
				for _, spec in ipairs(mod.OptionSpecs or {}) do
					local sName = spec.Settings and spec.Settings.Name or ""
					if string.find(string.lower(sName), query, 1, true) then
						match = true
						break
					end
				end
			end
		end
		card.Frame.Visible = match
		if match then
			visiblePages[pageOfMod(mod)] = true
		end
	end
	if state.ModulesScroll ~= nil then
		for _, child in ipairs(state.ModulesScroll:GetChildren()) do
			if child:IsA("TextLabel") and string.sub(child.Name, 1, 12) == "PageHeader-" then
				local page = string.sub(child.Name, 13)
				child.Visible = query == "" and page == state.Page or visiblePages[page] == true
			end
		end
	end
end

setPage = function(page)
	state.Page = page
	if state.Pages ~= nil then
		state.Pages.Combat.Visible = page == "Combat" or page == "Render" or page == "Utility" or page == "Ghost"
		state.Pages.Themes.Visible = page == "Themes"
		state.Pages.Configs.Visible = page == "Configs"
		state.Pages.Settings.Visible = page == "Settings"
	end
	if state.PageTitle ~= nil then
		state.PageTitle.Text = page
	end
	refreshNav()
	applyFilter()
end
state.SetPage = setPage

setOpen = function(on)
	state.Open = on == true
	if state.Window ~= nil then
		pcall(function()
			state.Window.Visible = state.Open
		end)
	end
	if state.Blur ~= nil then
		pcall(function()
			state.Blur.Enabled = state.Open
		end)
	end
	if state.Open then
		local count = #collectModules()
		if count ~= state.BuiltFor then
			rebuildCards()
		else
			refreshAllCards()
			applyFilter()
		end
	end
end
state.SetOpen = setOpen

function cakeware.RiseToggle()
	if state.Window == nil then
		buildWindow()
	end
	setOpen(not state.Open)
end

cakeware.RiseMode = true
cakeware.RiseBridge = state

-- keep card switches honest while open (keybind toggles happen outside)
task.spawn(function()
	while true do
		task.wait(0.3)
		if state.Open then
			refreshAllCards()
		end
	end
end)

-- ensure the cakeware button / GUI bind path still works on touch devices:
-- tapping the cakeware button fires GUIBind.Triggered, which the patched
-- handler routes here while RiseMode is on.
buildWindow()
print("[Rise bridge] loaded - Rise GUI is the cakeware menu (gui.txt=rise)")
return state
