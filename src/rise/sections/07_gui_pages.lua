-- Window, sidebar, pages (themes / configs / friends / settings) ---------------

local H = Rise.GUIHelpers
local PAGES = { "Combat", "Movement", "Render", "Utility", "Ghost", "Themes", "Configs", "Friends", "Settings" }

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
	Rise.Connect(list:GetPropertyChangedSignal("AbsoluteContentSize"), function()
		pcall(function()
			scroll.CanvasSize = UDim2.fromOffset(0, list.AbsoluteContentSize.Y + 10)
		end)
	end)
	return scroll, list
end

local function pageButton(parent, text, accent)
	local btn = Instance.new("TextButton")
	btn.AutoButtonColor = false
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 13
	btn.Text = text
	btn.Size = UDim2.fromOffset(150, 32)
	btn.BackgroundColor3 = accent and Rise.Theme.Accent or Rise.Theme.CardHover
	btn.TextColor3 = Color3.fromRGB(255, 255, 255)
	btn.BorderSizePixel = 0
	btn.Parent = parent
	H.Corner(btn, 6)
	if accent then
		H.Reg(btn, "AccentBg")
	else
		H.Reg(btn, "CardHover")
	end
	return btn
end

function Rise.SetTheme(theme, silent)
	if theme == nil then
		return
	end
	Rise.Theme = theme
	H.Paint(theme)
	for _, card in pairs(Rise.Cards) do
		Rise.RefreshCard(card.Mod)
	end
	if Rise.RefreshArraylist then
		pcall(Rise.RefreshArraylist)
	end
	if Rise.RefreshNav then
		pcall(Rise.RefreshNav)
	end
	if Rise.RefreshThemeCards then
		pcall(Rise.RefreshThemeCards)
	end
	if Rise.RefreshCrosshair then
		pcall(Rise.RefreshCrosshair)
	end
	if not silent and Rise.QueueSave then
		Rise.QueueSave()
	end
end

local function buildThemesPage(parent)
	local scroll, list = buildScrollPage(parent)
	local cards = {}
	local order = 0
	local rowFrame = nil
	local col = 0
	for ti, theme in ipairs(Rise.Themes) do
		if col == 0 then
			order = order + 1
			rowFrame = Instance.new("Frame")
			rowFrame.BackgroundTransparency = 1
			rowFrame.Size = UDim2.new(1, -20, 0, 76)
			rowFrame.LayoutOrder = order
			rowFrame.Parent = scroll
			local rowList = Instance.new("UIListLayout")
			rowList.FillDirection = Enum.FillDirection.Horizontal
			rowList.SortOrder = Enum.SortOrder.LayoutOrder
			rowList.Padding = UDim.new(0, 8)
			rowList.HorizontalAlignment = Enum.HorizontalAlignment.Center
			rowList.Parent = rowFrame
		end
		col = col + 1
		local card = Instance.new("TextButton")
		card.AutoButtonColor = false
		card.Text = ""
		card.Size = UDim2.fromOffset(168, 72)
		card.LayoutOrder = col
		card.BackgroundColor3 = Rise.Theme.Card
		card.Parent = rowFrame
		H.Corner(card, 6)
		H.Reg(card, "Card")
		local strokeInst = H.Stroke(card, nil, 0.7)
		local swatchL = Instance.new("Frame")
		swatchL.BackgroundColor3 = theme.Accent
		swatchL.BorderSizePixel = 0
		swatchL.Position = UDim2.fromOffset(6, 6)
		swatchL.Size = UDim2.new(0.5, -9, 0, 30)
		swatchL.Parent = card
		H.Corner(swatchL, 4)
		local swatchR = Instance.new("Frame")
		swatchR.BackgroundColor3 = theme.AccentDark
		swatchR.BorderSizePixel = 0
		swatchR.Position = UDim2.new(0.5, 3, 0, 6)
		swatchR.Size = UDim2.new(0.5, -9, 0, 30)
		swatchR.Parent = card
		H.Corner(swatchR, 4)
		local nameLabel = H.Label(card, theme.Name, 13, nil, true)
		nameLabel.Position = UDim2.fromOffset(8, 44)
		nameLabel.Size = UDim2.new(1, -16, 0, 20)
		local capturedTheme = theme
		local capturedCard = card
		local capturedStroke = strokeInst
		card.MouseButton1Click:Connect(function()
			Rise.SetTheme(capturedTheme)
			if Rise.Notify then
				pcall(Rise.Notify, "Theme", capturedTheme.Name, 2)
			end
		end)
		table.insert(cards, { Theme = theme, Card = capturedCard, Stroke = capturedStroke })
		if col >= 3 then
			col = 0
		end
	end
	Rise.RefreshThemeCards = function()
		for _, entry in ipairs(cards) do
			local selected = Rise.Theme ~= nil and Rise.Theme.Name == entry.Theme.Name
			pcall(function()
				entry.Stroke.Color = selected and Rise.Theme.Accent or Rise.Theme.Border
				entry.Stroke.Thickness = selected and 2 or 1
				entry.Stroke.Transparency = selected and 0 or 0.55
			end)
		end
	end
	return scroll
