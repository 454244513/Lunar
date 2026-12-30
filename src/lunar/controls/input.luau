--!nonstrict
function Library:CreateInput(config: {
	description: string?,
	flag: string?,
	persist: boolean?,
	parent: Instance,
	text: string,
	placeholder: string,
	default: string,
	maxLength: number?,
	callback: any,
}): any
	assert(type(config) == "table", "CreateInput expects a configuration table")
	local window = self
	local parent, text, placeholder, defaultValue, callback =
		config.parent, config.text, config.placeholder, config.default, config.callback
	local maxLength = if config.maxLength == nil then 1024 else config.maxLength
	assert(
		finite(maxLength) and maxLength % 1 == 0 and maxLength >= 1 and maxLength <= 65536,
		"Input maxLength must be an integer from 1 to 65536"
	)
	assert(type(defaultValue) == "string" and #defaultValue <= maxLength, "Input default exceeds maxLength")
	assert(callback == nil or type(callback) == "function", "Callback must be a function")
	local fieldY = Theme.Sizes.LabelHeight + Theme.Sizes.LabelGap
	local row = self:_Row(parent, "InputRow", fieldY + Theme.Sizes.InputHeight)
	label(row, "Label", text, 12, "Text", UDim2.new(1 - Theme.Sizes.InlineFieldWidth, -10, 1, 0))
	local clip = frame(
		"InputClip",
		row,
		UDim2.new(Theme.Sizes.InlineFieldWidth, 0, 0, Theme.Sizes.InputHeight),
		UDim2.fromScale(1, 0.5)
	)
	clip.AnchorPoint = Vector2.new(1, 0.5)
	clip.ClipsDescendants = true
	paint(clip, "BackgroundColor3", "Dropdown")
	clip.BackgroundTransparency = Theme.Transparency.Dropdown
	corner(clip, Theme.Radius.Control)
	local box = create("TextBox", {
		Name = "TextBox",
		Parent = clip,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = "Dropdown",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = defaultValue,
		PlaceholderText = placeholder,
		ClearTextOnFocus = false,
		MultiLine = false,
		TextWrapped = false,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ClipsDescendants = true,
		TextColor3 = "DropdownText",
		PlaceholderColor3 = "TextMuted",
		TextSize = 11 * Theme.Sizes.FontScale,
		Font = Enum.Font.GothamMedium,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	corner(box, Theme.Radius.Control)
	local border = stroke(clip, "DropdownBorder")
	create("UIPadding", {
		Parent = box,
		PaddingLeft = UDim.new(0, Theme.Sizes.ControlPaddingX),
		PaddingRight = UDim.new(0, Theme.Sizes.ControlPaddingX),
	})
	local component = self:_Component(row)
	component.TextBox = box
	component.InputClip = clip
	component.Value = defaultValue
	component.MaxLength = maxLength
	local committed = defaultValue
	function component:Set(value: string, notify: boolean?)
		assert(type(value) == "string" and #value <= maxLength, "Input value exceeds maxLength")
		if self._dead then
			return
		end
		self.Value = value
		box.Text = value
		committed = value
		row:SetAttribute("Value", value)
		if notify then
			window:_ControlChanged(component)
			invoke(callback, value)
		end
	end
	component:Connect(box:GetPropertyChangedSignal("Text"), function()
		if #box.Text > maxLength then
			box.Text = component.Value
			return
		end
		component.Value = box.Text
		row:SetAttribute("Value", box.Text)
	end)
	component:Connect(box.Focused, function()
		box.TextTruncate = Enum.TextTruncate.None
		component:Tween(border, Theme.Motion.Fast, {
			Color = "Accent",
		})
	end)
	component:Connect(box.FocusLost, function()
		box.TextTruncate = Enum.TextTruncate.AtEnd
		component:Tween(border, Theme.Motion.Fast, { Color = "DropdownBorder" })
		if component.Value ~= committed then
			committed = component.Value
			window:_ControlChanged(component)
			invoke(callback, committed)
		end
	end)
	component.Resize = function()
		local dimensions = self.Compact and Theme.Mobile or Theme.Sizes
		clip.Size = UDim2.new(Theme.Sizes.InlineFieldWidth, 0, 0, dimensions.InputHeight)
		clip.Position = UDim2.fromScale(1, 0.5)
		row.Size = UDim2.new(1, 0, 0, math.max(dimensions.InputHeight, dimensions.ToggleRowHeight))
	end
	component:Set(defaultValue, false)
	component.Resize()
	self:_RegisterConfig(component, config, "input")
	self:_Describe(component, config)
	return component
end
