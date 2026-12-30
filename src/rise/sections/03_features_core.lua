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