end

local function buildConfigsPage(parent)
	local scroll, list = buildScrollPage(parent)
	local function addRow(height)
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -24, 0, height or 36)
		row.LayoutOrder = #scroll:GetChildren()
		row.Parent = scroll
		return row
	end
	local title = H.Label(scroll, "Save / load Rise configs for BedWars", 13, Rise.Theme.Subtle, false)
	title.Size = UDim2.new(1, -24, 0, 20)

	local inputRow = addRow(34)
	local nameBox = Instance.new("TextBox")
	nameBox.BackgroundColor3 = Rise.Theme.Card
	nameBox.BorderSizePixel = 0
	nameBox.Font = Enum.Font.Gotham
	nameBox.TextSize = 14
	nameBox.PlaceholderColor3 = Rise.Theme.Subtle
	nameBox.PlaceholderText = Rise.ConfigName or "default"
	nameBox.TextColor3 = Rise.Theme.Text
	nameBox.Text = Rise.ConfigName or "default"
	nameBox.Size = UDim2.fromOffset(240, 32)
	nameBox.Parent = inputRow
	H.Corner(nameBox, 6)
	H.Reg(nameBox, "Card")

	local btnRow = addRow(36)
	local saveBtn = pageButton(btnRow, "Save", true)
	saveBtn.Size = UDim2.fromOffset(120, 32)
	local loadBtn = pageButton(btnRow, "Load", false)
	loadBtn.Position = UDim2.fromOffset(132, 0)
	loadBtn.Size = UDim2.fromOffset(120, 32)
	local delBtn = pageButton(btnRow, "Delete", false)
	delBtn.Position = UDim2.fromOffset(264, 0)
	delBtn.Size = UDim2.fromOffset(120, 32)

	local listLabel = H.Label(scroll, "", 13, Rise.Theme.Subtle, false)
	listLabel.Size = UDim2.new(1, -24, 0, 120)
	listLabel.TextWrapped = true
	listLabel.TextYAlignment = Enum.TextYAlignment.Top

	local function refreshList()
		local names = Rise.ListProfiles()
		listLabel.Text = "Profiles: " .. table.concat(names, ", ") .. "\nCurrent: " .. tostring(Rise.ConfigName)
		nameBox.PlaceholderText = Rise.ConfigName or "default"
	end
	saveBtn.MouseButton1Click:Connect(function()
		local name = string.gsub(nameBox.Text or "", "%s+", "_")
		if name == "" then
			name = "default"
		end
		Rise.SaveProfileToDisk(name)
		Rise.ConfigName = name
		refreshList()
		if Rise.Notify then
			pcall(Rise.Notify, "Config", "Saved " .. name, 2)
		end
	end)
	loadBtn.MouseButton1Click:Connect(function()
		local name = string.gsub(nameBox.Text or "", "%s+", "_")
		if name == "" then
			name = "default"
		end
		local ok, err = Rise.LoadProfileFromDisk(name)
		refreshList()
		if Rise.Notify then
			pcall(Rise.Notify, "Config", ok and ("Loaded " .. name) or tostring(err), 3)
		end
	end)
	delBtn.MouseButton1Click:Connect(function()
		local name = string.gsub(nameBox.Text or "", "%s+", "_")
		local ok = Rise.DeleteProfileFromDisk(name)
		refreshList()
		if Rise.Notify then
			pcall(Rise.Notify, "Config", ok and ("Deleted " .. name) or "Cannot delete the default profile", 3)
		end
	end)
	refreshList()
	Rise.RefreshConfigsPage = refreshList
	return scroll
