-- Bootstrap, config, commands, binds, loops ------------------------------------
-- Script API: getgenv().Rise.RegisterModule({Name=..., Category=..., Desc=...,
-- Settings={{Kind="Slider",Name="Speed",Min=1,Max=10,Default=3,Unit="x"}}})
-- then getgenv().Rise.SetEnabled(name, true). Same shape as the registry above.

local R = Rise.Runtime

local function colorToData(col)
	if col == nil then
		return nil
	end
	local r, g, b = 1, 1, 1
	pcall(function()
		r, g, b = col.R, col.G, col.B
	end)
	return { Rise.Round(r, 3), Rise.Round(g, 3), Rise.Round(b, 3) }
end

local function dataToColor(data)
	if type(data) ~= "table" then
		return nil
	end
	return Color3.fromRGB(math.floor((data[1] or 1) * 255 + 0.5), math.floor((data[2] or 1) * 255 + 0.5), math.floor((data[3] or 1) * 255 + 0.5))
end

function Rise.CollectConfig()
	local modulesData = {}
	for _, mod in ipairs(Rise.Modules) do
		local settings = {}
		for key, value in pairs(mod.Values) do
			local isColor = false
			for _, setting in ipairs(mod.Settings) do
				if setting.Name == key and setting.Kind == "Color" then
					isColor = true
					break
				end
			end
			if isColor then
				settings[key] = colorToData(value)
			else
				settings[key] = value
			end
		end
		modulesData[mod.Name] = { Enabled = mod.Enabled, Bind = mod.Bind, Settings = settings }
	end
	local friendList = {}
	for name in pairs(Rise.Friends) do
		table.insert(friendList, name)
	end
	return {
		Version = Rise.Version,
		Theme = Rise.Theme and Rise.Theme.Name or nil,
		GUISettings = { Scale = Rise.GUISettings.Scale, Blur = Rise.GUISettings.Blur, Bind = Rise.GUISettings.Bind },
		Friends = friendList,
		Modules = modulesData,
	}
end

function Rise.ApplyConfigData(data)
	if type(data) ~= "table" then
		return
	end
	Rise.ApplyingConfig = true
	if type(data.Friends) == "table" then
		Rise.Friends = {}
		for _, name in ipairs(data.Friends) do
			Rise.Friends[Rise.Lower(name)] = true
		end
		if Rise.RefreshFriendsPage then
			pcall(Rise.RefreshFriendsPage)
		end
	end
	if type(data.GUISettings) == "table" then
		local g = data.GUISettings
		if type(g.Scale) == "number" then
			Rise.GUISettings.Scale = g.Scale
		end
		if type(g.Blur) == "boolean" then
			Rise.GUISettings.Blur = g.Blur
		end
		if type(g.Bind) == "string" and g.Bind ~= "" then
			Rise.GUISettings.Bind = g.Bind
		end
		if Rise.WindowScale then
			pcall(function()
				Rise.WindowScale.Scale = Rise.GUISettings.Scale
			end)
		end
		if Rise.GUIBindButton then
			pcall(function()
				Rise.GUIBindButton.Text = Rise.ShortKey(Rise.GUISettings.Bind)
			end)
		end
		if Rise.BlurSwitch then
			pcall(function()
				Rise.BlurSwitch.Track.BackgroundColor3 = Rise.GUISettings.Blur and Rise.Theme.Accent or Rise.Theme.SwitchOff
				Rise.BlurSwitch.Knob.Position = UDim2.fromOffset(Rise.GUISettings.Blur and 16 or 2, 2)
			end)
		end
	end
	if type(data.Modules) == "table" then
		for _, mod in ipairs(Rise.Modules) do
			local saved = data.Modules[mod.Name]
			if type(saved) == "table" then
				if type(saved.Settings) == "table" then
					for _, setting in ipairs(mod.Settings) do
						local v = saved.Settings[setting.Name]
						if v ~= nil then
							if setting.Kind == "Color" then
								local col = dataToColor(v)
								if col then
									mod.Values[setting.Name] = col
								end
							else
								mod.Values[setting.Name] = v
							end
						end
					end
				end
				if saved.Bind == nil then
					mod.Bind = mod.Def.Bind
				else
					mod.Bind = saved.Bind
				end
			end
		end
		for _, mod in ipairs(Rise.Modules) do
			local saved = data.Modules[mod.Name]
			local card = Rise.Cards[mod.Name]
			if card then
				for _, row in ipairs(card.Rows) do
					if row.Refresh then
						pcall(row.Refresh)
					end
				end
				Rise.RefreshCard(mod)
			end
			local want = type(saved) == "table" and saved.Enabled == true
			if want ~= mod.Enabled then
				Rise.SetEnabled(mod.Name, want, true)
			end
		end
	end
	if data.Theme and Rise.ThemeByName(data.Theme) then
		Rise.SetTheme(Rise.ThemeByName(data.Theme), true)
	end
	if Rise.RefreshHUDVisibility then
		pcall(Rise.RefreshHUDVisibility)
	end
	Rise.ApplyingConfig = false
