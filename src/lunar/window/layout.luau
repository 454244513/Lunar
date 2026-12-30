--!nonstrict
function Library:CreateWindow(config: {
	title: string?,
	subtitle: string?,
	anonymous: boolean?,
	theme: (string | { [string]: Color3 })?,
	themes: { [string]: { [string]: Color3 } }?,
	gameName: string?,
	translations: any,
	localeNames: { [string]: string }?,
	locale: string?,
	translator: ((string, string) -> string?)?,
	configuration: any,
}): any
	assert(type(config) == "table", "CreateWindow expects a configuration table")
	assert(config.anonymous == nil or type(config.anonymous) == "boolean", "anonymous must be a boolean")
	local palettes = table.clone(Palettes)
	local surfaces = table.clone(SurfaceTransparency)
	assert(config.themes == nil or type(config.themes) == "table", "themes must be a table")
	for name, colors in config.themes or {} do
		addTheme(palettes, surfaces, name, colors, DefaultTheme)
	end
	local theme = if config.theme == nil or config.theme == "" then DefaultTheme else config.theme
	if type(theme) == "table" then
		addTheme(palettes, surfaces, "Custom", theme, DefaultTheme)
		theme = "Custom"
	end
	local selectedTheme = findTheme(palettes, theme)
	assert(selectedTheme, "Unknown theme: " .. tostring(theme))
	assert(
		config.gameName == nil
			or (type(config.gameName) == "string" and #config.gameName > 0 and #config.gameName <= 120),
		"gameName must be 1-120 bytes"
	)
	assert(config.localeNames == nil or type(config.localeNames) == "table", "localeNames must be a table")
	assert(config.translations == nil or type(config.translations) == "table", "translations must be a table")
	assert(config.translator == nil or type(config.translator) == "function", "translator must be a function")
	local title, subtitle = config.title, config.subtitle
	assert(RunService:IsClient(), "CreateWindow must run in a LocalScript on the client")
	local player = Players.LocalPlayer
	assert(player, "LocalPlayer unavailable")
	assert(type(gethui) == "function", "gethui unavailable")
	local guiParent = gethui()
	assert(typeof(guiParent) == "Instance", "gethui must return an Instance")
	for _, child in guiParent:GetChildren() do
		assert(
			not (child:IsA("ScreenGui") and (child:GetAttribute("LunarUI") == true or child.Name == "LunarUI")),
			[[Lunar UI already exists; destroy the old window before creating another]]
		)
	end
	local self: any = setmetatable({}, Library)
	self._connections = {}
	self._columns = {}
	self._groups = {}
	self._components = {}
	self._visualTweens = {}
	self._motionConnections = {}
	self._tabs = {}
	self._toasts = {}
	self._toastSerial = 0
	self._destroyed = false
	self._moved = false
	self.Title = title or "Lunar"
	self.Subtitle = subtitle or "UI LIBRARY / PREVIEW"
	self.Player = player
	self.Translations = {}
	self.Translator = config.translator
	self.LocaleNames = table.clone(localeNames)
	self.LocaleOptions = { en = true, zh = true }
	for locale, name in config.localeNames or {} do
		local id = localeId(locale)
		assert(id and type(name) == "string" and name ~= "", "Expected locale ID and display name")
		self.LocaleNames[id] = name
		self.LocaleOptions[id] = true
	end
	self:RegisterTranslations(config.translations or {})
	local locale = if config.locale == "auto"
		then defaultLanguage(self, player)
		else self:_ResolveLocale(config.locale or "en")
	assert(locale, "Unsupported locale: " .. tostring(config.locale))
	self.Language = locale
	self.TouchEnabled = UserInputService.TouchEnabled
	self.Gui = create("ScreenGui", {
		Name = game:GetService("HttpService"):GenerateGUID(),
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 2147483647,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	})
	windows[self.Gui] = self
	self._palettes = palettes
	self._surfaceTransparency = surfaces
	self.ThemeName = selectedTheme
	self.Gui:SetAttribute("LunarUI", true)
	self.Gui:SetAttribute("LunarTheme", self.ThemeName)
	self.Gui:SetAttribute("LunarLanguage", self.Language)
	self.Root = frame("Root", self.Gui, UDim2.fromScale(1, 1))
	self.WindowHost = frame(
		"WindowHost",
		self.Root,
		UDim2.fromOffset(Theme.Sizes.BaseWidth, Theme.Sizes.BaseHeight),
		UDim2.fromScale(0.5, 0.5)
	)
	self.WindowHost.AnchorPoint = Vector2.new(0.5, 0.5)
	self.WindowHost.ZIndex = Theme.Layers.Window
	self.WindowHost.Visible = false
	self.Scale = create("UIScale", { Parent = self.WindowHost, Scale = Theme.Sizes.UIScale })
	self.WindowVisual = frame("WindowVisual", self.WindowHost, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5))
	self.WindowVisual.AnchorPoint = Vector2.new(0.5, 0.5)
	self.WindowAnimationScale = create("UIScale", { Parent = self.WindowVisual, Scale = 0.96 })
	self.WindowShadow = create("CanvasGroup", {
		Name = "WindowShadow",
		Parent = self.WindowVisual,
		Size = UDim2.new(1, 24, 1, 24),
		Position = UDim2.fromOffset(-12, -10),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		ZIndex = 1,
	})
	shadowLayers(self.WindowShadow)
	self.Window = create("CanvasGroup", {
		Name = "Window",
		Parent = self.WindowVisual,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BorderSizePixel = 0,
		GroupTransparency = 1,
		ZIndex = 2,
	})
	paint(self.Window, "BackgroundColor3", "Background")
	self:_TintSurface(self.Window, "Window")
	self.Window.Active = true
	self.Window.ClipsDescendants = true
	corner(self.Window, Theme.Radius.Window)
	stroke(self.Window, "WindowBorder")
	self.Sidebar = frame("Sidebar", self.Window, UDim2.new(0, Theme.Sizes.SidebarWidth, 1, 0))
	paint(self.Sidebar, "BackgroundColor3", "Sidebar")
	self:_TintSurface(self.Sidebar, "Sidebar")
	local rule = frame("Divider", self.Sidebar, UDim2.new(0, 1, 1, 0), UDim2.new(1, -1, 0, 0))
	paint(rule, "BackgroundColor3", "Border")
	rule.BackgroundTransparency = 0.45
	self.Content = frame(
		"Content",
		self.Window,
		UDim2.new(1, -Theme.Sizes.SidebarWidth, 1, 0),
		UDim2.fromOffset(Theme.Sizes.SidebarWidth, 0)
	)
	for _, name in { "Settings", "Options", "Popover", "Modal", "Toast" } do
		local layer = frame(name .. "Layer", self.Root, UDim2.fromScale(1, 1))
		layer.ZIndex = Theme.Layers[name]
		layer.Visible = false
		self[name .. "Layer"] = layer
	end
	self.MobileLauncher = create("TextButton", {
		Name = "MobileLauncher",
		Parent = self.Root,
		Size = UDim2.fromOffset(Theme.Sizes.LauncherSize, Theme.Sizes.LauncherSize),
		Position = UDim2.new(1, -20 - Theme.Sizes.LauncherSize, 0, 20),
		BackgroundColor3 = "HeaderAction",
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Text = "Lunar",
		Font = Enum.Font.GothamMedium,
		TextSize = 8 * Theme.Sizes.FontScale,
		TextColor3 = "Text",
		AutoButtonColor = false,
		ZIndex = 60,
		Visible = false,
	})
	corner(self.MobileLauncher, 7)
	stroke(self.MobileLauncher, "HeaderActionBorder")
	self.Gui.Parent = guiParent
	self:_Connect(self.Gui.Destroying, function()
		self:Destroy()
	end)
	self:_Connect(UserInputService:GetPropertyChangedSignal("MouseEnabled"), function()
		self:_UpdateMouse()
	end)
	self:_Connect(self.Gui:GetPropertyChangedSignal("Enabled"), function()
		self:_UpdateMouse()
	end)
	self:_BindFeedbackInput()
	self:_BindInteractions()
	self:_BindCameraDrag()
	self:_InitAdvancedLayers()
	self:_InitOverlays()
	self:_InitOverview(config.gameName)
	self:SetAnonymous(config.anonymous == true)
	self:_Connect(self.Root:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:_ApplyLayout()
	end)
	self:_ApplyLayout()
	self:SetVisible(not self.TouchEnabled, self.TouchEnabled)
	self:_InitConfiguration(config.configuration)
	return self
