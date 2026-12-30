--!nonstrict
function Library:_SettingsText(instance: any, property: string, english: string, chinese: string)
	local properties = self._localeBindings and self._localeBindings[instance]
	local binding = properties and properties[property]
	if binding then
		if binding.Connection then
			binding.Connection:Disconnect()
		end
		if binding.Destroying then
			binding.Destroying:Disconnect()
		end
		properties[property] = nil
	end
	self._settingsText = self._settingsText or {}
	table.insert(self._settingsText, { Instance = instance, Property = property, English = english, Chinese = chinese })
	instance[property] = self:_Translate(english, chinese)
end
function Library:_CreateLanguageDropdown(parent)
	local dropdown = self:CreateDropdown({
		parent = parent,
		text = "Language",
		options = localeOptions(self),
		default = self.Language,
		persist = false,
		callback = function(locale)
			self:SetLocale(locale)
		end,
	})
	dropdown.StatusText = function(id)
		return self.LocaleNames[id] or self.LocaleNames[baseLocale(id)] or id
	end
	dropdown:Set(self.Language, false)
	return dropdown
end
function Library:SetAnonymous(enabled: boolean)
	assert(not self._destroyed, "Window destroyed")
	assert(type(enabled) == "boolean", "Anonymous mode must be a boolean")
	self.Anonymous = enabled
	local userId = if enabled then 1 else self.Player.UserId
	local displayName = if enabled then "Roblox" else self.Player.DisplayName
	local username = if enabled then "@Roblox" else "@" .. self.Player.Name
	local image = string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", userId)
	self.Avatar.Image = image
	self.AccountName.Text = displayName
	self.AccountExpiry.Text = username
	self._overview.avatar.Image = image
	self._overview.identity.Text = displayName
	self._overview.username.Text = username
	if self.AccountAnonymousToggle and self.AccountAnonymousToggle.Value ~= enabled then
		self.AccountAnonymousToggle:Set(enabled, false)
	end
end

function Library:_CloseAccountSettings(instant: boolean?)
	if not self.SettingsPanel then
		return
	end
	self._settingsOpen = false
	self:_CloseDropdown(true)
	local focused = UserInputService:GetFocusedTextBox()
	if focused and focused:IsDescendantOf(self.SettingsPanel) then
		focused:ReleaseFocus()
	end
	self.AccountButton:SetAttribute("Expanded", false)
	if instant then
		self:_CancelMotionTree(self.SettingsPanel)
		self.SettingsLayer.Visible = false
		self.SettingsPanel.GroupTransparency = 1
	else
		self:_Animate(
			self.SettingsPanel,
			Theme.Motion.Exit,
			{ GroupTransparency = 1, Position = self.SettingsPanel.Position + UDim2.fromOffset(0, 6) },
			function()
				if not self._settingsOpen then
					self.SettingsLayer.Visible = false
				end
			end
		)
	end