end

local function buildFriendsPage(parent)
	local scroll, list = buildScrollPage(parent)
	local title = H.Label(scroll, "Friends are excluded from targeting and recoloured in ESP", 13, Rise.Theme.Subtle, false)
	title.Size = UDim2.new(1, -24, 0, 20)
	local inputRow = Instance.new("Frame")
	inputRow.BackgroundTransparency = 1
	inputRow.Size = UDim2.new(1, -24, 0, 34)
	inputRow.Parent = scroll
	local nameBox = Instance.new("TextBox")
	nameBox.BackgroundColor3 = Rise.Theme.Card
	nameBox.BorderSizePixel = 0
	nameBox.Font = Enum.Font.Gotham
	nameBox.TextSize = 14
	nameBox.PlaceholderColor3 = Rise.Theme.Subtle
	nameBox.PlaceholderText = "Roblox username"
	nameBox.TextColor3 = Rise.Theme.Text
	nameBox.Text = ""
	nameBox.Size = UDim2.fromOffset(240, 32)
	nameBox.Parent = inputRow
	H.Corner(nameBox, 6)
	H.Reg(nameBox, "Card")
	local addBtn = pageButton(inputRow, "Add Friend", true)
	addBtn.Position = UDim2.fromOffset(252, 0)
	addBtn.Size = UDim2.fromOffset(130, 32)

	local listFrame = Instance.new("Frame")
	listFrame.BackgroundTransparency = 1
	listFrame.AutomaticSize = Enum.AutomaticSize.Y
	listFrame.Size = UDim2.new(1, -24, 0, 0)
	listFrame.Parent = scroll
	local flist = Instance.new("UIListLayout")
	flist.SortOrder = Enum.SortOrder.LayoutOrder
	flist.Padding = UDim.new(0, 4)
	flist.Parent = listFrame

	local function rebuild()
		for _, child in ipairs(listFrame:GetChildren()) do
			if child:IsA("Frame") then
				child:Destroy()
			end
		end
		local names = {}
		for name in pairs(Rise.Friends) do
			table.insert(names, name)
		end
		table.sort(names)
		for i, name in ipairs(names) do
			local row = Instance.new("Frame")
			row.BackgroundColor3 = Rise.Theme.Card
			row.BorderSizePixel = 0
			row.Size = UDim2.new(1, 0, 0, 32)
			row.LayoutOrder = i
			row.Parent = listFrame
			H.Corner(row, 6)
			H.Reg(row, "Card")
			local lab = H.Label(row, name, 14, nil, false)
			lab.Position = UDim2.fromOffset(12, 6)
			lab.Size = UDim2.new(1, -80, 0, 20)
			local rem = pageButton(row, "Remove", false)
			rem.Position = UDim2.new(1, -92, 0, 4)
			rem.Size = UDim2.fromOffset(80, 24)
			local captured = name
			rem.MouseButton1Click:Connect(function()
				Rise.Friends[captured] = nil
				rebuild()
				if Rise.QueueSave then
					Rise.QueueSave()
				end
			end)
		end
		if #names == 0 then
			local lab = H.Label(listFrame, "No friends yet.", 13, Rise.Theme.Subtle, false)
			lab.Size = UDim2.new(1, 0, 0, 20)
		end
	end
	local function add()
		local name = Rise.Lower(string.gsub(nameBox.Text or "", "%s+", ""))
		if name ~= "" then
			Rise.Friends[name] = true
			nameBox.Text = ""
			rebuild()
			if Rise.QueueSave then
				Rise.QueueSave()
			end
			if Rise.Notify then
				pcall(Rise.Notify, "Friends", "Added " .. name, 2)
			end
		end
	end
	addBtn.MouseButton1Click:Connect(add)
	nameBox.FocusLost:Connect(function(entered)
		if entered then
			add()
		end
	end)
	rebuild()
	Rise.RefreshFriendsPage = rebuild
	return scroll
end