end
function Library:CreateSidebar(config: { parent: Instance? }): any
	assert(type(config) == "table", "CreateSidebar expects a configuration table")
	local parent = config.parent
	assert(not self._destroyed, "Window destroyed")
	if self.Navigation then
		return {
			BrandHeader = self.BrandHeader,
			Navigation = self.Navigation,
			Account = self.Account,
		}
	end
	local target = parent or self.Sidebar
	assert(target == self.Sidebar, "CreateSidebar expects window.Sidebar")
	self.BrandHeader = frame("BrandHeader", target, UDim2.new(1, 0, 0, Theme.Sizes.HeaderHeight))
	self.BrandLogo = create("ImageLabel", {
		Name = "LunarMark",
		Parent = self.BrandHeader,
		Size = UDim2.fromOffset(48, 48),
		Position = UDim2.new(0, 14, 0.5, -24),
		BackgroundTransparency = 1,
		Image = LunarLogo,
		ScaleType = Enum.ScaleType.Fit,
	})
	self.BrandTitle =
		label(self.BrandHeader, "Title", self.Title, 14, "Text", UDim2.new(1, -80, 0, 30), UDim2.fromOffset(68, 10))
	self.BrandTitle.Font = Enum.Font.GothamMedium
	self.BrandSubtitle = label(
		self.BrandHeader,
		"Subtitle",
		self.Subtitle,
		9,
		"TextMuted",
		UDim2.new(1, -80, 0, 20),
		UDim2.fromOffset(68, 42)
	)
	local navPanel = frame("NavigationPanel", target, UDim2.new(1, -24, 0, 0))
	self.NavigationPanel = navPanel
	paint(navPanel, "BackgroundColor3", "Group")
	self:_TintSurface(navPanel, "Navigation")
	corner(navPanel, Theme.Radius.Group)
	stroke(navPanel, "GroupBorder")
	self.Navigation = create("ScrollingFrame", {
		Name = "Navigation",
		Parent = navPanel,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = "Border",
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ClipsDescendants = true,
	})
	self.NavigationPadding = create("UIPadding", {
		Parent = self.Navigation,
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		PaddingTop = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	})
	list(self.Navigation, 4)
	self.Account = frame("Account", target, UDim2.new(1, 0, 0, 76), UDim2.fromScale(0, 1))
	self.Account.AnchorPoint = Vector2.new(0, 1)
	local accountCard = frame("AccountCard", self.Account, UDim2.new(1, -20, 1, -12), UDim2.fromOffset(10, 6))
	paint(accountCard, "BackgroundColor3", "Group")
	accountCard.BackgroundTransparency = 0
	corner(accountCard, Theme.Radius.Group)
	stroke(accountCard, "GroupBorder")
	local line = frame("Divider", self.Account, UDim2.new(1, 0, 0, 1))
	paint(line, "BackgroundColor3", "Border")
	line.BackgroundTransparency = 0
	self.Avatar = create("ImageLabel", {
		Name = "Avatar",
		Parent = self.Account,
		Size = UDim2.fromOffset(35, 35),
		Position = UDim2.fromOffset(20, 20),
		BackgroundColor3 = "Control",
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ScaleType = Enum.ScaleType.Crop,
	})
	create("UICorner", { Parent = self.Avatar, CornerRadius = UDim.new(0.5, 0) })
	self.AccountName =
		label(self.Account, "Username", "", 12, "Text", UDim2.new(1, -80, 0, 24), UDim2.fromOffset(66, 15))
	self.AccountExpiry =
		label(self.Account, "Expiry", "", 10, "TextMuted", UDim2.new(1, -80, 0, 20), UDim2.fromOffset(66, 40))
	self.AccountButton = create("TextButton", {
		Name = "AccountButton",
		Parent = self.Account,
		Size = UDim2.new(1, -20, 1, -12),
		Position = UDim2.fromOffset(10, 6),
		BackgroundTransparency = 1,
		Text = "",
		BorderSizePixel = 0,
		AutoButtonColor = false,
		ZIndex = 3,
	})
	self:_Connect(self.AccountButton.MouseEnter, function()
		self:_Animate(accountCard, Theme.Motion.Fast, {
			BackgroundColor3 = "Hover",
		})
	end)
	self:_Connect(self.AccountButton.MouseLeave, function()
		self:_Animate(accountCard, Theme.Motion.Fast, { BackgroundColor3 = "Group" })
	end)
	self:_Connect(self.AccountButton.Activated, function()
		if self._settingsOpen then
			self:_CloseAccountSettings()
		else
			self:OpenAccountSettings()
		end
	end)
	self:_BindDrag(self.BrandHeader, true)
	self:_ApplyLayout()
	return { BrandHeader = self.BrandHeader, Navigation = self.Navigation, Account = self.Account }
