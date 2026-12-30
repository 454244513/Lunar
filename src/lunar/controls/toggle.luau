--!nonstrict
local validateColorpicker
function Library:CreateToggle(config: {
	tag: string?,
	description: string?,
	flag: string?,
	persist: boolean?,
	parent: Instance,
	text: string,
	default: boolean,
	callback: any,
	options: any,
	colorpicker: any?,
}): any
	assert(type(config) == "table", "CreateToggle expects a configuration table")
	if config.colorpicker ~= nil then
		validateColorpicker(config.colorpicker)
	end
	local window = self
	local parent, text, defaultState, callback = config.parent, config.text, config.default, config.callback
	assert(type(defaultState) == "boolean", "Toggle default must be boolean")
	assert(callback == nil or type(callback) == "function", "Callback must be a function")
	assert(
		config.options == nil or config.options == true or type(config.options) == "function",
		"Toggle options must be true or a function"
	)
	local row = self:_Row(parent, "ToggleRow", Theme.Sizes.ToggleRowHeight)
	local caption = label(row, "Label", text, 12, "Text", UDim2.new(1, -55, 1, 0))
	local button = create("TextButton", {
		Name = "ToggleButton",
		Parent = row,
		Size = UDim2.fromOffset(29, 16),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		BackgroundColor3 = "Control",
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
	})
	create("UICorner", { Parent = button, CornerRadius = UDim.new(1, 0) })
	local knob = frame("Knob", button, UDim2.fromOffset(10, 10), UDim2.new(0, 3, 0.5, 0))
	knob.AnchorPoint = Vector2.new(0, 0.5)
	paint(knob, "BackgroundColor3", "ToggleKnobOff")
	knob.BackgroundTransparency = 0
	create("UICorner", { Parent = knob, CornerRadius = UDim.new(1, 0) })
	local component = self:_Component(row)
	component.Button = button
	component.Knob = knob
	component.Value = defaultState
	component.OverviewToggle = text
	local owner = self
	function component:Set(value: boolean, notify: boolean?, instant: boolean?)
		assert(type(value) == "boolean", "Toggle value must be boolean")
		if self._dead then
			return
		end
		local changed = self.Value ~= value
		self.Value = value
		row:SetAttribute("Value", value)
		local dimensions = owner.Compact and Theme.Mobile or Theme.Sizes
		self:Tween(button, 0.15, { BackgroundColor3 = value and "ToggleOn" or "ToggleOff" }, instant)
		self:Tween(knob, 0.15, {
			BackgroundColor3 = value and "ToggleKnobOn" or "ToggleKnobOff",
			Position = value and UDim2.new(1, -dimensions.ToggleKnobSize - 4, 0.5, 0) or UDim2.new(0, 4, 0.5, 0),
		}, instant)
		if changed and notify then
			window:_ControlChanged(component)
			invoke(callback, value)
		end
	end
	component.Resize = function()
		local dimensions = self.Compact and Theme.Mobile or Theme.Sizes
		row.Size = UDim2.new(1, 0, 0, dimensions.ToggleRowHeight)
		button.Size = UDim2.fromOffset(dimensions.ToggleWidth, dimensions.ToggleHeight)
		knob.Size = UDim2.fromOffset(dimensions.ToggleKnobSize, dimensions.ToggleKnobSize)
		caption.Size = UDim2.new(
			1,
			-dimensions.ToggleWidth
				- (component.OptionsButton and 46 or 13)
				- (component.Colorpicker and not component.Colorpicker._dead and 37 or 0)
				- (component.Tag and component.Tag.Size.X.Offset + 8 or 0),
			1,
			0
		)
		if component.OptionsButton then
			component.OptionsButton.Position = UDim2.new(
				1,
				-dimensions.ToggleWidth - 8 - (component.Colorpicker and not component.Colorpicker._dead and 37 or 0),
				0.5,
				0
			)
		end
		component:Set(component.Value, false, true)
	end
	component:Connect(button.Activated, function()
		if window._hud and window._hud.menu and window._hud.menu.control == component then
			return
		end
		component:Set(not component.Value, true)
	end)
	component.Resize()
	self:_RegisterConfig(component, config, "toggle")
	if config.options then
		self:_CreateControlOptions(component, config, config.options)
		component.Resize()
	end
	if config.colorpicker then
		local pickerConfig = table.clone(config.colorpicker)
		pickerConfig.parent = row
		pickerConfig.text = text .. "/Color"
		if config.persist == false then
			pickerConfig.persist = false
		end
		local ok, picker = pcall(function()
			return self:CreateColorpicker(pickerConfig)
		end)
		if not ok then
			component:Destroy()
			error(picker, 0)
		end
		component.Colorpicker = picker
		picker.Row:FindFirstChild("Label").Visible = false
		picker.Row.AnchorPoint = Vector2.new(1, 0.5)
		picker.Resize = function()
			local dimensions = self.Compact and Theme.Mobile or Theme.Sizes
			picker.Row.Size = UDim2.fromOffset(29, 22)
			picker.Row.Position = UDim2.new(1, -dimensions.ToggleWidth - 8, 0.5, 0)
		end
		picker.Resize()
		component.Resize()
	end
	self:_AttachTag(component, config)
	self:_Describe(component, config)
	return component
