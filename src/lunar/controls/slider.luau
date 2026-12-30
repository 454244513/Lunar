--!nonstrict
function Library:_CancelSlider()
	local drag = self._sliderDrag
	self._sliderDrag = nil
	if drag and not drag.Owner._dead then
		drag.Owner:SetDragging(false)
	end
end
validateColorpicker = function(config: any)
	assert(type(config) == "table", "Colorpicker expects a configuration table")
	if config.colors ~= nil then
		assert(
			type(config.colors) == "table" and #config.colors >= 1 and #config.colors <= 8,
			"Colors requires 1 to 8 entries"
		)
		assert(config.callback == nil or type(config.callback) == "function", "Callback must be a function")
		assert(config.persist == nil or type(config.persist) == "boolean", "Control persist must be boolean")
		local seen = {}
		for key, definition in pairs(config.colors) do
			assert(
				type(key) == "number" and key % 1 == 0 and key >= 1 and key <= #config.colors,
				"Colors must be an array"
			)
			assert(type(definition) == "table" and definition.colors == nil, "Invalid color definition")
			local id = definition.id
			assert(
				type(id) == "string" and #id > 0 and #id <= 64 and not seen[id],
				"Color IDs must be unique strings of 1 to 64 bytes"
			)
			assert(
				definition.text == nil or (type(definition.text) == "string" and #definition.text > 0),
				"Color text must be a nonempty string"
			)
			seen[id] = true
			validateColorpicker(definition)
		end
		return
	end
	local color = config.default
	assert(typeof(color) == "Color3", "Colorpicker requires Color3")
	assert(
		finite(color.R)
			and finite(color.G)
			and finite(color.B)
			and color.R >= 0
			and color.R <= 1
			and color.G >= 0
			and color.G <= 1
			and color.B >= 0
			and color.B <= 1,
		"Colorpicker channels must be finite and within 0\u{2013}1"
	)
	assert(config.callback == nil or type(config.callback) == "function", "Callback must be a function")
	local transparency = if config.transparency == nil then 0 else config.transparency
	assert(finite(transparency) and transparency >= 0 and transparency <= 1, "Transparency must be within 0\u{2013}1")
end
function Library:CreateSlider(config: {
	tag: string?,
	description: string?,
	flag: string?,
	persist: boolean?,
	parent: Instance,
	text: string,
	min: number,
	max: number,
	default: number,
	step: number?,
	suffix: string?,
	valueLabels: { [number]: string }?,
	colorpicker: any?,
	callback: any,
}): any
	assert(type(config) == "table", "CreateSlider expects a configuration table")
	if config.colorpicker ~= nil then
		validateColorpicker(config.colorpicker)
	end
	local window = self
	local parent, text, minimum, maximum, defaultValue, callback =
		config.parent, config.text, config.min, config.max, config.default, config.callback
	assert(
		finite(minimum) and finite(maximum) and minimum < maximum and finite(maximum - minimum),
		"Slider requires finite min < max"
	)
	assert(finite(defaultValue), "Slider default must be finite")
	assert(callback == nil or type(callback) == "function", "Callback must be a function")
	local step = config.step
	local suffix = if config.suffix == nil then "" else config.suffix
	assert(type(suffix) == "string" and #suffix <= 64, "Slider suffix must be a string up to 64 bytes")
	assert(step == nil or (finite(step) and step > 0), "Slider step must be positive and finite")
	assert(step == nil or (maximum - minimum) / step <= 2 ^ 52, "Slider step is too small for its range")
	local function snap(value: number): number
		value = math.clamp(value, minimum, maximum)
		if step and value > minimum and value < maximum then
			value = math.clamp(minimum + math.round((value - minimum) / step) * step, minimum, maximum)
		end
		return value
	end
	local function formatNumber(value: number): string
		return string.format("%.15g", value)
	end
	assert(config.valueLabels == nil or type(config.valueLabels) == "table", "Slider valueLabels must be a table")
	local valueLabels: { [string]: string } = {}
	for value, textLabel in config.valueLabels or {} do
		assert(finite(value) and value >= minimum and value <= maximum, "Slider label value must be within min and max")
		assert(
			type(textLabel) == "string" and #textLabel > 0 and #textLabel <= 64,
			"Slider value label must be 1\u{2013}64 bytes"
		)
		valueLabels[formatNumber(value)] = textLabel
	end
	local function formatValue(value: number): string
		local mapped = valueLabels[formatNumber(value)]
		return if mapped then window:_Translate(mapped) else formatNumber(value) .. suffix
	end
	local dimensions = self.Compact and Theme.Mobile or Theme.Sizes
	local labelHeight = Theme.Sizes.LabelHeight
	local fieldY = labelHeight + dimensions.SliderFieldGap
	local row = self:_Row(parent, "SliderRow", fieldY + dimensions.SliderHitHeight)
	local sliderLabel =
		label(row, "Label", text, 12, "Text", UDim2.new(1, -dimensions.SliderValueWidth - 8, 0, labelHeight))
	local output = create("TextBox", {
		Name = "ValueInput",
		ZIndex = 2,
		Parent = row,
		Size = UDim2.fromOffset(dimensions.SliderValueWidth, dimensions.SliderValueHeight),
		Position = UDim2.new(1, 0, 0, fieldY),
		AnchorPoint = Vector2.new(1, 0),
		Text = "",
		ClearTextOnFocus = false,
		MultiLine = false,
		TextColor3 = "DropdownText",
		TextSize = 11 * Theme.Sizes.FontScale,
		Font = Enum.Font.GothamMedium,
		BackgroundColor3 = "Dropdown",
		BackgroundTransparency = Theme.Transparency.Dropdown,
		BorderSizePixel = 0,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ClipsDescendants = true,
	})
	corner(output, Theme.Radius.Control)
	local outputStroke = stroke(output, "DropdownBorder")
	create("UIPadding", { Parent = output, PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4) })
	local hit = create("TextButton", {
		Name = "HitArea",
		Parent = row,
		Size = UDim2.new(1, -dimensions.SliderValueWidth - dimensions.SliderValueGap, 0, dimensions.SliderHitHeight),
		Position = UDim2.fromOffset(0, fieldY),
		BackgroundTransparency = 1,
		Text = "",
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Active = true,
	})
	local track = frame("Track", hit, UDim2.new(1, 0, 0, Theme.Sizes.SliderTrackHeight), UDim2.fromScale(0, 0.5))
	track.AnchorPoint = Vector2.new(0, 0.5)
	paint(track, "BackgroundColor3", "SliderTrack")
	track.BackgroundTransparency = 0
	create("UICorner", { Parent = track, CornerRadius = UDim.new(1, 0) })
	local fill = frame("Fill", track, UDim2.fromScale(0, 1))
	paint(fill, "BackgroundColor3", "Accent")
	fill.BackgroundTransparency = 0
	fill.ClipsDescendants = true
	create("UICorner", { Parent = fill, CornerRadius = UDim.new(1, 0) })
	local point = create("CanvasGroup", {
		Name = "DragPoint",
		Parent = track,
		Size = UDim2.fromOffset(30, 30),
		Position = UDim2.fromScale(0, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		GroupTransparency = 1,
		ZIndex = 2,
	})
	for index, diameter in { 28, 22, 18, Theme.Sizes.SliderDragPointSize } do
		local ring = frame(
			if index == 4 then "Dot" else "Glow",
			point,
			UDim2.fromOffset(diameter, diameter),
			UDim2.fromScale(0.5, 0.5)
		)
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.BackgroundColor3 = Color3.new(1, 1, 1)
		ring.BackgroundTransparency = if index == 4 then 0 else 0.98 - index * 0.04
		create("UICorner", { Parent = ring, CornerRadius = UDim.new(0.5, 0) })
	end
	local component = self:_Component(row)
	component.HitArea = hit
	component.Track = track
	component.Fill = fill
	component.ValueInput = output
	component.Value = snap(defaultValue)
	component.Step = step
	component.Minimum, component.Maximum = minimum, maximum
	local hovering = false
	local function pointAlpha()
		return if row:GetAttribute("Dragging") then 0 elseif hovering then 0.28 else 1
	end
	component:Connect(hit.MouseEnter, function()
		hovering = true
		component:Tween(point, Theme.Motion.Hover, { GroupTransparency = pointAlpha() })
	end)
	component:Connect(hit.MouseLeave, function()
		hovering = false
		component:Tween(point, Theme.Motion.Release, { GroupTransparency = pointAlpha() })
	end)
	self._feedbackViews = self._feedbackViews or {}
	self._feedbackViews[hit] = function()
		hovering = false
		component:Tween(point, 0, { GroupTransparency = pointAlpha() }, true)
	end
	hit.Destroying:Connect(function()
		self._feedbackViews[hit] = nil
	end)
	function component:Set(value: number, notify: boolean?, instant: boolean?)
		assert(finite(value), "Slider value must be finite")
		if self._dead then
			return
		end
		value = snap(value)
		self.Value = value
		row:SetAttribute("Value", value)
		if not output:IsFocused() then
			output.Text = formatValue(value)
		end
		self:Tween(fill, Theme.Motion.SliderFollow, {
			Size = UDim2.fromScale((value - minimum) / (maximum - minimum), 1),
		}, instant)
		self:Tween(point, Theme.Motion.SliderFollow, {
			Position = UDim2.fromScale((value - minimum) / (maximum - minimum), 0.5),
			GroupTransparency = pointAlpha(),
		}, instant)
		if notify then
			window:_ControlChanged(component)
			invoke(callback, value)
		end
	end
	function component:SetDragging(active: boolean)
		row:SetAttribute("Dragging", active)
		self:Tween(point, Theme.Motion.Fast, {
			GroupTransparency = pointAlpha(),
			Position = UDim2.fromScale((self.Value - minimum) / (maximum - minimum), 0.5),
		})
	end
	local owner = self
	local function update(x: number)
		local width = track.AbsoluteSize.X
		if width <= 0 then
			return
		end
		local value = snap(minimum + math.clamp((x - track.AbsolutePosition.X) / width, 0, 1) * (maximum - minimum))
		if value ~= component.Value then
			component:Set(value, true)
		end
	end
	component:Connect(hit.InputBegan, function(input: InputObject)
		if owner._sliderDrag or not owner._visible then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		if output:IsFocused() then
			output:ReleaseFocus()
		end
		owner:_CloseDropdown()
		owner._sliderDrag = { Owner = component, Input = input }
		component:SetDragging(true)
		update(input.Position.X)
	end)
	component:Connect(UserInputService.InputChanged, function(input: InputObject)
		local drag = owner._sliderDrag
		if
			drag
			and drag.Owner == component
			and (
				input == drag.Input
				or (
					drag.Input.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseMovement
				)
			)
		then
			update(input.Position.X)
		end
	end)
	component:Connect(UserInputService.InputEnded, function(input: InputObject)
		local drag = owner._sliderDrag
		if
			drag
			and drag.Owner == component
			and (
				input == drag.Input
				or (
					input.UserInputType == Enum.UserInputType.MouseButton1
					and drag.Input.UserInputType == Enum.UserInputType.MouseButton1
				)
			)
		then
			if input.UserInputType == Enum.UserInputType.Touch then
				update(input.Position.X)
			end
			owner._sliderDrag = nil
			component:SetDragging(false)
		end
	end)
	component:Connect(UserInputService.WindowFocusReleased, function()
		if owner._sliderDrag and owner._sliderDrag.Owner == component then
			owner:_CancelSlider()
		end
	end)
	component:Connect(hit.InputBegan, function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.Right then
			component:Set(
				component.Value
					+ (input.KeyCode == Enum.KeyCode.Right and 1 or -1) * (step or (maximum - minimum) / 100),
				true
			)
		end
	end)
	component.Resize = function()
		local size = self.Compact and Theme.Mobile or Theme.Sizes
		local y = math.max(Theme.Sizes.LabelHeight, size.SliderValueHeight)
			+ size.SliderFieldGap
			- (size.SliderHitHeight - Theme.Sizes.SliderTrackHeight) / 2
		row.Size = UDim2.new(1, 0, 0, y + size.SliderHitHeight)
		hit.Size = UDim2.new(1, 0, 0, size.SliderHitHeight)
		hit.Position = UDim2.fromOffset(0, y)
		output.Size = UDim2.fromOffset(size.SliderValueWidth, size.SliderValueHeight)
		local colorWidth = if component.Colorpicker and not component.Colorpicker._dead then 37 else 0
		output.Position = UDim2.new(1, 0, 0, 0)
		sliderLabel.Size = UDim2.new(
			1,
			-size.SliderValueWidth - colorWidth - 8 - (component.Tag and component.Tag.Size.X.Offset + 8 or 0),
			0,
			Theme.Sizes.LabelHeight
		)
	end
	local cancelEdit = false
	component:Connect(output.Focused, function()
		cancelEdit = false
		output.TextTruncate = Enum.TextTruncate.None
		output.Text = formatNumber(component.Value)
		output.CursorPosition = #output.Text + 1
		component:Tween(outputStroke, Theme.Motion.Fast, { Color = "Accent" })
	end)
	component:Connect(output.InputBegan, function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Escape then
			cancelEdit = true
			output:ReleaseFocus()
		end
	end)
	component:Connect(output.FocusLost, function(_enterPressed: boolean, input: InputObject?)
		if component._dead then
			return
		end
		output.TextTruncate = Enum.TextTruncate.AtEnd
		local cancelled = cancelEdit or (input and input.KeyCode == Enum.KeyCode.Escape)
		cancelEdit = false
		local parsed = tonumber(output.Text)
		if cancelled or #output.Text > 32 or not finite(parsed) then
			output.Text = formatValue(component.Value)
			component:Tween(outputStroke, Theme.Motion.Fast, {
				Color = cancelled and "DropdownBorder" or "Danger",
			})
			return
		end
		local before = component.Value
		component:Set(parsed :: number, false)
		output.Text = formatValue(component.Value)
		component:Tween(outputStroke, Theme.Motion.Fast, { Color = "DropdownBorder" })
		if component.Value ~= before then
			window:_ControlChanged(component)
			invoke(callback, component.Value)
		end
	end)
	component.Resize()
	component:Set(component.Value, false, true)
	self:_BindLocale(output, "Text", function()
		return if output:IsFocused() then formatNumber(component.Value) else formatValue(component.Value)
	end)
	self:_RegisterConfig(component, config, "slider")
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
			for _, child in self._components do
				if not child._dead and child.Row:IsDescendantOf(row) then
					child:Destroy()
				end
			end
			component:Destroy()
			error(picker, 0)
		end
		component.Colorpicker = picker
		picker.Row:FindFirstChild("Label").Visible = false
		picker.Row.AnchorPoint = Vector2.new(1, 0)
		picker.Resize = function()
			local size = self.Compact and Theme.Mobile or Theme.Sizes
			picker.Row.Size = UDim2.fromOffset(29, 22)
			picker.Row.Position = UDim2.new(
				1,
				-size.SliderValueWidth - 8,
				0,
				(math.max(Theme.Sizes.LabelHeight, size.SliderValueHeight) - 22) / 2
			)
		end
		picker.Resize()
		component.Resize()
	end
	self:_AttachTag(component, config)
	self:_Describe(component, config)
	return component
end