end
function Library:CreateContentArea(config: { parent: Instance? }): any
	assert(type(config) == "table", "CreateContentArea expects a configuration table")
	local parent = config.parent
	assert(not self._destroyed, "Window destroyed")
	if self.ContentScroll then
		return {
			Header = self.Header,
			ContentScroll = self.ContentScroll,
		}
	end
	local target = parent or self.Content
	assert(target == self.Content, "CreateContentArea expects window.Content")
	self.Header = frame("Header", target, UDim2.new(1, 0, 0, Theme.Sizes.HeaderHeight))
	self.Header.Active = true
	self.HeaderTitle =
		label(self.Header, "Title", "Overview", 14, "Text", UDim2.new(1, -220, 1, 0), UDim2.fromOffset(26, 0))
	self.HeaderTitle.Font = Enum.Font.GothamBold
	self.HeaderSubtitle = label(
		self.Header,
		"Subtitle",
		self.Title .. " / Overview",
		9,
		"TextMuted",
		UDim2.new(1, -150, 0, 18),
		UDim2.fromOffset(18, 39)
	)

	local website =
		label(self.Header, "Website", "Lunar", 10, "TextSecondary", UDim2.new(0, 0, 1, 0), UDim2.fromScale(0.5, 0))
	website.AnchorPoint = Vector2.new(0.5, 0)
	website.TextXAlignment = Enum.TextXAlignment.Center
	self.HeaderWebsite = website

	local function headerButton(name: string, text: string, hover: string, hoverText: string): TextButton
		local button = create("TextButton", {
			Name = name,
			Parent = self.Header,
			Size = UDim2.fromOffset(Theme.Sizes.HeaderActionSize, Theme.Sizes.HeaderActionSize),
			AnchorPoint = Vector2.new(1, 0.5),
			BackgroundColor3 = "HeaderAction",
			BackgroundTransparency = 0,
			Text = text,
			TextColor3 = "TextSecondary",
			TextSize = 15 * Theme.Sizes.FontScale,
			Font = Enum.Font.GothamBold,
			BorderSizePixel = 0,
			AutoButtonColor = false,
		})
		corner(button, Theme.Radius.Control)
		stroke(button, "HeaderActionBorder").Transparency = 0.8
		self:_Connect(button.MouseEnter, function()
			self:_Animate(button, Theme.Motion.Fast, { BackgroundColor3 = hover, TextColor3 = hoverText })
		end)
		self:_Connect(button.MouseLeave, function()
			self:_Animate(
				button,
				Theme.Motion.Fast,
				{ BackgroundColor3 = "HeaderAction", TextColor3 = "TextSecondary" }
			)
		end)
		return button
	end
	self.CloseButton = headerButton("CloseButton", "\u{2212}", "HeaderActionHover", "Text")
	self.DestroyButton = headerButton("DestroyButton", "\u{d7}", "DestroyActionHover", "Danger")
	local padding = (self.Compact and Theme.Mobile or Theme.Sizes).ContentPaddingX
	self.CloseButton.Position =
		UDim2.new(1, -padding - Theme.Sizes.HeaderActionSize - Theme.Sizes.HeaderActionGap, 0.5, 0)
	self.DestroyButton.Position = UDim2.new(1, -padding, 0.5, 0)
	self:_Connect(self.CloseButton.Activated, function()
		if not self._popup then
			self:SetVisible(false, true)
		end
	end)
	self:_Connect(self.DestroyButton.Activated, function()
		if self._popup then
			return
		end
		self:ShowPopup({
			title = "Close Lunar?",
			message = [[This will destroy the interface and release its controls. Run the script again to reopen it.]],
			confirmCallback = function()
				self:Destroy()
			end,
		})
	end)
	self.ContentScroll = create("ScrollingFrame", {
		Name = "ContentScroll",
		Parent = target,
		Size = UDim2.new(1, 0, 1, -76),
		Position = UDim2.fromOffset(0, 76),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = "Border",
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ClipsDescendants = true,
	})
	create("UIPadding", { Parent = self.ContentScroll, PaddingBottom = UDim.new(0, Theme.Sizes.ContentPaddingBottom) })
	self:_Connect(self.ContentScroll:GetPropertyChangedSignal("CanvasPosition"), function()
		self:_CloseDropdown()
	end)
	self:_BindDrag(self.Header, true)
	self:_ApplyLayout()
	return { Header = self.Header, ContentScroll = self.ContentScroll }