local function buildSettingsPage(parent)
	local scroll, list = buildScrollPage(parent)
	local order = 0
	local function nextRow(height)
		order = order + 1
		local row = Instance.new("Frame")
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, -24, 0, height or 36)
		row.LayoutOrder = order
		row.Parent = scroll
		return row
	end

	local scaleCtl = Rise.BuildSliderRow(scroll, {
		Label = "GUI Scale", Min = 0.7, Max = 1.4, Value = Rise.GUISettings.Scale, Unit = "x", Step = 0.05,
		OnChange = function(v)
			Rise.GUISettings.Scale = v
			if Rise.WindowScale then
				pcall(function()
					Rise.WindowScale.Scale = v
				end)
			end
			if Rise.QueueSave then
				Rise.QueueSave()
			end
		end,
	})
	scaleCtl.Frame.LayoutOrder = 1

	local blurRow = nextRow(32)
	local blurLabel = H.Label(blurRow, "Blur Background", 14, nil, false)
	blurLabel.Position = UDim2.fromOffset(2, 6)
	blurLabel.Size = UDim2.new(1, -70, 0, 20)
	do
		-- mini switch built inline so it reads Rise.GUISettings
		local trackPos = UDim2.new(1, -38, 0, 8)
		local holder = Instance.new("Frame")
		holder.BackgroundTransparency = 1
		holder.Position = trackPos
		holder.Size = UDim2.fromOffset(30, 16)
		holder.Parent = blurRow
		local sw = Instance.new("TextButton")
		sw.AutoButtonColor = false
		sw.Text = ""
		sw.Size = UDim2.fromOffset(30, 16)
		sw.BackgroundColor3 = Rise.GUISettings.Blur and Rise.Theme.Accent or Rise.Theme.SwitchOff
		sw.Parent = holder
		H.Corner(sw, 8)
		H.Reg(sw, "SwitchOff")
		local knob = Instance.new("Frame")
		knob.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		knob.BorderSizePixel = 0
		knob.Size = UDim2.fromOffset(12, 12)
		knob.Position = UDim2.fromOffset(Rise.GUISettings.Blur and 16 or 2, 2)
		knob.Parent = sw
		H.Corner(knob, 6)
		sw.MouseButton1Click:Connect(function()
			Rise.GUISettings.Blur = not Rise.GUISettings.Blur
			pcall(function()
				sw.BackgroundColor3 = Rise.GUISettings.Blur and Rise.Theme.Accent or Rise.Theme.SwitchOff
				knob.Position = UDim2.fromOffset(Rise.GUISettings.Blur and 16 or 2, 2)
			end)
			if Rise.UpdateBlur then
				Rise.UpdateBlur()
			end
			if Rise.QueueSave then
				Rise.QueueSave()
			end
		end)
		Rise.BlurSwitch = { Track = sw, Knob = knob }
	end

	local bindRow = nextRow(32)
	local bindLabel = H.Label(bindRow, "GUI Bind", 14, nil, false)
	bindLabel.Position = UDim2.fromOffset(2, 6)
	bindLabel.Size = UDim2.new(1, -120, 0, 20)
	local bindBtn = pageButton(bindRow, Rise.ShortKey(Rise.GUISettings.Bind), false)
	bindBtn.Position = UDim2.new(1, -110, 0, 2)
	bindBtn.Size = UDim2.fromOffset(100, 28)
	bindBtn.MouseButton1Click:Connect(function()
		Rise.CapturingBind = {
			GUI = true,
			Paint = function()
				bindBtn.Text = Rise.ShortKey(Rise.GUISettings.Bind)
			end,
		}
		bindBtn.Text = "..."
	end)
	Rise.GUIBindButton = bindBtn

	local hint = H.Label(scroll, "Press " .. Rise.ShortKey(Rise.GUISettings.Bind) .. " to open. Type .help in chat for commands, or search modules above (a leading . runs a command).", 12, Rise.Theme.Subtle, false)
	hint.Size = UDim2.new(1, -24, 0, 36)
	hint.TextWrapped = true
	hint.LayoutOrder = order + 1

	local destructBtn = pageButton(scroll, "Self Destruct", false)
	destructBtn.BackgroundColor3 = Color3.fromRGB(180, 50, 55)
	destructBtn.Size = UDim2.fromOffset(180, 34)
	destructBtn.LayoutOrder = order + 2
	destructBtn.MouseButton1Click:Connect(function()
		if Rise.SelfDestruct then
			Rise.SelfDestruct()
		end
	end)
	local uninjectBtn = pageButton(scroll, "Uninject", false)
	uninjectBtn.Size = UDim2.fromOffset(180, 34)
	uninjectBtn.LayoutOrder = order + 3
	uninjectBtn.MouseButton1Click:Connect(function()
		if Rise.Uninject then
			Rise.Uninject()
		end
	end)
	return scroll
