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