end
function Library:CreateColumns(config: { parent: Instance? }): any
	assert(type(config) == "table", "CreateColumns expects a configuration table")
	local parent = config.parent
	assert(not self._destroyed, "Window destroyed")
	local target = parent or self.ContentScroll
	assert(
		target and target:IsA("GuiObject"),
		[[CreateContentArea must be called first, or provide a GuiObject parent]]
	)
	for _, record in self._columns do
		if record.Parent == target then
			return record
		end
	end
	local columns = frame("Columns", target, UDim2.new(1, -52, 0, 0), UDim2.fromOffset(26, 23))
	columns.AutomaticSize = Enum.AutomaticSize.Y
	local layout = list(columns, Theme.Sizes.ColumnGap, Enum.FillDirection.Horizontal)
	local main = frame("MainColumn", columns, UDim2.new(0.5, -9.5, 0, 0))
	main.AutomaticSize = Enum.AutomaticSize.Y
	main.LayoutOrder = 1
	local other = frame("OtherColumn", columns, UDim2.new(0.5, -9.5, 0, 0))
	other.AutomaticSize = Enum.AutomaticSize.Y
	other.LayoutOrder = 2
	local mainLayout = list(main, Theme.Sizes.GroupGap)
	local otherLayout = list(other, Theme.Sizes.GroupGap)
	local record = {
		Parent = target,
		Columns = columns,
		MainColumn = main,
		OtherColumn = other,
		Layout = layout,
		MainLayout = mainLayout,
		OtherLayout = otherLayout,
	}
	table.insert(self._columns, record)
	self:_ApplyLayout()
	return record