end

-- Window ------------------------------------------------------------------------

function Rise.BuildGUI()
	if Rise.ScreenGui ~= nil then
		return
	end
	local parent = nil
	local gethuiFn = Rise.ExecGlobal("gethui")
	if gethuiFn then
		local ok, res = pcall(gethuiFn)
		if ok then
			parent = res
		end
	end
	if parent == nil then
		local ok, res = pcall(function()
			return game:GetService("CoreGui")
		end)
		if ok then
			parent = res
		end
	end
	if parent == nil and Rise.LocalPlayer then
		parent = Rise.LocalPlayer.PlayerGui
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "Rise"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 999999
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Global
	pcall(function()
		gui.IgnoreGuiInset = true
	end)
	gui.Parent = parent
	Rise.ScreenGui = gui

	-- backdrop blur (Rise screenshots show the game blurred behind the GUI)
	if Rise.Lighting then
		pcall(function()
			local blur = Instance.new("BlurEffect")
			blur.Name = "RiseBlur"
			blur.Size = 12
			blur.Enabled = false
			blur.Parent = Rise.Lighting
			Rise.BlurEffect = blur
		end)
	end
	Rise.UpdateBlur = function()
		if Rise.BlurEffect then
			pcall(function()
				Rise.BlurEffect.Enabled = Rise.GUIOpen and Rise.GUISettings.Blur == true
			end)
		end
	end

	local window = Instance.new("Frame")
	window.Name = "Window"
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromOffset(760, 480)
	window.BackgroundColor3 = Rise.Theme.Bg
	window.BorderSizePixel = 0
	window.ClipsDescendants = true
	window.Visible = false
	window.Parent = gui
	H.Corner(window, 10)
	H.Reg(window, "Bg")
	H.Stroke(window, nil, 0.45)
	Rise.WindowFrame = window

	local scale = Instance.new("UIScale")
	scale.Scale = Rise.GUISettings.Scale or 1
	scale.Parent = window
	Rise.WindowScale = scale

	local sidebar = Instance.new("Frame")
	sidebar.BackgroundColor3 = Rise.Theme.Sidebar
	sidebar.BorderSizePixel = 0
	sidebar.Size = UDim2.new(0, 178, 1, 0)
	sidebar.Parent = window
	H.Reg(sidebar, "Sidebar")

	local title = H.Label(sidebar, "Rise", 30, nil, true)
	title.Position = UDim2.fromOffset(18, 12)
	title.Size = UDim2.fromOffset(90, 38)
	local version = H.Label(sidebar, "v" .. Rise.Version, 11, Rise.Theme.Accent, true)
	version.Position = UDim2.fromOffset(92, 22)
	version.Size = UDim2.fromOffset(80, 16)
	H.Reg(version, "AccentText")
	local sub = H.Label(sidebar, "bedwars", 11, Rise.Theme.Subtle, false)
	sub.Position = UDim2.fromOffset(20, 48)
	sub.Size = UDim2.fromOffset(120, 16)
	H.Reg(sub, "Subtle")

	local navHolder = Instance.new("Frame")
	navHolder.BackgroundTransparency = 1
	navHolder.Position = UDim2.fromOffset(0, 76)
	navHolder.Size = UDim2.new(1, 0, 1, -76)
	navHolder.Parent = sidebar
	local navList = Instance.new("UIListLayout")
	navList.SortOrder = Enum.SortOrder.LayoutOrder
	navList.Padding = UDim.new(0, 4)
	navList.Parent = navHolder

	local userLabel = H.Label(sidebar, Rise.LocalPlayer and Rise.LocalPlayer.Name or "", 12, Rise.Theme.Subtle, false)
	userLabel.Position = UDim2.new(0, 18, 1, -26)
	userLabel.Size = UDim2.fromOffset(150, 16)
	H.Reg(userLabel, "Subtle")

	-- main area
	local main = Instance.new("Frame")
	main.BackgroundTransparency = 1
	main.Position = UDim2.fromOffset(178, 0)
	main.Size = UDim2.new(1, -178, 1, 0)
	main.Parent = window

	local pageTitle = H.Label(main, "Combat", 20, nil, false)
	pageTitle.Position = UDim2.fromOffset(18, 12)
	pageTitle.Size = UDim2.fromOffset(300, 26)
	Rise.PageTitle = pageTitle

	local searchBox = Instance.new("TextBox")
	searchBox.BackgroundColor3 = Rise.Theme.Card
	searchBox.BorderSizePixel = 0
	searchBox.Font = Enum.Font.Gotham
	searchBox.TextSize = 13
	searchBox.PlaceholderColor3 = Rise.Theme.Subtle
	searchBox.PlaceholderText = "Search modules..."
	searchBox.TextColor3 = Rise.Theme.Text
	searchBox.Text = ""
	searchBox.Position = UDim2.new(1, -228, 0, 10)
	searchBox.Size = UDim2.fromOffset(208, 30)
	searchBox.Parent = main
	searchBox.ClearTextOnFocus = false
	H.Corner(searchBox, 15)
	H.Reg(searchBox, "Card")
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		if Rise.GUIPage == "Themes" or Rise.GUIPage == "Configs" or Rise.GUIPage == "Friends" or Rise.GUIPage == "Settings" then
			return
		end
		Rise.ApplyModuleFilter(searchBox.Text)
	end)
	searchBox.FocusLost:Connect(function(entered)
		if entered and Rise.StringStartsWithDot and Rise.StringStartsWithDot(searchBox.Text) then
			local cmd = searchBox.Text
			searchBox.Text = ""
			if Rise.RunCommand then
				Rise.RunCommand(cmd)
			end
		end
	end)
	Rise.SearchBox = searchBox

	local divider = Instance.new("Frame")
	divider.BackgroundColor3 = Rise.Theme.Border
	divider.BackgroundTransparency = 0.5
	divider.BorderSizePixel = 0
	divider.Position = UDim2.fromOffset(18, 46)
	divider.Size = UDim2.new(1, -36, 0, 1)
	divider.Parent = main
	H.Reg(divider, "Border")

	local content = Instance.new("Frame")
	content.BackgroundTransparency = 1
	content.Position = UDim2.fromOffset(0, 52)
	content.Size = UDim2.new(1, 0, 1, -52)
	content.Parent = main

	-- modules page: one scrolling list, category headers + all cards
	local modulesScroll, modulesList = buildScrollPage(content)
	Rise.ModulesScroll = modulesScroll
	local order = 0
	local categoryHeaders = {}
	for ci, cat in ipairs(Rise.Categories) do
		order = order + 1
		local header = H.Label(modulesScroll, cat, 15, nil, true)
		header.Size = UDim2.new(1, -36, 0, 22)
		header.LayoutOrder = order
		categoryHeaders[cat] = header
		for mi, mod in ipairs(Rise.Modules) do
			if mod.Category == cat then
				order = order + 1
				local card = Rise.BuildModuleCard(modulesScroll, mod, order)
				card.Frame.LayoutOrder = order
			end
		end
	end
	Rise.CategoryHeaders = categoryHeaders

	local themesPage = buildThemesPage(content)
	local configsPage = buildConfigsPage(content)
	local friendsPage = buildFriendsPage(content)
	local settingsPage = buildSettingsPage(content)
	Rise.Pages = {
		Themes = themesPage,
		Configs = configsPage,
		Friends = friendsPage,
		Settings = settingsPage,
	}
	themesPage.Visible = false
	configsPage.Visible = false
	friendsPage.Visible = false
	settingsPage.Visible = false

	-- nav buttons
	local navOrder = 0
	for _, page in ipairs(PAGES) do
		navOrder = navOrder + 1
		local btn = Instance.new("TextButton")
		btn.AutoButtonColor = false
		btn.BackgroundTransparency = 1
		btn.Font = Rise.FontSemibold
		btn.TextSize = 15
		btn.Text = "  " .. page
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.TextColor3 = Rise.Theme.Subtle
		btn.Size = UDim2.new(1, -12, 0, 36)
		btn.LayoutOrder = navOrder
		btn.Parent = navHolder
		H.Reg(btn, "Text")
		local captured = page
		btn.MouseButton1Click:Connect(function()
			Rise.SetGUIPage(captured)
		end)
		Rise.NavButtons[page] = btn
	end

	Rise.RefreshNav = function()
		for page, btn in pairs(Rise.NavButtons) do
			local selected = Rise.GUIPage == page
			pcall(function()
				btn.BackgroundTransparency = selected and 0 or 1
				btn.BackgroundColor3 = Rise.Theme.Accent
				btn.TextColor3 = selected and Color3.fromRGB(255, 255, 255) or Rise.Theme.Subtle
			end)
		end
	end

	Rise.SetGUIPage = function(page)
		Rise.GUIPage = page
		local isModulePage = Rise.TableContains and Rise.TableContains(Rise.Categories, page)
		modulesScroll.Visible = isModulePage
		themesPage.Visible = page == "Themes"
		configsPage.Visible = page == "Configs"
		friendsPage.Visible = page == "Friends"
		settingsPage.Visible = page == "Settings"
		pageTitle.Text = page
		if page == "Themes" and Rise.RefreshThemeCards then
			Rise.RefreshThemeCards()
		end
		if page == "Configs" and Rise.RefreshConfigsPage then
			Rise.RefreshConfigsPage()
		end
		if page == "Friends" and Rise.RefreshFriendsPage then
			Rise.RefreshFriendsPage()
		end
		if Rise.RefreshNav then
			Rise.RefreshNav()
		end
		if page ~= "Themes" then
			Rise.CloseDropdowns()
		end
	end

	-- dragging by the title bar area
	local dragHandle = Instance.new("Frame")
	dragHandle.BackgroundTransparency = 1
	dragHandle.Position = UDim2.fromOffset(178, 0)
	dragHandle.Size = UDim2.fromOffset(330, 44)
	dragHandle.Parent = window
	dragHandle.ZIndex = 3
	pageTitle.ZIndex = 4
	Rise.AddDragHandler(dragHandle, function(delta)
		Rise.WindowDragOffset = Vector2.new((Rise.WindowDragOffset or Vector2.new(0, 0)).X + delta.X, (Rise.WindowDragOffset or Vector2.new(0, 0)).Y + delta.Y)
		if Rise.WindowFrame then
			Rise.WindowFrame.Position = UDim2.new(0.5, Rise.WindowDragOffset.X, 0.5, Rise.WindowDragOffset.Y)
		end
	end)
	Rise.WindowDragOffset = Vector2.new(0, 0)

	Rise.RefreshNav()
	Rise.ApplyModuleFilter("")
