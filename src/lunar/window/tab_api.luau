--!nonstrict
function Library:AddTab(config: { name: string, icon: (number | string)? }): any
	assert(type(config) == "table", "AddTab expects a configuration table")
	local tabName = config.name
	local icon = resolveIcon(config.icon)
	assert(type(tabName) == "string" and #tabName > 0 and #tabName <= 60, "Tab name must be 1 to 60 bytes")
	for _, tab in self._tabs do
		assert(tab.Name ~= tabName, "Duplicate tab: " .. tabName)
	end
	self:CreateSidebar({})
	self:CreateContentArea({})
	local button = create("TextButton", {
		Name = tabName .. "Tab",
		Parent = self.Navigation,
		Size = UDim2.new(1, 0, 0, 43),
		Text = "",
		BackgroundColor3 = "TabHover",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		LayoutOrder = #self._tabs + 1,
	})
	corner(button, 8)
	local marker = frame("Selection", button, UDim2.fromOffset(3, 20), UDim2.new(0, 4, 0.5, -10))
	marker.BackgroundTransparency = 0
	paint(marker, "BackgroundColor3", "Accent")
	corner(marker, 3)
	marker.Visible = false
	local textLabel =
		label(button, "Label", tabName, 12, "TextSecondary", UDim2.new(1, -30, 1, 0), UDim2.fromOffset(17, 0))
	addIcon(textLabel, icon, "TextSecondary")
	local fade = create("CanvasGroup", {
		Name = "PageTransition",
		Parent = self.Content,
		Size = self.ContentScroll.Size,
		Position = self.ContentScroll.Position,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutomaticSize = Enum.AutomaticSize.None,
		Visible = false,
	})
	local page = create("ScrollingFrame", {
		Name = tabName,
		Parent = fade,
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.new(),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = "Border",
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ClipsDescendants = true,
		Visible = false,
	})
	page:SetAttribute("ConfigScope", tabName)
	create("UIPadding", { Parent = page, PaddingBottom = UDim.new(0, Theme.Sizes.ContentPaddingBottom) })
	self:_Connect(page:GetPropertyChangedSignal("CanvasPosition"), function()
		self:_CloseDropdown()
	end)
	local body = create("Frame", {
		Name = "PageContent",
		Parent = page,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	create("UIPadding", { Name = "StrokeClearance", Parent = body, PaddingBottom = UDim.new(0, 4) })
	local columns = self:CreateColumns({ parent = body })
	local tab = {
		Name = tabName,
		Button = button,
		Label = textLabel,
		Page = page,
		Fade = fade,
		MainColumn = columns.MainColumn,
		OtherColumn = columns.OtherColumn,
		Columns = columns.Columns,
		Marker = marker,
	}
	local owner = self
	function tab:PlayerList(options)
		return owner:_CreateRoster(self, columns, options or {})
	end
	table.insert(self._tabs, tab)
	self:_Connect(button.Activated, function()
		if not self._popup then
			self:SelectTab(tabName)
		end
	end)
	self:_Connect(button.MouseEnter, function()
		if self.ActiveTab ~= tab then
			self:_Animate(button, Theme.Motion.Fast, { BackgroundColor3 = "TabHover", BackgroundTransparency = 0 })
		end
	end)
	self:_Connect(button.MouseLeave, function()
		local active = self.ActiveTab == tab
		self:_Animate(button, Theme.Motion.Fast, {
			BackgroundColor3 = active and "TabSelected" or "TabHover",
			BackgroundTransparency = active and 0 or 1,
		})
	end)
	self:_ApplyLayout()
	self:_OverviewTitle()
	return tab
end
function Library:CreateTab(config: { name: string, icon: (number | string)? }): any
	return self:AddTab(config)
end
function Library:SetLocale(locale: string)
	local language = self:_ResolveLocale(locale)
	assert(language, "Unsupported locale: " .. tostring(locale))
	if self._destroyed then
		return
	end
	local changed = self.Language ~= language
	self.Language = language
	self:_CloseBindings()
	self:_RefreshLocale()
	self:_OverviewTitle()
	Overlays.refresh(self)
	self.Gui:SetAttribute("LunarLanguage", language)
	for _, binding in self._settingsText or {} do
		binding.Instance[binding.Property] = self:_Translate(binding.English, binding.Chinese)
	end
	for _, dropdown in pairs({ self.LanguageDropdown, self.AccountLanguageDropdown }) do
		if dropdown.Value ~= language then
			dropdown:Set(language, false)
		end
	end
	if changed then
		self:_ConfigurationChanged()
	end
end
function Library:SetLanguage(language: string)
	self:SetLocale(language)
end
