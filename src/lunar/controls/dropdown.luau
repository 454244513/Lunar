--!nonstrict
function Library:_CloseDropdown(instant: boolean?)
	local popover = self._openDropdown
	self._openDropdown = nil
	if popover then
		for _, connection in popover.Connections do
			connection:Disconnect()
		end
		if popover.Cleanup then
			popover.Cleanup()
		end
		popover.Owner.Trigger:SetAttribute("Expanded", false)
		if popover.Owner.Chevron and not popover.Owner._dead then
			self:_Animate(popover.Owner.Chevron, if instant then 0 else Theme.Motion.Release, { Rotation = 0 })
		end
		popover.Layer = self.PopoverLayer
		self:_RetireView(popover, instant)
	end
	if instant then
		self:_FinishClosingViews(self.PopoverLayer)
	end
	if self.PopoverLayer and not popover and not next(self._closingViews or {}) then
		self.PopoverLayer.Visible = false
	end
end
local dropdownMetrics = game:GetService("TextService")
local function fitDropdownText(target: any, inset: number, connect: any)
	local normal = target.TextSize
	target.TextScaled = false
	target.TextWrapped = false
	target.TextTruncate = Enum.TextTruncate.None
	local function resize()
		if not dropdownMetrics or target.AbsoluteSize.X <= 0 then
			return
		end
		-- Measure in logical pixels; the label already reserves the arrow gutter.
		local scale = guiScale(target)
		local width = math.floor((target.AbsoluteSize.X - 2) / scale) - inset
		local text = target.Text
		local function fits(size: number): boolean
			return dropdownMetrics:GetTextSize(text, size, target.Font, Vector2.new(1000000, 1000000)).X <= width
		end
		if text == "" or fits(math.ceil(normal)) then
			target.TextSize = normal
			return
		end
		local low, high = 1, math.ceil(normal) - 1
		while low < high do
			local mid = math.ceil((low + high) / 2)
			if fits(mid) then
				low = mid
			else
				high = mid - 1
			end
		end
		target.TextSize = low
	end
	connect(target:GetPropertyChangedSignal("AbsoluteSize"), resize)
	connect(target:GetPropertyChangedSignal("Text"), resize)
	resize()