end
function Library:_CreateProfileControls(parent: Instance, account: boolean)
	local state = self.Configuration
	local selected = if state then state.Selected else "Default"
	local name = self:CreateInput({
		parent = parent,
		text = "Name",
		placeholder = "Profile name",
		default = selected,
		persist = false,
	})
	local profiles = self:CreateDropdown({
		parent = parent,
		text = "Profile",
		options = if state then state.Profiles else { "Default" },
		default = selected,
		persist = false,
		callback = function(value)
			if not state then
				return
			end
			if state.Timer then
				pcall(task.cancel, state.Timer)
				state.Timer = nil
			end
			state.Selected = value
			name:Set(value, false)
			if state.AutoLoad then
				local ok, issue = self:LoadConfiguration(value)
				if not ok then
					state.Suspended = true
					self:Notify({ message = tostring(issue) })
				end
			else
				local ok, issue = self:_SaveConfigPreferences()
				if not ok then
					self:Notify({ message = tostring(issue) })
				end
			end
			self:_SyncConfigurationUI()
		end,
	})
	local automation = {}
	if state and state.AutoSave then
		table.insert(automation, "Save")
	end
	if state and state.AutoLoad then
		table.insert(automation, "Load")
	end
	local automate = self:CreateDropdown({
		parent = parent,
		text = "Automation",
		options = { "Save", "Load" },
		default = automation,
		multiple = true,
		persist = false,
		callback = function(values)
			local ok, issue = self:SetAutomation(values)
			if not ok then
				self:Notify({ message = tostring(issue) })
			end
		end,
	})
	if account then
		self.AccountConfigName, self.AccountConfigDropdown, self.AccountAutomation = name, profiles, automate
	else
		self.ConfigName, self.ConfigDropdown, self.ConfigAutomation = name, profiles, automate
	end
	self:_SettingsText(name.Row:FindFirstChild("Label"), "Text", "Name", "\u{540d}\u{79f0}")
	self:_SettingsText(name.TextBox, "PlaceholderText", "Profile name", "\u{914d}\u{7f6e}\u{540d}\u{79f0}")
	self:_SettingsText(profiles.Row:FindFirstChild("Label"), "Text", "Profile", "\u{9009}\u{62e9}\u{914d}\u{7f6e}")
	self:_SettingsText(automate.Row:FindFirstChild("Label"), "Text", "Automation", "\u{81ea}\u{52a8}\u{5316}")
	local actions = self:_Row(parent, "ProfileActions", Theme.Sizes.ButtonHeight)
	list(actions, 8, Enum.FillDirection.Horizontal)
	for _, names in
		{
			{ "Save", "\u{4fdd}\u{5b58}" },
			{ "Load", "\u{52a0}\u{8f7d}" },
			{ "Delete", "\u{5220}\u{9664}" },
		}
	do
		local action = self:CreateButton({
			parent = actions,
			text = names[1],
			callback = function()
				self:_ConfigAction(names[1], if names[1] == "Save" then name.Value else profiles.Value)
			end,
		})
		self:_SettingsText(action.Button, "Text", names[1], names[2])
		local resize = action.Resize
		action.Resize = function()
			resize()
			action.Row.Size = UDim2.new(1 / 3, -16 / 3, 0, action.Row.Size.Y.Offset)
			actions.Size = UDim2.new(1, 0, 0, action.Row.Size.Y.Offset)
		end
		action.Resize()
	end
end
function Library:_CreateAccountSettings()
	local dismiss = create("TextButton", {
		Name = "DismissSettings",
		Parent = self.SettingsLayer,
		Size = UDim2.fromScale(1, 1),
		Text = "",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		ZIndex = 1,
	})
	self.SettingsPanel = create("CanvasGroup", {
		Name = "AccountSettings",
		Parent = self.SettingsLayer,
		Size = UDim2.fromOffset(400, 492),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		GroupTransparency = 1,
	})
	self.SettingsPanel:SetAttribute("ConfigExcluded", true)
	self.SettingsPanel:SetAttribute("LocaleExcluded", true)
	self.SettingsScale = create("UIScale", { Parent = self.SettingsPanel, Scale = Theme.Sizes.UIScale })
	local surface = frame("Surface", self.SettingsPanel, UDim2.fromScale(1, 1))
	paint(surface, "BackgroundColor3", "Popover")
	surface.BackgroundTransparency = 0
	corner(surface, Theme.Radius.Group)
	stroke(surface, "DropdownBorder")
	local heading =
		label(surface, "Title", "UI settings", 13, "Text", UDim2.new(1, -32, 0, 28), UDim2.fromOffset(16, 12))
	self:_SettingsText(heading, "Text", "UI settings", "\u{754c}\u{9762}\u{8bbe}\u{7f6e}")
	local body = create("ScrollingFrame", {
		Name = "SettingsContent",
		Parent = surface,
		Size = UDim2.new(1, -32, 1, -56),
		Position = UDim2.fromOffset(16, 48),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = "Border",
		ClipsDescendants = true,
	})
	list(body, 8)
	create("UIPadding", { Parent = body, PaddingBottom = UDim.new(0, 8), PaddingRight = UDim.new(0, 4) })
	local function caption(control: any, english: string, chinese: string)
		self:_SettingsText(control.Row:FindFirstChild("Label"), "Text", english, chinese)
	end
	self.AccountThemeDropdown = self:CreateDropdown({
		parent = body,
		text = "Theme",
		options = self:_ThemeOptions(),
		default = self.ThemeName or DefaultTheme,
		callback = function(name)
			self:SetTheme(name)
		end,
	})
	caption(self.AccountThemeDropdown, "Theme", "\u{4e3b}\u{9898}")
	self.AccountLanguageDropdown = self:_CreateLanguageDropdown(body)
	caption(self.AccountLanguageDropdown, "Language", "\u{8bed}\u{8a00}")
	self.AccountAnonymousToggle = self:CreateToggle({
		parent = body,
		text = "Anonymous mode",
		default = self.Anonymous,
		persist = false,
		callback = function(enabled)
			self:SetAnonymous(enabled)
		end,
	})
	self.AccountAnonymousToggle.OverviewToggle = nil
	caption(self.AccountAnonymousToggle, "Anonymous mode", "\u{533f}\u{540d}\u{6a21}\u{5f0f}")
	self:CreateDivider({
		parent = body,
	})
	Overlays.settings(self, body, caption)
	local configLabel = self:CreateText({ parent = body, text = "Configuration" })
	self:_SettingsText(configLabel, "Text", "Configuration", "\u{914d}\u{7f6e}")
	self:_CreateProfileControls(body, true)
	self:_Connect(dismiss.Activated, function()
		self:_CloseAccountSettings()
	end)
