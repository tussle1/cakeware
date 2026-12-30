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