end
function Library:_OpenDropdown(component: any)
	if self._popup or (self.ModalLayer and self.ModalLayer.Visible) then
		return
	end
	if self._openDropdown and self._openDropdown.Owner == component then
		self:_CloseDropdown()
		return
	end
	self:_CloseDropdown(true)
	if component._dead or not self._visible then
		return
	end
	local trigger = component.Trigger
	local rootPosition = self.Root.AbsolutePosition
	local rootSize = self.Root.AbsoluteSize
	local bounds = trigger.AbsolutePosition - rootPosition
	local scale = self.Scale.Scale
	local width = trigger.AbsoluteSize.X
	local available = math.max(1, rootSize.Y - 2 * Theme.Sizes.ViewportMargin)
	local optionHeight = self.Compact and Theme.Mobile.DropdownHeight or Theme.Sizes.DropdownHeight
	local optionCount = #component.Options
	local visibleOptions = math.min(optionCount, Theme.Sizes.DropdownVisibleOptions)
	local canvasHeight = optionCount * optionHeight + math.max(0, optionCount - 1) * 2 + 8
	local logicalHeight =
		math.min(visibleOptions * optionHeight + math.max(0, visibleOptions - 1) * 2 + 8, available / scale)
	local scrollable = canvasHeight > logicalHeight + 0.5
	local dismiss = create("TextButton", {
		Name = "DismissArea",
		Parent = self.PopoverLayer,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 1,
	})
	local host = create("CanvasGroup", {
		Name = "PopoverHost",
		Parent = self.PopoverLayer,
		Size = UDim2.fromOffset(width / scale, logicalHeight),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	host.ZIndex = 2
	create("UIScale", { Parent = host, Scale = scale })
	local height = logicalHeight * scale
	local y = bounds.Y + trigger.AbsoluteSize.Y + Theme.Sizes.PopoverGap
	if y + height > rootSize.Y - Theme.Sizes.ViewportMargin then
		y = bounds.Y - height - Theme.Sizes.PopoverGap
	end
	local margin = Theme.Sizes.ViewportMargin
	host.Position = UDim2.fromOffset(
		math.clamp(bounds.X, margin, math.max(margin, rootSize.X - width - margin)),
		math.clamp(y, margin, math.max(margin, rootSize.Y - height - margin))
	)
	local menu = create("ScrollingFrame", {
		Name = "DropdownList",
		Parent = host,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = "Dropdown",
		BackgroundTransparency = Theme.Transparency.Dropdown,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, canvasHeight),
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		ScrollingEnabled = scrollable,
		ScrollBarThickness = if scrollable then Theme.Sizes.DropdownScrollBar else 0,
		ScrollBarImageColor3 = "TextSecondary",
		ScrollBarImageTransparency = 0.2,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ClipsDescendants = true,
	})
	corner(menu, Theme.Radius.Dropdown)
	stroke(menu, "DropdownBorder")
	create("UIPadding", {
		Parent = menu,
		PaddingLeft = UDim.new(0, 4),
		PaddingRight = UDim.new(0, if scrollable then 8 else 4),
		PaddingTop = UDim.new(0, 4),
		PaddingBottom = UDim.new(0, 4),
	})
	list(menu, 2)
	local connections = {}
	local function connect(signal: any, fn: any)
		table.insert(connections, signal:Connect(fn))
	end
	self._openDropdown = { Owner = component, Host = host, Dismiss = dismiss, Connections = connections }
	self.PopoverLayer.Visible = true
	local buttons = {}
	trigger:SetAttribute("Expanded", true)
	if component.Chevron then
		self:_Animate(component.Chevron, Theme.Motion.Hover, { Rotation = 180 })
	end
	for index, option in component.Options do
		local selected = if component.Multiple
			then table.find(component.Value, option) ~= nil
			else component.Value == option
		local button = create("TextButton", {
			Name = "Option" .. index,
			Parent = menu,
			Size = UDim2.new(1, 0, 0, optionHeight),
			LayoutOrder = index,
			Text = option,
			Font = Enum.Font.GothamMedium,
			TextSize = 11 * Theme.Sizes.FontScale,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = component.OptionColors[option] or (selected and "Accent" or "DropdownText"),
			BackgroundColor3 = "Accent",
			BackgroundTransparency = selected and 0.88 or 1,
			BorderSizePixel = 0,
			AutoButtonColor = false,
		})
		corner(button, Theme.Radius.Option)
		buttons[index] = button
		create("UIPadding", { Parent = button, PaddingLeft = UDim.new(0, 11), PaddingRight = UDim.new(0, 11) })
		if component.StatusText then
			self:_BindLocale(button, "Text", function()
				return component.StatusText(option)
			end)
		end
		fitDropdownText(button, 22, connect)
		connect(button.Activated, function()
			if component.Multiple then
				local values = table.clone(component.Value)
				local found = table.find(values, option)
				if found then
					table.remove(values, found)
				else
					table.insert(values, option)
				end
				component:Set(values, true)
			else
				component:Set(option, true)
			end
		end)
		connect(button.MouseEnter, function()
			if
				not (
					if component.Multiple then table.find(component.Value, option) ~= nil else component.Value == option
				)
			then
				self:_Animate(button, Theme.Motion.Hover, { BackgroundTransparency = 0.94 })
			end
		end)
		connect(button.MouseLeave, function()
			local active = if component.Multiple
				then table.find(component.Value, option) ~= nil
				else component.Value == option
			self:_Animate(button, Theme.Motion.Release, { BackgroundTransparency = active and 0.88 or 1 })
		end)
	end
	self._openDropdown.Repaint = function()
		for index, choice in buttons do
			local id = component.Options[index]
			local active = if component.Multiple then table.find(component.Value, id) ~= nil else component.Value == id
			paint(choice, "TextColor3", component.OptionColors[id] or (active and "Accent" or "DropdownText"))
			self:_Animate(choice, Theme.Motion.Hover, { BackgroundTransparency = if active then 0.88 else 1 })
		end
	end
	connect(dismiss.Activated, function()
		self:_CloseDropdown()
	end)
	connect(trigger:GetPropertyChangedSignal("AbsolutePosition"), function()
		self:_CloseDropdown()
	end)
	connect(trigger:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:_CloseDropdown()
	end)
	connect(UserInputService.InputBegan, function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Escape then
			self:_CloseDropdown()
		end
	end)
	self:_EnterPopover(host)
end
function Library:CreateDropdown(config: {
	description: string?,
	flag: string?,
	persist: boolean?,
	parent: Instance,
	text: string,
	options: { string },
	subOptions: any?,
	optionColors: { [string]: Color3 }?,
	default: (string | { string })?,
	multiple: boolean?,
	callback: any,
}): any
	assert(type(config) == "table", "CreateDropdown expects a configuration table")
	assert(
		config.subOptions == nil or config.subOptions == true or type(config.subOptions) == "function",
		"Dropdown subOptions must be true or a function"
	)
	local window = self
	local parent, text, options, defaultValue, callback =
		config.parent, config.text, config.options, config.default, config.callback
	assert(
		type(options) == "table" and (#options > 0 or config.multiple == true) and #options <= 100,
		"Dropdown requires 1 to 100 options"
	)
	local seen: { [string]: boolean } = {}
	for _, option in options do
		assert(type(option) == "string" and not seen[option], "Dropdown options must be unique strings")
		seen[option] = true
	end
	local multiple = config.multiple == true
	local function normalize(value: any): any
		if not multiple then
			assert(seen[value], "Dropdown value must be an option")
			return value
		end
		assert(type(value) == "table", "Multi dropdown requires an array")
		local chosen = {}
		for key, option in value do
			assert(
				type(key) == "number" and key % 1 == 0 and key >= 1 and key <= #value and seen[option],
				"Invalid multi dropdown selection"
			)
			chosen[option] = true
		end
		local ordered = {}
		for _, option in options do
			if chosen[option] then
				table.insert(ordered, option)
			end
		end
		return ordered
	end
	local initial = normalize(if defaultValue == nil then (if multiple then {} else options[1]) else defaultValue)
	assert(callback == nil or type(callback) == "function", "Callback must be a function")
	local fieldY = Theme.Sizes.LabelHeight + Theme.Sizes.LabelGap
	local row = self:_Row(parent, "DropdownRow", fieldY + Theme.Sizes.InputHeight)
	local caption = label(row, "Label", text, 12, "Text", UDim2.new(1 - Theme.Sizes.InlineFieldWidth, -10, 1, 0))
	local trigger = create("TextButton", {
		Name = "Trigger",
		Parent = row,
		Size = UDim2.new(1, 0, 0, Theme.Sizes.InputHeight),
		Position = UDim2.fromOffset(0, fieldY),
		BackgroundColor3 = "Dropdown",
		BackgroundTransparency = Theme.Transparency.Dropdown,
		Text = "",
		BorderSizePixel = 0,
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(1, 0.5),
	})
	corner(trigger, Theme.Radius.Control)
	stroke(trigger, "DropdownBorder")
	local selected = label(
		trigger,
		"SelectedText",
		if multiple then "" else initial,
		11,
		"DropdownText",
		UDim2.new(1, -42, 1, 0),
		UDim2.fromOffset(Theme.Sizes.ControlPaddingX, 0)
	)
	local chevron = frame("Chevron", trigger, UDim2.fromOffset(14, 14), UDim2.new(1, -21, 0.5, -7))
	for index, angle in { 45, -45 } do
		local arrow =
			frame("Arrow" .. index, chevron, UDim2.fromOffset(6, 1), UDim2.fromOffset(if index == 1 then 5 else 9, 7))
		arrow.AnchorPoint = Vector2.new(0.5, 0.5)
		arrow.Rotation = angle
		paint(arrow, "BackgroundColor3", "TextMuted")
		arrow.BackgroundTransparency = 0
	end
	local component = self:_Component(row)
	fitDropdownText(selected, 0, function(signal, callback)
		component:Connect(signal, callback)
	end)
	component.OptionColors = config.optionColors or {}
	assert(type(component.OptionColors) == "table", "optionColors must be a table")
	for id, color in component.OptionColors do
		assert(type(id) == "string" and typeof(color) == "Color3", "Expected option ID and Color3")
	end
	component.Trigger = trigger
	component.Chevron = chevron
	component:Connect(chevron.Destroying, function()
		self:_CancelMotionTree(chevron, true)
	end)
	component.Options = table.clone(options)
	component.Multiple = multiple
	component.Value = initial
	function component:Set(value: any, notify: boolean?)
		value = normalize(value)
		if self._dead then
			return
		end
		self.Value = value
		local id = if not multiple then value elseif #value == 1 then value[1] else nil
		paint(selected, "TextColor3", (id and self.OptionColors[id]) or "DropdownText")
		if window._openDropdown and window._openDropdown.Owner == self and window._openDropdown.Repaint then
			window._openDropdown.Repaint()
		end
		window:_BindLocale(selected, "Text", function()
			if self.StatusText then
				return self.StatusText(value)
			end
			local current = config.parent
			local localize = true
			while current do
				if current:GetAttribute("LocaleExcluded") then
					localize = false
					break
				end
				current = current.Parent
			end
			local function display(source)
				return if localize then window:_Translate(source) else source
			end
			if not multiple then
				return display(component.Value)
			end
			local count = #component.Value
			if count ~= 1 then
				local key = if count == 0 then "None" else "Various"
				local summary = display(key)
				if summary == key and baseLocale(window.Language) == "zh" then
					return if count == 0 then "\u{65e0}" else "\u{591a}\u{9879}"
				end
				return summary
			end
			return display(component.Value[1])
		end)
		row:SetAttribute("Value", if multiple then table.concat(value, ",") else value)
		if notify then
			window:_ControlChanged(component)
			invoke(callback, if multiple then table.clone(value) else value)
		end
	end
	function component:Refresh(newOptions: { string }, value: any?)
		assert(
			type(newOptions) == "table" and (#newOptions > 0 or multiple) and #newOptions <= 100,
			"Dropdown requires 1 to 100 options unless multiple"
		)
		local nextSeen = {}
		for _, option in newOptions do
			assert(type(option) == "string" and not nextSeen[option], "Dropdown options must be unique strings")
			nextSeen[option] = true
		end
		if window._openDropdown and window._openDropdown.Owner == self then
			window:_CloseDropdown(true)
		end
		self.Options = table.clone(newOptions)
		options, seen = self.Options, nextSeen
		self:Set(if value ~= nil then value else (if multiple then {} else newOptions[1]), false)
	end
	component.Resize = function()
		local dimensions = self.Compact and Theme.Mobile or Theme.Sizes
		trigger.Size = UDim2.new(Theme.Sizes.InlineFieldWidth, 0, 0, dimensions.InputHeight)
		trigger.Position = UDim2.fromScale(1, 0.5)
		row.Size = UDim2.new(1, 0, 0, math.max(dimensions.InputHeight, dimensions.ToggleRowHeight))
	end
	component:Connect(trigger.Activated, function()
		if self._hud and self._hud.menu and self._hud.menu.control == component then
			return
		end
		self:_OpenDropdown(component)
	end)
	component:Set(initial, false)
	component.Resize()
	self:_RegisterConfig(component, config, "dropdown")
	if config.subOptions then
		self:_CreateControlOptions(component, config, config.subOptions)
		component.OptionsButton.Position = UDim2.new(1 - Theme.Sizes.InlineFieldWidth, -6, 0.5, 0)
		caption.Size = UDim2.new(1 - Theme.Sizes.InlineFieldWidth, -36, 1, 0)
	end
	self:_Describe(component, config)
	return component
end
