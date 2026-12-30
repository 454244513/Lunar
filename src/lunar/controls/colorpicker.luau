--!nonstrict
function Library:CreateColorpicker(config: any): any
	assert(type(config) == "table", "CreateColorpicker expects a configuration table")
	validateColorpicker(config)
	local parent, text = config.parent, config.text
	local row = self:_Row(parent, "ColorpickerRow", Theme.Sizes.ColorRowHeight)
	local colorLabel = label(row, "Label", text, 12, "Text", UDim2.new(1, -45, 0, Theme.Sizes.LabelHeight))
	local trigger = create("TextButton", {
		Name = "ColorButton",
		Parent = row,
		Size = UDim2.fromOffset(29, 22),
		Position = UDim2.fromScale(1, 0),
		AnchorPoint = Vector2.new(1, 0),
		BackgroundColor3 = "Control",
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
	})
	corner(trigger, 5)
	stroke(trigger, "Border")
	local swatchBase = frame("SwatchBase", trigger, UDim2.new(1, -6, 1, -6), UDim2.fromOffset(3, 3))
	checkerboard(swatchBase, 4, 2)
	corner(swatchBase, 3)
	local swatch = frame("Swatch", swatchBase, UDim2.fromScale(1, 1))
	corner(swatch, 3)
	local component = self:_Component(row)
	component.Trigger = trigger
	self:_BindClickFeedback(component, trigger)
	local owner = self
	local multiple = config.colors ~= nil
	local function refresh()
		if component._dead then
			return
		end
		if multiple then
			local active = component.Colors[component.ActiveColor]
			component.Value, component.Transparency = active.Value, active.Transparency
			component.Hue, component.Saturation, component.Brightness = active.Hue, active.Saturation, active.Brightness
		end
		row:SetAttribute("Value", component.Value)
		row:SetAttribute("Transparency", component.Transparency)
		swatch.BackgroundColor3, swatch.BackgroundTransparency = component.Value, component.Transparency
		local popover = owner._openDropdown
		if popover and popover.Owner == component and popover.Refresh then
			popover.Refresh()
		end
	end
	local function initialize(channel, definition, id)
		channel.Value = definition.default
		channel.Transparency = definition.transparency or 0
		channel.Hue, channel.Saturation, channel.Brightness = channel.Value:ToHSV()
		local function changed(notify)
			refresh()
			if notify then
				owner:_ControlChanged(channel)
				invoke(definition.callback, channel.Value, channel.Transparency)
				if multiple then
					invoke(config.callback, channel.Value, channel.Transparency, id)
				end
			end
		end
		function channel:SetTransparency(value, notify)
			assert(finite(value) and value >= 0 and value <= 1, "Transparency must be within 0\u{2013}1")
			if self._dead then
				return
			end
			self.Transparency = value
			changed(notify)
		end
		function channel:Set(value, notify, preserveHSV)
			assert(typeof(value) == "Color3", "Colorpicker value must be Color3")
			assert(
				finite(value.R)
					and finite(value.G)
					and finite(value.B)
					and value.R >= 0
					and value.R <= 1
					and value.G >= 0
					and value.G <= 1
					and value.B >= 0
					and value.B <= 1,
				"Colorpicker channels must be finite and within 0\u{2013}1"
			)
			if self._dead then
				return
			end
			if not preserveHSV then
				local hue, saturation, brightness = value:ToHSV()
				if saturation > 0 and brightness > 0 then
					self.Hue = hue
				end
				if brightness > 0 then
					self.Saturation = saturation
				end
				self.Brightness = brightness
			end
			self.Value = value
			changed(notify)
		end
	end
	if multiple then
		component.Colors, component.ColorOrder, component.ColorNames = {}, {}, {}
		component.ActiveColor = config.colors[1].id
		for _, definition in ipairs(config.colors) do
			local id = definition.id
			local channel = {
				_dead = false,
			}
			component.Colors[id] = channel
			table.insert(component.ColorOrder, id)
			component.ColorNames[id] = definition.text or id
			initialize(channel, definition, id)
		end
		function component:Set(value, notify, preserveHSV)
			self.Colors[self.ActiveColor]:Set(value, notify, preserveHSV)
		end
		function component:SetTransparency(value, notify)
			self.Colors[self.ActiveColor]:SetTransparency(value, notify)
		end
		function component:SelectColor(id)
			assert(self.Colors[id] ~= nil, "Unknown color ID")
			if self._dead or self.ActiveColor == id then
				return
			end
			local popover = owner._openDropdown
			if popover and popover.Owner == self and popover.EndColorEdit then
				popover.EndColorEdit()
			end
			self.ActiveColor = id
			refresh()
		end
		local destroy = component.Destroy
		function component:Destroy()
			if self._dead then
				return
			end
			for _, channel in pairs(self.Colors) do
				channel._dead = true
			end
			destroy(self)
		end
	else
		initialize(component, config)
	end
	component.Resize = function()
		row.Size = UDim2.new(1, 0, 0, self.Compact and Theme.Mobile.ColorRowHeight or Theme.Sizes.ColorRowHeight)
		colorLabel.Position = UDim2.new()
		colorLabel.Size = UDim2.new(1, -45, 0, Theme.Sizes.LabelHeight)
	end
	component:Connect(trigger.Activated, function()
		self:_OpenColorpicker(component)
	end)
	refresh()
	component.Resize()
	local registered, issue = pcall(function()
		if multiple then
			for _, definition in ipairs(config.colors) do
				local childConfig = table.clone(definition)
				childConfig.parent = parent
				childConfig.text = text .. "/" .. definition.id
				childConfig.flag = definition.flag or (config.flag and config.flag .. "/" .. definition.id)
				if config.persist == false then
					childConfig.persist = false
				end
				self:_RegisterConfig(component.Colors[definition.id], childConfig, "color")
			end
		else
			self:_RegisterConfig(component, config, "color")
		end
	end)
	if not registered then
		component:Destroy()
		error(issue, 0)
	end
	self:_Describe(component, config)
	return component
