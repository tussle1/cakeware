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