end
function Library:OpenAccountSettings()
	if self._destroyed or not self._visible or self._popup or self.ModalLayer.Visible then
		return
	end
	self:CreateSidebar({})
	if self._settingsOpen then
		return
	end
	self:_CloseToggleOptions(true)
	if not self.SettingsPanel then
		self:_CreateAccountSettings()
	end
	self:_CloseDropdown(true)
	self:_CancelSlider()
	local size = self.Root.AbsoluteSize
	local margin = Theme.Sizes.ViewportMargin
	local scale =
		math.min(self.Scale.Scale, math.max(1, size.X - margin * 2) / 400, math.max(1, size.Y - margin * 2) / 492)
	self.SettingsScale.Scale = scale
	local position = self.AccountButton.AbsolutePosition - self.Root.AbsolutePosition
	local width, height = 400 * scale, 492 * scale
	self.SettingsPanel.Position = UDim2.fromOffset(
		math.clamp(position.X, margin, math.max(margin, size.X - width - margin)),
		math.clamp(position.Y - height, margin, math.max(margin, size.Y - height - margin))
	)
	self._settingsOpen = true
	self.SettingsLayer.Visible = true
	self.AccountButton:SetAttribute("Expanded", true)
	self:_EnterPopover(self.SettingsPanel)
end
function Library:CreateConfigurationPage(config: {}): any
	assert(type(config) == "table", "CreateConfigurationPage expects a configuration table")
	if self.ConfigurationPage then
		return self.ConfigurationPage
	end
	local tab = self:AddTab({
		name = "Configuration",
	})
	tab.Page:SetAttribute("ConfigExcluded", true)
	tab.Page:SetAttribute("LocaleExcluded", true)
	local profile = self:CreateGroup({ parent = tab.MainColumn, title = "PROFILES" })
	self:_CreateProfileControls(profile, false)
	local appearance = self:CreateGroup({ parent = tab.OtherColumn, title = "APPEARANCE" })
	self.ThemeDropdown = self:CreateDropdown({
		parent = appearance,
		text = "Theme",
		options = self:_ThemeOptions(),
		default = self.ThemeName or DefaultTheme,
		callback = function(name)
			self:SetTheme(name)
		end,
	})
	self.LanguageDropdown = self:_CreateLanguageDropdown(appearance)
	self:CreateToggle({ parent = appearance, text = "Interface animations", default = true })
	self:CreateDivider({ parent = appearance })
	self:CreateTag({ parent = appearance, text = "PREVIEW" })
	self:CreateText({
		parent = appearance,
		text = [[Theme changes apply immediately. Language applies to account settings. Animation options remain previews.]],
	})
	self.ConfigurationPage = tab
	return tab
end