end
function Library:_ApplyLayout()
	if self._destroyed then
		return
	end
	local viewport = self.Root.AbsoluteSize
	if viewport.X <= 0 or viewport.Y <= 0 then
		return
	end
	if self._settingsOpen then
		self:_CloseAccountSettings(true)
	end
	self:_CloseToggleOptions(true)
	self._launcherDrag = nil
	local launcherPosition = self.MobileLauncher.Position
	local launcher = self:_ClampLauncher(
		Vector2.new(
			launcherPosition.X.Scale * viewport.X + launcherPosition.X.Offset,
			launcherPosition.Y.Scale * viewport.Y + launcherPosition.Y.Offset
		)
	)
	self.MobileLauncher.Position = UDim2.fromOffset(launcher.X, launcher.Y)
	self._drag = nil
	self:_CloseDropdown()
	self:_CancelSlider()
	self.Compact = viewport.X <= Theme.Mobile.Breakpoint
	local dimensions = self.Compact and Theme.Mobile or Theme.Sizes
	local scale = Theme.Sizes.UIScale
	local width = math.min(Theme.Sizes.BaseWidth, (viewport.X - 36) / scale)
	local height = math.min(Theme.Sizes.BaseHeight, (viewport.Y - 40) / scale)
	if self.Compact then
		width = (viewport.X - 24) / scale
		height = math.min(
			Theme.Mobile.MaxLogicalHeight,
			(viewport.Y - (viewport.Y < 420 and 24 or Theme.Mobile.WindowReservedHeight)) / scale
		)
	end
	self.WindowHost.Size = UDim2.fromOffset(math.max(1, width), math.max(1, height))
	self.Sidebar.Size = UDim2.new(0, dimensions.SidebarWidth, 1, 0)
	self.Content.Size = UDim2.new(1, -dimensions.SidebarWidth, 1, 0)
	self.Content.Position = UDim2.fromOffset(dimensions.SidebarWidth, 0)
	if self.BrandHeader then
		self.BrandHeader.Size = UDim2.new(1, 0, 0, dimensions.HeaderHeight)
		self.BrandLogo.Size = if self.Compact then UDim2.fromOffset(34, 34) else UDim2.fromOffset(48, 48)
		self.BrandLogo.Position = if self.Compact then UDim2.new(0, 8, 0.5, -17) else UDim2.new(0, 14, 0.5, -24)
		self.BrandTitle.Position = UDim2.fromOffset(self.Compact and 46 or 68, self.Compact and 15 or 10)
		self.BrandTitle.Size = UDim2.new(1, self.Compact and -54 or -80, 0, 30)
		self.BrandTitle.TextSize = (self.Compact and 11 or 14) * Theme.Sizes.FontScale
		self.BrandTitle.TextXAlignment = Enum.TextXAlignment.Left
		self.BrandSubtitle.Position = UDim2.fromOffset(68, 42)
		self.BrandSubtitle.Size = UDim2.new(1, -80, 0, 20)
		self.BrandSubtitle.Visible = not self.Compact
		local navInset = if self.Compact then 8 else 12
		local navHeight = 16 + (#self._tabs + 1) * dimensions.TabHeight + #self._tabs * 4
		self.NavigationPanel.Position = UDim2.fromOffset(navInset, dimensions.HeaderHeight + 6)
		self.NavigationPanel.Size =
			UDim2.new(1, -2 * navInset, 0, math.max(0, math.min(navHeight, height - dimensions.HeaderHeight - 88)))
		self.Avatar.Position = if self.Compact then UDim2.new(0.5, -17.5, 0, 20) else UDim2.fromOffset(20, 20)
		self.AccountName.Visible = not self.Compact
		self.AccountExpiry.Visible = not self.Compact
	end
	if self.Header then
		self.Header.Size = UDim2.new(1, 0, 0, dimensions.HeaderHeight)
		local headerWidth = math.max(0, width - dimensions.SidebarWidth)
		local gap = 8
		local actionInset = dimensions.ContentPaddingX + 2 * Theme.Sizes.HeaderActionSize + Theme.Sizes.HeaderActionGap
		local websiteWidth = math.clamp(headerWidth - 2 * (actionInset + gap), 0, 112)
		local titleInset = math.min(headerWidth, (headerWidth + websiteWidth) / 2 + dimensions.ContentPaddingX + gap)

		self.HeaderWebsite.Size = UDim2.new(0, websiteWidth, 1, 0)
		self.HeaderTitle.Position = UDim2.fromOffset(dimensions.ContentPaddingX, self.Compact and 0 or 8)
		self.HeaderTitle.Size = UDim2.new(1, -titleInset, self.Compact and 1 or 0, self.Compact and 0 or 30)
		self.HeaderSubtitle.Visible = not self.Compact
		self.HeaderSubtitle.Position = UDim2.fromOffset(dimensions.ContentPaddingX, 42)
		self.HeaderSubtitle.Size = UDim2.new(1, -titleInset, 0, 20)

		self.CloseButton.Position = UDim2.new(
			1,
			-dimensions.ContentPaddingX - Theme.Sizes.HeaderActionSize - Theme.Sizes.HeaderActionGap,
			0.5,
			0
		)
		self.DestroyButton.Position = UDim2.new(1, -dimensions.ContentPaddingX, 0.5, 0)
		self.ContentScroll.Position = UDim2.fromOffset(0, dimensions.HeaderHeight)
		self.ContentScroll.Size = UDim2.new(1, 0, 1, -dimensions.HeaderHeight)
		self:_LayoutOverview(dimensions)
		for _, tab in self._tabs do
			tab.Fade.Position = UDim2.fromOffset(0, dimensions.HeaderHeight)
			tab.Fade.Size = UDim2.new(1, 0, 1, -dimensions.HeaderHeight)
			tab.Button.Size = UDim2.new(1, 0, 0, dimensions.TabHeight)
			tab.Label.Visible = true
			self:_BindLocale(tab.Label, "Text", tab.Name)
			tab.Label.Position = self.Compact and UDim2.fromOffset(6, 0) or UDim2.fromOffset(17, 0)
			tab.Label.Size = UDim2.new(1, self.Compact and -12 or -30, 1, 0)
			tab.Label.TextSize = (self.Compact and 10 or 12) * Theme.Sizes.FontScale
			tab.Label.TextXAlignment = self.Compact and Enum.TextXAlignment.Center or Enum.TextXAlignment.Left
		end
	end
	self:_ResizeAdvancedLayers()
	for _, record in self._columns do
		record.Columns.Position = UDim2.fromOffset(dimensions.ContentPaddingX, dimensions.ContentPaddingTop)
		record.Columns.Size = UDim2.new(1, -2 * dimensions.ContentPaddingX, 0, 0)
		record.Layout.FillDirection = Enum.FillDirection.Horizontal
		record.Layout.Padding = UDim.new(0, dimensions.ColumnGap)
		local columnSize = UDim2.new(0.5, -dimensions.ColumnGap / 2, 0, 0)
		record.MainColumn.Size = if record.Roster then UDim2.new(1, 0, 0, 0) else columnSize
		record.OtherColumn.Size = columnSize
		record.MainLayout.Padding = UDim.new(0, if record.Roster then 8 else dimensions.GroupGap)
		record.OtherLayout.Padding = UDim.new(0, dimensions.GroupGap)
	end
	for _, group in self._groups do
		if group.Frame.Parent then
			group.Header.Size = UDim2.new(1, 0, 0, dimensions.GroupHeaderHeight)
			group.Padding.PaddingLeft = UDim.new(0, dimensions.GroupPaddingX)
			group.Header.Title.Position = UDim2.fromOffset(dimensions.GroupPaddingX, 0)
			group.Header.Title.Size = UDim2.new(1, -2 * dimensions.GroupPaddingX, 1, 0)
			group.Padding.PaddingRight = UDim.new(0, dimensions.GroupPaddingX)
			group.Padding.PaddingTop = UDim.new(0, dimensions.GroupPaddingTop)
			group.Padding.PaddingBottom = UDim.new(0, dimensions.GroupPaddingBottom)
			group.Layout.Padding = UDim.new(0, dimensions.ControlGap)
		end
	end
	for _, component in self._components do
		if not component._dead and component.Resize then
			component.Resize()
		end
	end
	if self._moved then
		local center = self:_ClampCenter(
			self.WindowHost.AbsolutePosition + self.WindowHost.AbsoluteSize / 2 - self.Root.AbsolutePosition
		)
		self.WindowHost.Position = UDim2.fromOffset(center.X, center.Y)
	end
end
