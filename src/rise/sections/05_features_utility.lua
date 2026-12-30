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