end

local saveQueued = false
function Rise.QueueSave()
	if Rise.ApplyingConfig or saveQueued then
		return
	end
	saveQueued = true
	task.spawn(function()
		Rise.Wait(0.5)
		saveQueued = false
		if Rise.Alive then
			pcall(Rise.SaveProfileToDisk, Rise.ConfigName or "default")
		end
	end)
end

-- Commands --------------------------------------------------------------------------

local function normalizeKeyName(raw)
	if raw == nil or raw == "" then
		return nil
	end
	local s = tostring(raw)
	local lower = Rise.Lower(s)
	if lower == "none" then
		return nil
	end
	if string.sub(lower, 1, 5) == "mouse" then
		return "MouseButton" .. string.sub(s, 6)
	end
	if string.sub(lower, 1, 3) == "key" then
		return "Key" .. string.upper(string.sub(s, 4, 4)) .. string.sub(s, 5)
	end
	if #s == 1 then
		return "Key" .. string.upper(s)
	end
	return string.upper(string.sub(s, 1, 1)) .. string.sub(s, 2)
end

function Rise.FindModuleByQuery(query)
	if query == nil or query == "" then
		return nil
	end
	local q = Rise.Lower(query)
	if Rise.ModulesByName[query] then
		return Rise.ModulesByName[query]
	end
	for _, mod in ipairs(Rise.Modules) do
		if Rise.Lower(mod.Name) == q then
			return mod
		end
	end
	for _, mod in ipairs(Rise.Modules) do
		if Rise.Lower(mod.Name) == Rise.Lower(string.gsub(query, "%s+", "")) then
			return mod
		end
	end
	local found = nil
	for _, mod in ipairs(Rise.Modules) do
		if Rise.Lower(mod.Name) == q or string.sub(Rise.Lower(mod.Name), 1, #q) == q then
			if found ~= nil then
				return found
			end
			found = mod
		end
	end
	if found ~= nil then
		return found
	end
	for _, mod in ipairs(Rise.Modules) do
		if Rise.Contains(mod.Name, query) then
			return mod
		end
	end
	return nil
end

local HELP_TEXT = table.concat({
	".toggle <module>  .bind <module> <key>  .unbind <module>",
	".theme <name>  .gui  .search <query>",
	".config save|load|list|delete <name>",
	".friend add|remove <name>  .friends",
	".modules [category]  .selfdestruct",
}, "\n")

function Rise.RunCommand(raw)
	if type(raw) ~= "string" then
		return false
	end
	local text = string.gsub(raw, "^%s+", "")
	if string.sub(text, 1, 1) ~= "." then
		return false
	end
	text = string.sub(text, 2)
	local words = {}
	for word in string.gmatch(text, "%S+") do
		table.insert(words, word)
	end
	if #words == 0 then
		Rise.GUISetVisible(true)
		if Rise.SearchBox then
			pcall(function()
				Rise.SearchBox:CaptureFocus()
			end)
		end
		return true
	end
	local cmd = Rise.Lower(words[1])
	local rest = table.concat(words, " ", 2)
	local function notify(title, body, dur)
		if Rise.Notify then
			pcall(Rise.Notify, title, body, dur or 3)
		end
	end
	if cmd == "help" then
		print("[Rise] " .. HELP_TEXT)
		notify("Rise commands", ".help | .toggle | .bind | .theme | .config | .friend | .gui | .search", 6)
	elseif cmd == "toggle" then
		local mod = Rise.FindModuleByQuery(rest)
		if mod then
			Rise.SetEnabled(mod.Name, nil)
			notify(mod.Name, mod.Enabled and "Enabled" or "Disabled", 2)
		else
			notify("Rise", "No module matches '" .. rest .. "'", 3)
		end
	elseif cmd == "bind" then
		local parts = {}
		for word in string.gmatch(rest, "%S+") do
			table.insert(parts, word)
		end
		local keyRaw = parts[#parts]
		table.remove(parts, #parts)
		local mod = Rise.FindModuleByQuery(table.concat(parts, " "))
		if mod and keyRaw then
			mod.Bind = normalizeKeyName(keyRaw)
			Rise.RefreshCard(mod)
			notify(mod.Name, "Bound to " .. Rise.ShortKey(mod.Bind), 2)
			Rise.QueueSave()
		else
			notify("Rise", "Usage: .bind <module> <key>", 3)
		end
	elseif cmd == "unbind" then
		local mod = Rise.FindModuleByQuery(rest)
		if mod then
			mod.Bind = nil
			Rise.RefreshCard(mod)
			notify(mod.Name, "Unbound", 2)
			Rise.QueueSave()
		end
	elseif cmd == "theme" then
		local theme = Rise.ThemeByName(rest)
		if theme == nil then
			for _, t in ipairs(Rise.Themes) do
				if Rise.Contains(t.Name, rest) then
					theme = t
					break
				end
			end
		end
		if theme then
			Rise.SetTheme(theme)
			notify("Theme", theme.Name, 2)
		else
			notify("Rise", "No theme matches '" .. rest .. "'", 3)
		end
	elseif cmd == "gui" then
		Rise.GUIToggle()
	elseif cmd == "search" then
		Rise.GUISetVisible(true)
		if Rise.SearchBox then
			pcall(function()
				Rise.SearchBox.Text = rest
				Rise.ApplyModuleFilter(rest)
			end)
		end
	elseif cmd == "config" then
		local sub = Rise.Lower(words[2] or "list")
		local name = string.gsub(words[3] or Rise.ConfigName or "default", "%s+", "_")
		if sub == "save" then
			Rise.SaveProfileToDisk(name)
			Rise.ConfigName = name
			notify("Config", "Saved " .. name, 2)
		elseif sub == "load" then
			local ok, err = Rise.LoadProfileFromDisk(name)
			notify("Config", ok and ("Loaded " .. name) or tostring(err), 3)
		elseif sub == "delete" then
			local ok = Rise.DeleteProfileFromDisk(name)
			notify("Config", ok and ("Deleted " .. name) or "Cannot delete default", 3)
		else
			local names = Rise.ListProfiles()
			print("[Rise] configs: " .. table.concat(names, ", "))
			notify("Configs", table.concat(names, ", "), 4)
		end
	elseif cmd == "friend" or cmd == "friends" then
		local sub = Rise.Lower(words[2] or "")
		local name = Rise.Lower(words[3] or "")
		if cmd == "friends" or (sub ~= "add" and sub ~= "remove") then
			local names = {}
			for key in pairs(Rise.Friends) do
				table.insert(names, key)
			end
			notify("Friends", #names > 0 and table.concat(names, ", ") or "No friends", 3)
		elseif sub == "add" and name ~= "" then
			Rise.Friends[name] = true
			if Rise.RefreshFriendsPage then
				Rise.RefreshFriendsPage()
			end
			notify("Friends", "Added " .. name, 2)
			Rise.QueueSave()
		elseif sub == "remove" and name ~= "" then
			Rise.Friends[name] = nil
			if Rise.RefreshFriendsPage then
				Rise.RefreshFriendsPage()
			end
			notify("Friends", "Removed " .. name, 2)
			Rise.QueueSave()
		end
	elseif cmd == "modules" then
		local cat = rest
		local lines = {}
		for _, mod in ipairs(Rise.Modules) do
			if cat == "" or Rise.Lower(mod.Category) == Rise.Lower(cat) then
				table.insert(lines, mod.Name .. (mod.Enabled and " [on]" or ""))
			end
		end
		print("[Rise] modules:\n" .. table.concat(lines, "\n"))
		notify("Modules", #lines .. " modules (see F9 console)", 3)
	elseif cmd == "selfdestruct" then
		Rise.SelfDestruct()
	elseif cmd == "uninject" then
		Rise.Uninject()
	else
		notify("Rise", "Unknown command ." .. cmd .. " - try .help", 3)
	end
	return true
end

-- Uninject / self destruct -----------------------------------------------------------

function Rise.Uninject()
	if Rise._Uninjected then
		return
	end
	Rise._Uninjected = true
	Rise.Alive = false
	for _, mod in ipairs(Rise.Modules) do
		if mod.Enabled then
			pcall(Rise.SetEnabled, mod.Name, false, true)
		end
	end
	Rise.RestoreSpeed()
	for i = #Rise.Cleanups, 1, -1 do
		pcall(Rise.Cleanups[i])
	end
	for i = #Rise.Connections, 1, -1 do
		pcall(function()
			Rise.Connections[i]:Disconnect()
		end)
	end
	if Rise.BlurEffect then
		pcall(function()
			Rise.BlurEffect.Enabled = false
			Rise.BlurEffect:Destroy()
		end)
	end
	if Rise.ScreenGui then
		pcall(function()
			Rise.ScreenGui:Destroy()
		end)
		Rise.ScreenGui = nil
	end
	local env = getgenv and getgenv() or nil
	if env ~= nil and env.RiseClient == Rise then
		env.RiseClient = nil
		env.Rise = nil
	end
	if shared ~= nil and shared.RiseClient == Rise then
		shared.RiseClient = nil
	end
	print("[Rise] unloaded")
end

function Rise.SelfDestruct()
	if Rise._Uninjected then
		return
	end
	if Rise.Notify then
		pcall(Rise.Notify, "Rise", "Self destructed", 1)
	end
	task.delay(0.25, function()
		Rise.Uninject()
	end)
end

-- Script API ----------------------------------------------------------------------------

function Rise.AddModule(def)
	local mod = Rise.RegisterModule(def)
	if Rise.ScreenGui ~= nil and Rise.BuildModuleCard ~= nil and Rise.ModulesScroll ~= nil then
		local card = Rise.BuildModuleCard(Rise.ModulesScroll, mod, 100000 + #Rise.Modules)
		card.Frame.LayoutOrder = 100000 + #Rise.Modules
		if Rise.SearchBox then
			Rise.ApplyModuleFilter(Rise.SearchBox.Text)
		end
	end
	return mod
end
Rise.RegisterModuleAPI = Rise.AddModule

-- Input, binds, capture ------------------------------------------------------------------

local function installInput()
	local uis = Rise.UserInputService
	if uis == nil then
		return
	end
	Rise.Connect(uis.InputBegan, function(input, gameProcessed)
		if not Rise.Alive then
			return
		end
		-- bind capture wins over everything
		if Rise.CapturingBind ~= nil then
			local capture = Rise.CapturingBind
			local keyName = nil
			if input.KeyCode ~= nil and input.KeyCode ~= Enum.KeyCode.Unknown then
				keyName = input.KeyCode.Name
			elseif input.UserInputType == Enum.UserInputType.MouseButton1 then
				keyName = "MouseButton1"
			elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
				keyName = "MouseButton2"
			end
			if keyName == "Escape" then
				Rise.CapturingBind = nil
				if capture.Paint then
					pcall(capture.Paint)
				end
				return
			end
			if keyName ~= nil then
				Rise.CapturingBind = nil
				if capture.GUI then
					Rise.GUISettings.Bind = keyName
					if capture.Paint then
						pcall(capture.Paint)
					end
					if Rise.QueueSave then
						Rise.QueueSave()
					end
				elseif capture.Mod then
					capture.Mod.Bind = keyName
					Rise.RefreshCard(capture.Mod)
					if capture.Paint then
						pcall(capture.Paint)
					end
					if Rise.QueueSave then
						Rise.QueueSave()
					end
				end
			end
			return
		end

		local focused = nil
		pcall(function()
			focused = uis:GetFocusedTextBox()
		end)
		if focused ~= nil and focused ~= Rise.SearchBox then
			return
		end

		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			Rise.TrackClicks()
		end

		local keyName = nil
		if input.KeyCode ~= nil then
			pcall(function()
				keyName = input.KeyCode.Name
			end)
		end
		if keyName == nil then
			return
		end

		if keyName == Rise.GUISettings.Bind then
			Rise.GUIToggle()
			return
		end

		if keyName == "RightBracket" then
			local iface = Rise.ModulesByName["Interface"]
			if iface ~= nil and iface.Enabled and iface.Values["Tab GUI"] == true and Rise.TabGUI ~= nil then
				Rise.TabGUI.Open = not Rise.TabGUI.Open
				if Rise.HUDTabGUI then
					pcall(function()
						Rise.HUDTabGUI.Visible = Rise.TabGUI.Open
					end)
				end
				if Rise.TabGUI.Open then
					Rise.RenderTabGUI()
				end
				return
			end
		end

		if Rise.TabGUI ~= nil and Rise.TabGUI.Open then
			if Rise.TabGUIKey(keyName) then
				return
			end
		end

		for _, mod in ipairs(Rise.Modules) do
			if mod.Bind ~= nil and mod.Bind == keyName then
				Rise.SetEnabled(mod.Name, nil)
			end
		end
	end)
end

local function installChatHook()
	if not (hookmetamethod and getnamecallmethod and checkcaller and newcclosure) then
		return
	end
	if Rise._chatHookInstalled then
		return
	end
	local ok = pcall(function()
		local old
		old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
			if Rise.Alive and not checkcaller() and getnamecallmethod() == "FireServer" then
				local args = { ... }
				local first = args[1]
				if type(first) == "string" and string.sub(first, 1, 1) == "." then
					local selfName = ""
					pcall(function()
						selfName = tostring(self.Name)
					end)
					if string.find(selfName, "Chat", 1, true) or selfName == "SayMessageRequest" then
						task.spawn(function()
							local okRun, err = pcall(Rise.RunCommand, first)
							if not okRun then
								warn("[Rise] command error: " .. tostring(err))
							end
						end)
						return
					end
				end
			end
			return old(self, ...)
		end))
		Rise._chatHookInstalled = true
	end)
	if not ok then
		Rise._chatHookInstalled = false
	end
end

-- Character watching (ToolActive for No Slow, originals per spawn) -----------------------

local charConns = {}

local function disconnectCharConns()
	for _, conn in ipairs(charConns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	charConns = {}
end

local function watchTool(tool)
	if tool == nil or not tool:IsA("Tool") then
		return
	end
	local function mark()
		R.ToolActive = true
		task.delay(0.35, function()
			R.ToolActive = false
		end)
	end
	local c1 = tool.Activated:Connect(mark)
	local c2 = tool.Deactivated:Connect(function()
		R.ToolActive = false
	end)
	table.insert(charConns, c1)
	table.insert(charConns, c2)
end

local function setupCharacter(char)
	disconnectCharConns()
	if char == nil then
		return
	end
	task.spawn(function()
		Rise.Wait(0.1)
		if Rise.Alive then
			Rise.CaptureOriginals()
		end
	end)
	for _, tool in ipairs(char:GetChildren()) do
		watchTool(tool)
	end
	local c = char.DescendantAdded:Connect(function(desc)
		watchTool(desc)
	end)
	table.insert(charConns, c)
	if Rise.LocalPlayer then
		local backpack = Rise.LocalPlayer:FindFirstChild("Backpack")
		if backpack then
			for _, tool in ipairs(backpack:GetChildren()) do
				watchTool(tool)
			end
			local c2 = backpack.DescendantAdded:Connect(function(desc)
				watchTool(desc)
			end)
			table.insert(charConns, c2)
		end
	end
	-- re-apply Step hip height for the new character
	if Rise.IsEnabled("Step") and Rise.Features["Step"].OnEnable then
		pcall(Rise.Features["Step"].OnEnable, Rise.ModulesByName["Step"])
	end
end

-- Init --------------------------------------------------------------------------------------

function Rise.Init()
	if Rise._Uninjected then
		return Rise
	end
	-- take over from a previous Rise load in this session
	local env = getgenv and getgenv() or nil
	if env ~= nil and env.RiseClient ~= nil and env.RiseClient ~= Rise and env.RiseClient.Uninject then
		pcall(function()
			env.RiseClient.Uninject()
		end)
	end

	Rise.BuildGUI()
	Rise.BuildHUD()
	Rise.RefreshHUDVisibility()
	Rise.RefreshArraylist()

	local savedDefault = Rise.StorageRead(Rise.ProfilePath("default"))
	if savedDefault ~= nil then
		local data = Rise.Deserialize(savedDefault)
		if data ~= nil then
			Rise.ApplyConfigData(data)
		end
	end
	if Rise.Theme == nil or Rise.Theme.Name == nil then
		Rise.Theme = Rise.Themes[1]
	end
	if Rise.RefreshThemeCards then
		pcall(Rise.RefreshThemeCards)
	end

	if Rise.LocalPlayer ~= nil then
		Rise.Connect(Rise.LocalPlayer.CharacterAdded, function(char)
			setupCharacter(char)
		end)
		local char = Rise.GetCharacter()
		if char then
			setupCharacter(char)
		end
	end

	if Rise.RunService ~= nil then
		local heartbeatWarned = false
		Rise.Connect(Rise.RunService.Heartbeat, function(dt)
			if not Rise.Alive then
				return
			end
			local ok, err = pcall(Rise.FeaturesTick, dt)
			if not ok and not heartbeatWarned then
				heartbeatWarned = true
				warn("[Rise] tick error: " .. tostring(err))
			end
		end)
		Rise.Connect(Rise.RunService.RenderStepped, function(dt)
			if not Rise.Alive then
				return
			end
			pcall(Rise.FeaturesRender, dt)
		end)
	end

	installInput()
	installChatHook()

	local env2 = getgenv and getgenv() or nil
	if env2 ~= nil then
		env2.RiseClient = Rise
		env2.Rise = Rise
	end
	if shared ~= nil then
		shared.RiseClient = Rise
	end

	Rise.CaptureOriginals()
	if Rise.Notify then
		pcall(Rise.Notify, "Rise", "Loaded - press " .. Rise.ShortKey(Rise.GUISettings.Bind) .. " to open, .help for commands", 5)
	end
	print("[Rise] loaded (BedWars) - press " .. Rise.ShortKey(Rise.GUISettings.Bind) .. " to open the ClickGUI")
	return Rise
end

Rise.Init()
return Rise
