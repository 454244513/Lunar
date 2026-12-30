--!nonstrict
local function invoke(callback: any, value: any, ...: any)
	if callback then
		task.spawn(callback, value, ...)
	end
end
local finite = __LunarPure.finite
function Library:_Component(row: Frame): any
	local owner = self
	local component: any = { Row = row, _dead = false, _connections = {}, _tweens = {}, _tweenGoals = {} }
	function component:Connect(signal: any, fn: any)
		local connection = signal:Connect(fn)
		table.insert(self._connections, connection)
		return connection
	end
	function component:Tween(instance: Instance, duration: number, goals: { [string]: any }, instant: boolean?)
		self._tweenGoals[instance] = goals
		goals = resolveGoals(instance, goals)
		local previous = self._tweens[instance]
		if previous then
			previous:Cancel()
			previous:Destroy()
		end
		self._tweens[instance] = nil
		if instant or owner:_ReducedMotion() then
			for key, value in goals do
				(instance :: any)[key] = value
			end
		else
			local tween = TweenService:Create(
				instance,
				TweenInfo.new(duration, Theme.Motion.EasingStyle, Theme.Motion.EasingDirection),
				goals
			)
			self._tweens[instance] = tween
			tween:Play()
		end
	end
	function component:Destroy()
		if self._dead then
			return
		end
		self._dead = true
		if self.Colorpicker then
			self.Colorpicker:Destroy()
		end
		if self.OptionsPanel then
			if owner._toggleOptions == self or owner._closingToggleOptions == self then
				owner:_CloseToggleOptions(true)
			end
			for _, child in owner._components do
				if not child._dead and child.Row:IsDescendantOf(self.OptionsPanel) then
					child:Destroy()
				end
			end
			owner:_CancelMotionTree(self.OptionsPanel)
			self.OptionsPanel:Destroy()
		end
		if owner._openDropdown and owner._openDropdown.Owner == self then
			owner:_CloseDropdown()
		end
		if owner._sliderDrag and owner._sliderDrag.Owner == self then
			owner:_CancelSlider()
		end
		for _, connection in self._connections do
			connection:Disconnect()
		end
		for _, tween in self._tweens do
			tween:Cancel()
			tween:Destroy()
		end
		table.clear(self._connections)
		table.clear(self._tweens)
		table.clear(self._tweenGoals)
		row:Destroy()
	end
	component:Connect(row.Destroying, function()
		component:Destroy()
	end)
	table.insert(self._components, component)
	return component
end
function Library:_Row(parent: Instance, name: string, height: number): Frame
	assert(not self._destroyed, "Window destroyed")
	assert(
		parent:IsA("GuiObject")
			and (
				parent:IsDescendantOf(self.Window)
				or (self.SettingsPanel and parent:IsDescendantOf(self.SettingsPanel))
				or (self.OptionsLayer and parent:IsDescendantOf(self.OptionsLayer))
				or (self._hud and self._hud.menu and parent:IsDescendantOf(self._hud.menu.layer))
			),
		"Control parent must belong to this window"
	)
	local row = frame(name, parent, UDim2.new(1, 0, 0, height))
	local order = parent:GetAttribute("NextLayoutOrder") or 0
	row.LayoutOrder = order
	parent:SetAttribute("NextLayoutOrder", order + 1)
	return row
end
function Library:CreateGroup(config: {
	icon: (number | string)?,
	parent: Instance,
	title: string,
}): Frame
	assert(type(config) == "table", "CreateGroup expects a configuration table")
	local parent, titleText = config.parent, config.title
	local icon = resolveIcon(config.icon)
	local group = self:_Row(parent, "Group", 0)
	group:SetAttribute("ConfigScope", titleText)
	group.AutomaticSize = Enum.AutomaticSize.Y
	paint(group, "BackgroundColor3", "Group")
	self:_TintSurface(group, "Group")
	corner(group, Theme.Radius.Group)
	stroke(group, "GroupBorder")
	list(group, 0)
	local dimensions = self.Compact and Theme.Mobile or Theme.Sizes
	local header = frame("Header", group, UDim2.new(1, 0, 0, dimensions.GroupHeaderHeight))
	header.LayoutOrder = 1
	local title = label(
		header,
		"Title",
		titleText,
		11,
		"Text",
		UDim2.new(1, -2 * dimensions.GroupPaddingX, 1, 0),
		UDim2.fromOffset(dimensions.GroupPaddingX, 0)
	)
	title.Font = Enum.Font.GothamMedium
	addIcon(title, icon, "Text")
	local body = frame("Body", group, UDim2.new(1, 0, 0, 0))
	body.LayoutOrder = 2
	body.AutomaticSize = Enum.AutomaticSize.Y
	local padding = create("UIPadding", {
		Parent = body,
		PaddingLeft = UDim.new(0, dimensions.GroupPaddingX),
		PaddingRight = UDim.new(0, dimensions.GroupPaddingX),
		PaddingTop = UDim.new(0, dimensions.GroupPaddingTop),
		PaddingBottom = UDim.new(0, dimensions.GroupPaddingBottom),
	})
	local bodyLayout = list(body, dimensions.ControlGap)
	table.insert(self._groups, { Frame = group, Header = header, Padding = padding, Layout = bodyLayout })
	return body