end

Rise.WindowDragOffset = Vector2.new(0, 0)

function Rise.TableContains(tbl, value)
	for _, v in ipairs(tbl) do
		if v == value then
			return true
		end
	end
	return false
end

function Rise.StringStartsWithDot(text)
	return type(text) == "string" and string.sub(text, 1, 1) == "."
end

function Rise.ApplyModuleFilter(text)
	local query = Rise.Lower(text or "")
	if query == "" then
		for _, mod in ipairs(Rise.Modules) do
			local card = Rise.Cards[mod.Name]
			local inCat = mod.Category == Rise.GUIPage
			if card then
				card.Frame.Visible = inCat
			end
		end
		for cat, header in pairs(Rise.CategoryHeaders) do
			header.Visible = cat == Rise.GUIPage
		end
		Rise.PageTitle.Text = Rise.GUIPage
		return
	end
	Rise.PageTitle.Text = "Search"
	local visibleByCat = {}
	for _, mod in ipairs(Rise.Modules) do
		local match = Rise.Contains(mod.Name, query) or Rise.Contains(mod.Desc, query)
		if not match then
			for _, setting in ipairs(mod.Settings) do
				if Rise.Contains(setting.Name, query) then
					match = true
					break
				end
			end
		end
		local card = Rise.Cards[mod.Name]
		if card then
			card.Frame.Visible = match
		end
		if match then
			visibleByCat[mod.Category] = true
		end
	end
	for cat, header in pairs(Rise.CategoryHeaders) do
		header.Visible = visibleByCat[cat] == true
	end
end

function Rise.GUISetVisible(on)
	if Rise.WindowFrame == nil then
		return
	end
	Rise.GUIOpen = on == true
	pcall(function()
		Rise.WindowFrame.Visible = Rise.GUIOpen
	end)
	if Rise.UpdateBlur then
		Rise.UpdateBlur()
	end
	if Rise.RefreshHUDVisibility then
		pcall(Rise.RefreshHUDVisibility)
	end
end

function Rise.GUIToggle()
	Rise.GUISetVisible(not Rise.GUIOpen)
end