end
function Library:_OpenColorpicker(component: any)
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
	local margin = Theme.Sizes.ViewportMargin
	local rootSize = self.Root.AbsoluteSize
	local tabHeight = component.Colors and 38 or 0
	local function selected()
		return component.Colors and component.Colors[component.ActiveColor] or component
	end
	local width, height = 296, 362 + tabHeight
	local scale = math.min(
		self.Scale.Scale,
		math.max(1, rootSize.X - 2 * margin) / width,
		math.max(1, rootSize.Y - 2 * margin) / height
	)
	local bounds = trigger.AbsolutePosition - self.Root.AbsolutePosition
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
		Size = UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	host.ZIndex = 2
	create("UIScale", { Parent = host, Scale = scale })
	local y = bounds.Y + trigger.AbsoluteSize.Y + 6
	if y + height * scale > rootSize.Y - margin then
		y = bounds.Y - height * scale - 6
	end
	host.Position = UDim2.fromOffset(
		math.clamp(
			bounds.X + trigger.AbsoluteSize.X - width * scale,
			margin,
			math.max(margin, rootSize.X - width * scale - margin)
		),
		math.clamp(y, margin, math.max(margin, rootSize.Y - height * scale - margin))
	)
	local panel = frame("ColorPicker", host, UDim2.fromScale(1, 1))
	paint(panel, "BackgroundColor3", "Popover")
	panel.BackgroundTransparency = 0
	corner(panel, Theme.Radius.Dropdown)
	stroke(panel, "DropdownBorder")
	label(panel, "Title", "Color picker", 12, "Text", UDim2.fromOffset(272, 24), UDim2.fromOffset(12, 8))
	local white = Color3.new(1, 1, 1)
	local black = Color3.new(0, 0, 0)
	local function surface(name: string, position: UDim2, size: UDim2): TextButton
		if position.Y.Offset >= 178 then
			position = position + UDim2.fromOffset(0, tabHeight)
		end
		return create("TextButton", {
			Name = name,
			Parent = panel,
			Position = position,
			Size = size,
			BackgroundColor3 = white,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
		})
	end
	local saturationValue = surface("SaturationValue", UDim2.fromOffset(12, 36), UDim2.fromOffset(272, 130))
	corner(saturationValue, 4)
	local saturation = frame("Saturation", saturationValue, UDim2.fromScale(1, 1))
	saturation.BackgroundColor3 = white
	saturation.BackgroundTransparency = 0
	corner(saturation, 4)
	create(
		"UIGradient",
		{ Parent = saturation, Color = ColorSequence.new(white, white), Transparency = NumberSequence.new(0, 1) }
	)
	local shade = frame("ValueShade", saturationValue, UDim2.fromScale(1, 1))
	shade.BackgroundColor3 = black
	shade.BackgroundTransparency = 0
	corner(shade, 4)
	create("UIGradient", { Parent = shade, Rotation = 90, Transparency = NumberSequence.new(1, 0) })
	local cursor = frame("Cursor", saturationValue, UDim2.fromOffset(10, 10))
	cursor.AnchorPoint = Vector2.new(0.5, 0.5)
	cursor.BackgroundColor3 = white
	cursor.BackgroundTransparency = 0
	cursor.ZIndex = 3
	create("UICorner", { Parent = cursor, CornerRadius = UDim.new(0.5, 0) })
	stroke(cursor, Color3.fromRGB(139, 153, 174))
	local hue = surface("Hue", UDim2.fromOffset(12, 178), UDim2.fromOffset(272, 18))
	corner(hue, 4)
	local hueKeys = {}
	for index = 0, 6 do
		table.insert(hueKeys, ColorSequenceKeypoint.new(index / 6, Color3.fromHSV(index / 6, 1, 1)))
	end
	create("UIGradient", { Parent = hue, Color = ColorSequence.new(hueKeys) })
	local hueCursor = frame("Cursor", hue, UDim2.new(0, 3, 1, 4))
	hueCursor.AnchorPoint = Vector2.new(0.5, 0.5)
	hueCursor.BackgroundColor3 = white
	hueCursor.BackgroundTransparency = 0
	corner(hueCursor, 2)
	stroke(hueCursor, Color3.fromRGB(139, 153, 174))
	local transparencyBar = surface("Transparency", UDim2.fromOffset(12, 208), UDim2.fromOffset(272, 18))
	checkerboard(transparencyBar, 34, 2)
	corner(transparencyBar, 4)
	local transparencyColor = frame("Color", transparencyBar, UDim2.fromScale(1, 1))
	transparencyColor.BackgroundTransparency = 0
	corner(transparencyColor, 4)
	create("UIGradient", { Parent = transparencyColor, Transparency = NumberSequence.new(0, 1) })
	local transparencyCursor = frame("Cursor", transparencyBar, UDim2.new(0, 3, 1, 4))
	transparencyCursor.AnchorPoint = Vector2.new(0.5, 0.5)
	transparencyCursor.BackgroundColor3 = white
	transparencyCursor.BackgroundTransparency = 0
	corner(transparencyCursor, 2)
	stroke(transparencyCursor, Color3.fromRGB(139, 153, 174))
	local indicators = { [saturationValue] = cursor, [hue] = hueCursor, [transparencyBar] = transparencyCursor }
	local indicatorScales = {}
	local surfaceBorders = {}
	for target, indicator in indicators do
		indicator.ZIndex = 3
		indicatorScales[target] = create("UIScale", { Parent = indicator, Scale = 1 })
		surfaceBorders[target] = stroke(target, Color3.fromRGB(139, 153, 174))
		surfaceBorders[target].Transparency = 0.65
	end
	local previewBase = frame("PreviewBase", panel, UDim2.fromOffset(44, 30), UDim2.fromOffset(240, 258 + tabHeight))
	checkerboard(previewBase, 4, 3)
	corner(previewBase, 4)
	local preview = frame("Preview", previewBase, UDim2.fromScale(1, 1))
	corner(preview, 4)
	stroke(previewBase, "Border")
	local function field(name: string, x: number, y: number, fieldWidth: number): TextBox
		local box = create("TextBox", {
			Name = name,
			Parent = panel,
			Position = UDim2.fromOffset(x, y + tabHeight),
			Size = UDim2.fromOffset(fieldWidth, 30),
			BackgroundColor3 = "Control",
			BorderSizePixel = 0,
			Font = Enum.Font.GothamMedium,
			TextSize = 11 * Theme.Sizes.FontScale,
			TextColor3 = "Text",
			Text = "",
			ClearTextOnFocus = false,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextWrapped = false,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ClipsDescendants = true,
		})
		corner(box, 4)
		stroke(box, "Border")
		create("UIPadding", { Parent = box, PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) })
		return box
	end
	label(panel, "HexLabel", "HEX", 10, "TextMuted", UDim2.fromOffset(96, 20), UDim2.fromOffset(12, 234 + tabHeight))
	label(
		panel,
		"TransparencyLabel",
		"Transp. %",
		10,
		"TextMuted",
		UDim2.fromOffset(108, 20),
		UDim2.fromOffset(120, 234 + tabHeight)
	)
	local hex = field("Hex", 12, 258, 96)
	local transparencyInput = field("TransparencyInput", 120, 258, 68)
	local red, green, blue = field("R", 12, 320, 48), field("G", 72, 320, 48), field("B", 132, 320, 48)
	for index, name in { "R", "G", "B" } do
		label(
			panel,
			name .. "Label",
			name,
			10,
			"TextMuted",
			UDim2.fromOffset(48, 20),
			UDim2.fromOffset(12 + (index - 1) * 60, 296 + tabHeight)
		)
	end
	local connections = {}
	local function connect(signal: any, fn: any)
		table.insert(connections, signal:Connect(fn))
	end
	local tabs = {}
	if component.Colors then
		local strip = create("ScrollingFrame", {
			Name = "ColorTabs",
			Parent = panel,
			Position = UDim2.fromOffset(12, 178),
			Size = UDim2.fromOffset(272, 28),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			CanvasSize = UDim2.new(),
			AutomaticCanvasSize = Enum.AutomaticSize.X,
			ScrollBarThickness = 2,
			ScrollingDirection = Enum.ScrollingDirection.X,
			ClipsDescendants = true,
		})
		create("UIListLayout", {
			Parent = strip,
			FillDirection = Enum.FillDirection.Horizontal,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		})
		local tabWidth = if #component.ColorOrder == 1 then 272 else 133
		for index, id in ipairs(component.ColorOrder) do
			local button = create("TextButton", {
				Name = "ColorTab" .. index,
				Parent = strip,
				Size = UDim2.fromOffset(tabWidth, 26),
				LayoutOrder = index,
				Text = "",
				Font = Enum.Font.GothamMedium,
				TextSize = 10 * Theme.Sizes.FontScale,
				TextColor3 = "TextSecondary",
				BackgroundColor3 = "Control",
				BorderSizePixel = 0,
				AutoButtonColor = false,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			button:SetAttribute("ColorId", id)
			corner(button, 4)
			local caption = label(
				button,
				"ColorName",
				component.ColorNames[id],
				10,
				"TextSecondary",
				UDim2.new(1, -32, 1, 0),
				UDim2.fromOffset(26, 0)
			)
			caption.TextTruncate = Enum.TextTruncate.AtEnd
			local swatch = frame("TabSwatch", button, UDim2.fromOffset(14, 14), UDim2.new(0, 6, 0.5, 0))
			swatch.AnchorPoint = Vector2.new(0, 0.5)
			corner(swatch, 3)
			tabs[id] = { Button = button, Swatch = swatch, Label = caption }
			connect(button.Activated, function()
				component:SelectColor(id)
			end)
		end
	end
	local commitFields, skipFocusLost = {}, {}
	local drag: any = nil
	local hovered: any = nil
	local function feedback(target: any, active: boolean)
		self:_Animate(indicatorScales[target], 0.12, { Scale = active and 1.25 or 1 })
		self:_Animate(
			surfaceBorders[target],
			0.12,
			{ Transparency = active and 0.1 or (hovered == target and 0.35 or 0.65) }
		)
	end
	local function refresh(instant: boolean?)
		for id, tab in pairs(tabs) do
			local color = component.Colors[id]
			local active = component.ActiveColor == id
			paint(tab.Button, "BackgroundColor3", active and "Accent" or "Control")
			paint(tab.Label, "TextColor3", active and "Text" or "TextSecondary")
			tab.Button.BackgroundTransparency = active and 0.7 or 0
			tab.Button:SetAttribute("Selected", active)
			tab.Swatch.BackgroundColor3 = color.Value
			tab.Swatch.BackgroundTransparency = color.Transparency
		end
		local value = selected().Value
		saturationValue.BackgroundColor3 = Color3.fromHSV(selected().Hue, 1, 1)
		local positions = {
			[cursor] = UDim2.fromScale(selected().Saturation, 1 - selected().Brightness),
			[hueCursor] = UDim2.fromScale(selected().Hue, 0.5),
			[transparencyCursor] = UDim2.fromScale(selected().Transparency, 0.5),
		}
		for indicator, position in positions do
			if instant then
				indicator.Position = position
			else
				self:_Animate(indicator, 0.075, { Position = position })
			end
		end
		preview.BackgroundColor3 = value
		preview.BackgroundTransparency = selected().Transparency
		transparencyColor.BackgroundColor3 = value
		transparencyInput.Text = string.format("%.1f", selected().Transparency * 100)
		hex.Text = "#" .. string.upper(value:ToHex())
		red.Text = tostring(math.round(value.R * 255))
		green.Text = tostring(math.round(value.G * 255))
		blue.Text = tostring(math.round(value.B * 255))
	end
	self._openDropdown = {
		Owner = component,
		Host = host,
		Dismiss = dismiss,
		Connections = connections,
		Refresh = refresh,
		EndColorEdit = function()
			if drag then
				feedback(drag.Surface, false)
				drag = nil
			end
			local focused = UserInputService:GetFocusedTextBox()
			if focused and focused:IsDescendantOf(host) then
				if commitFields[focused] then
					commitFields[focused]()
					skipFocusLost[focused] = true
				end
				focused:ReleaseFocus()
			end
		end,
		Cleanup = function()
			drag = nil
			local focused = UserInputService:GetFocusedTextBox()
			if focused and focused:IsDescendantOf(host) then
				focused:ReleaseFocus()
			end
		end,
	}
	self.PopoverLayer.Visible = true
	trigger:SetAttribute("Expanded", true)
	local function update(input: InputObject)
		if not drag then
			return
		end
		local target = drag.Surface
		local size = target.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local position = target.AbsolutePosition
		local x = math.clamp((input.Position.X - position.X) / size.X, 0, 1)
		if target == transparencyBar then
			selected():SetTransparency(x, x ~= selected().Transparency)
			return
		elseif target == hue then
			selected().Hue = x
		else
			selected().Saturation = x
			selected().Brightness = 1 - math.clamp((input.Position.Y - position.Y) / size.Y, 0, 1)
		end
		local value = Color3.fromHSV(selected().Hue, selected().Saturation, selected().Brightness)
		selected():Set(value, value ~= selected().Value, true)
	end
	for _, target in
		{
			saturationValue,
			hue,
			transparencyBar,
		}
	do
		connect(target.MouseEnter, function()
			hovered = target
			feedback(target, drag and drag.Surface == target or false)
		end)
		connect(target.MouseLeave, function()
			if hovered == target then
				hovered = nil
			end
			feedback(target, drag and drag.Surface == target or false)
		end)
		connect(target.InputBegan, function(input: InputObject)
			if
				drag
				or (
					input.UserInputType ~= Enum.UserInputType.MouseButton1
					and input.UserInputType ~= Enum.UserInputType.Touch
				)
			then
				return
			end
			local focused = UserInputService:GetFocusedTextBox()
			if focused then
				focused:ReleaseFocus()
			end
			drag = { Surface = target, Input = input }
			feedback(target, true)
			update(input)
		end)
	end
	connect(UserInputService.InputChanged, function(input: InputObject)
		if
			drag
			and (
				input == drag.Input
				or (
					drag.Input.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseMovement
				)
			)
		then
			update(input)
		end
	end)
	connect(UserInputService.InputEnded, function(input: InputObject)
		if
			drag
			and (
				input == drag.Input
				or (
					drag.Input.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseButton1
				)
			)
		then
			update(input)
			feedback(drag.Surface, false)
			drag = nil
		end
	end)
	connect(UserInputService.WindowFocusReleased, function()
		if drag then
			feedback(drag.Surface, false)
		end
		drag = nil
	end)
	commitFields[hex] = function()
		local text = string.match(hex.Text, "^%s*(.-)%s*$") or ""
		text = string.gsub(text, "^#", "")
		if (#text == 3 or #text == 6) and string.match(text, "^%x+$") then
			if #text == 3 then
				text = string.gsub(text, ".", "%0%0")
			end
			local value = Color3.fromHex(text)
			selected():Set(value, value ~= selected().Value)
		end
		refresh()
	end
	local channels = { red, green, blue }
	commitFields[transparencyInput] = function()
		local number = tonumber(transparencyInput.Text)
		if finite(number) and number >= 0 and number <= 100 then
			local value = number / 100
			selected():SetTransparency(value, value ~= selected().Transparency)
		end
		refresh()
	end
	for index, box in channels do
		commitFields[box] = function()
			local number = tonumber(box.Text)
			if finite(number) and number >= 0 and number <= 255 then
				local value = selected().Value
				local rgb = { value.R, value.G, value.B }
				rgb[index] = math.round(number) / 255
				value = Color3.new(rgb[1], rgb[2], rgb[3])
				selected():Set(value, value ~= selected().Value)
			end
			refresh()
		end
	end
	for box, commit in pairs(commitFields) do
		connect(box.FocusLost, function()
			if skipFocusLost[box] then
				skipFocusLost[box] = nil
			else
				commit()
			end
		end)
	end
	connect(dismiss.Activated, function()
		self:_CloseDropdown()
	end)
	connect(trigger:GetPropertyChangedSignal("AbsolutePosition"), function()
		self:_CloseDropdown()
	end)
	connect(UserInputService.InputBegan, function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Escape then
			self:_CloseDropdown()
		end
	end)
	refresh(true)
	self:_EnterPopover(host)
end