end
local function guiScale(instance: any): number
	local scale = 1
	while instance and instance:IsA("GuiObject") do
		for _, child in instance:GetChildren() do
			if child.ClassName == "UIScale" then
				scale *= child.Scale
			end
		end
		instance = instance.Parent
	end
	return math.max(scale, 0.001)
end
function Library:_AttachTag(component: any, config: any)
	local text = config.tag
	if text == nil then
		return
	end
	assert(type(text) == "string" and #text > 0 and #text <= 64, "Control tag must be a string from 1 to 64 bytes")
	local row = component.Row
	local caption = row:FindFirstChild("Label")
	assert(caption, "Control tag requires a title")
	local tag = label(row, "Tag", text, 9, "Danger", UDim2.fromOffset(0, 22))
	tag.TextTruncate = Enum.TextTruncate.None
	tag.TextXAlignment = Enum.TextXAlignment.Center
	tag.BackgroundTransparency = 0.9
	paint(tag, "BackgroundColor3", "Danger")
	corner(tag, 4)
	component.Tag = tag
	local resize = component.Resize
	local resizing = false
	component.Resize = function()
		if component._dead or resizing then
			return
		end
		resizing = true
		local scale = guiScale(tag)
		local width = math.ceil(tag.TextBounds.X / scale) + 20
		tag.Size = UDim2.fromOffset(width, 22)
		if resize then
			resize()
		end
		local size = caption.Size
		local available = math.max(0, caption.Parent.AbsoluteSize.X / scale * size.X.Scale + size.X.Offset)
		tag.AnchorPoint = Vector2.new(0, 0.5)
		tag.Position = UDim2.new(
			caption.Position.X.Scale,
			caption.Position.X.Offset + math.min(caption.TextBounds.X / scale, available) + 8,
			caption.Position.Y.Scale + size.Y.Scale / 2,
			caption.Position.Y.Offset + size.Y.Offset / 2
		)
		resizing = false
	end
	local function refresh()
		component.Resize()
	end
	component:Connect(tag:GetPropertyChangedSignal("TextBounds"), refresh)
	component:Connect(tag:GetPropertyChangedSignal("AbsoluteSize"), refresh)
	component:Connect(caption:GetPropertyChangedSignal("TextBounds"), refresh)
	component:Connect(caption:GetPropertyChangedSignal("AbsoluteSize"), refresh)
	component.Resize()
end
function Library:_Describe(component: any, config: any)
	local text = config.description
	if text == nil or text == "" then
		return
	end
	assert(type(text) == "string" and #text <= 2048, "Control description must be a string up to 2048 bytes")
	local row = component.Row
	row.AutomaticSize = Enum.AutomaticSize.Y
	local originalSize = row.Size
	local body = frame("ControlBody", row, originalSize)
	for _, child in row:GetChildren() do
		if child ~= body and child:IsA("GuiObject") then
			child.Parent = body
		end
	end
	local description = label(row, "Description", text, 10, "TextMuted", UDim2.new(1, 0, 0, 0))
	description.AutomaticSize = Enum.AutomaticSize.Y
	description.TextWrapped = true
	description.TextTruncate = Enum.TextTruncate.None
	component.Description = description
	local resize = component.Resize
	local resizing = false
	component.Resize = function()
		if component._dead or resizing then
			return
		end
		resizing = true
		if resize then
			resize()
		else
			row.Size = originalSize
		end
		local size = row.Size
		body.Size = UDim2.new(1, 0, size.Y.Scale, size.Y.Offset)
		description.Position = UDim2.new(0, 0, size.Y.Scale, size.Y.Offset + 3)
		resizing = false
	end
	component.Resize()
end