end
function Library:_CloseToggleOptions(instant: boolean?)
	local component = self._toggleOptions or (instant and self._closingToggleOptions)
	if not component then
		return
	end
	self._toggleOptions = nil
	self._closingToggleOptions = component
	self:_CloseDropdown(true)
	self:_CancelSlider()
	local panel = component.OptionsPanel
	local focused = UserInputService:GetFocusedTextBox()
	if focused and focused:IsDescendantOf(panel) then
		focused:ReleaseFocus()
	end
	component.OptionsButton:SetAttribute("Expanded", false)
	local function finish()
		if self._closingToggleOptions == component then
			self._closingToggleOptions = nil
		end
		panel.Visible = false
		if not self._toggleOptions then
			self.OptionsLayer.Visible = false
		end
	end
	if instant then
		self:_CancelMotionTree(panel)
		panel.GroupTransparency = 1
		finish()
	else
		self:_Animate(
			panel,
			Theme.Motion.Exit,
			{ GroupTransparency = 1, Position = panel.Position + UDim2.fromOffset(0, 6) },
			finish
		)
	end
end
function Library:_PositionToggleOptions(component: any)
	local size, margin = self.Root.AbsoluteSize, Theme.Sizes.ViewportMargin
	local height = component.OptionsHeight or Theme.Sizes.ToggleOptionsHeight
	local scale =
		math.min(self.Scale.Scale, math.max(1, size.X - margin * 2) / 320, math.max(1, size.Y - margin * 2) / height)
	component.OptionsScale.Scale = scale
	component.OptionsPanel.Size = UDim2.fromOffset(320, height)
	local position = component.OptionsButton.AbsolutePosition - self.Root.AbsolutePosition
	local width = 320 * scale
	height *= scale
	local y = position.Y + component.OptionsButton.AbsoluteSize.Y + 6
	if y + height > size.Y - margin then
		y = position.Y - height - 6
	end
	component.OptionsPanel.Position = UDim2.fromOffset(
		math.clamp(
			position.X + component.OptionsButton.AbsoluteSize.X - width,
			margin,
			math.max(margin, size.X - width - margin)
		),
		math.clamp(y, margin, math.max(margin, size.Y - height - margin))
	)
end
function Library:_OpenToggleOptions(component: any)
	if component._dead or self._destroyed or not self._visible or self._popup or self.ModalLayer.Visible then
		return
	end
	if self._toggleOptions == component then
		self:_CloseToggleOptions()
		return
	end
	self:_CloseToggleOptions(true)
	if not (self.SettingsPanel and component.Row:IsDescendantOf(self.SettingsPanel)) then
		self:_CloseAccountSettings(true)
	end
	self:_CloseDropdown(true)
	self:_CancelSlider()
	self:_PositionToggleOptions(component)
	self._toggleOptions = component
	self.OptionsLayer.Visible = true
	component.OptionsPanel.Visible = true
	component.OptionsButton:SetAttribute("Expanded", true)
	self:_EnterPopover(component.OptionsPanel)
end
function Library:_CreateControlOptions(component: any, config: any, builder: any)
	if not self.OptionsDismiss then
		self.OptionsDismiss = create("TextButton", {
			Name = "DismissOptions",
			Parent = self.OptionsLayer,
			Size = UDim2.fromScale(1, 1),
			Text = "",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
			ZIndex = 1,
		})
		self:_Connect(self.OptionsDismiss.Activated, function()
			self:_CloseToggleOptions()
		end)
	end
	local button = create("TextButton", {
		Name = "OptionsButton",
		Parent = component.Row,
		Size = UDim2.fromOffset(26, 26),
		AnchorPoint = Vector2.new(1, 0.5),
		BackgroundColor3 = "Control",
		BackgroundTransparency = 0.55,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
	})
	corner(button, Theme.Radius.Control)
	local dots = {}
	for index = 1, 3 do
		local dot = frame("Dot", button, UDim2.fromOffset(3, 3), UDim2.new(0.5, (index - 2) * 6, 0.5, 0))
		dot.AnchorPoint = Vector2.new(0, 0)
		paint(dot, "BackgroundColor3", "TextSecondary")
		dot.BackgroundTransparency = 0
		create("UICorner", { Parent = dot, CornerRadius = UDim.new(1, 0) })
		dots[index] = dot
	end
	local function layoutDots()
		if component._dead then
			return
		end
		local size, position = button.AbsoluteSize, button.AbsolutePosition
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local scale = math.min(size.X, size.Y) / 26
		local diameter = math.max(1, math.round(3 * scale))
		local step = math.max(diameter + 1, math.round(6 * scale))
		local centerX = math.round(position.X + (size.X - diameter) / 2)
		local top = math.round(position.Y + (size.Y - diameter) / 2)
		for index, dot in ipairs(dots) do
			dot.Size = UDim2.fromScale(diameter / size.X, diameter / size.Y)
			dot.Position =
				UDim2.fromScale((centerX + (index - 2) * step - position.X) / size.X, (top - position.Y) / size.Y)
		end
	end
	component:Connect(button:GetPropertyChangedSignal("AbsolutePosition"), layoutDots)
	component:Connect(button:GetPropertyChangedSignal("AbsoluteSize"), layoutDots)
	layoutDots()
	component.OptionsButton = button
	self:_BindClickFeedback(component, button)
	component:Connect(button.MouseEnter, function()
		component:Tween(button, 0.12, { BackgroundTransparency = 0.1 })
	end)
	component:Connect(button.MouseLeave, function()
		component:Tween(button, 0.16, { BackgroundTransparency = 0.55 })
	end)
	component:Connect(button.Activated, function()
		self:_OpenToggleOptions(component)
	end)
	local panel = create("CanvasGroup", {
		Name = "ToggleOptions",
		Parent = self.OptionsLayer,
		Size = UDim2.fromOffset(320, Theme.Sizes.ToggleOptionsHeight),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
		GroupTransparency = 1,
		Visible = false,
	})
	component.OptionsPanel = panel
	component.OptionsScale = create("UIScale", {
		Parent = panel,
		Scale = self.Scale.Scale,
	})
	panel:SetAttribute("ConfigScope", (component.ConfigKey or config.text) .. "/Options")
	if config.persist == false or (self.Configuration and not component.ConfigKey) then
		panel:SetAttribute("ConfigExcluded", true)
	end
	local surface = frame("Surface", panel, UDim2.fromScale(1, 1))
	paint(surface, "BackgroundColor3", "Popover")
	surface.BackgroundTransparency = 0
	corner(surface, Theme.Radius.Group)
	stroke(surface, "DropdownBorder")
	label(surface, "Title", config.text, 13, "Text", UDim2.new(1, -32, 0, 28), UDim2.fromOffset(16, 12))
	local body = create("ScrollingFrame", {
		Name = "OptionsContent",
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
	if component.Trigger then
		component.OptionsBody = body
	else
		component.Options = body
	end
	list(body, 8)
	create("UIPadding", { Parent = body, PaddingBottom = UDim.new(0, 8), PaddingRight = UDim.new(0, 4) })
	if type(builder) == "function" then
		local ok, issue = pcall(builder, body)
		if not ok then
			component:Destroy()
			error(issue, 0)
		end
	end
end
