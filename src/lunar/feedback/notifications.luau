--!nonstrict
function Library:_InitAdvancedLayers()
	self.ToastHost = frame("ToastHost", self.ToastLayer, UDim2.new(0, 315, 1, -40), UDim2.new(1, -20, 0, 20))
	self.ToastHost.AnchorPoint = Vector2.new(1, 0)
	self.ToastScale = create("UIScale", { Parent = self.ToastHost, Scale = Theme.Sizes.UIScale })
	list(self.ToastHost, 10)
end
function Library:_ResizeAdvancedLayers()
	if self.ToastHost then
		self.ToastHost.Size =
			UDim2.new(0, math.min(315, math.max(1, (self.Root.AbsoluteSize.X - 40) / Theme.Sizes.UIScale)), 1, -40)
	end
	if self._popup then
		self._popup.Host.Size =
			UDim2.fromOffset(math.min(420, math.max(1, (self.Root.AbsoluteSize.X - 32) / self.Scale.Scale)), 0)
	end
end
function Library:Notify(config: { icon: (number | string)?, title: string?, message: string, duration: number? }): any
	assert(type(config) == "table", "Notify expects a configuration table")
	local title, message, duration = config.title, config.message, config.duration
	local icon = resolveIcon(config.icon)
	assert(not self._destroyed, "Window destroyed")
	assert(
		(title == nil or (type(title) == "string" and #title <= 256)) and type(message) == "string" and #message <= 2048,
		"Notification text too long"
	)
	local hasTitle = title ~= nil and string.find(title, "%S") ~= nil
	duration = duration or 4
	assert(finite(duration) and duration >= 0, "Duration must be finite and nonnegative")
	duration = math.clamp(duration, 0.2, 60)
	local count = 0
	local oldest = nil
	for item in self._toasts do
		count += 1
		if not oldest or item.Order < oldest.Order then
			oldest = item
		end
	end
	if count >= 4 and oldest then
		oldest:Destroy()
	end
	self._toastSerial += 1
	local padding = if hasTitle then 13 else 9
	local minimumHeight = if hasTitle then math.ceil(22 * Theme.Sizes.FontScale + 4 + padding * 2) else 22 + padding * 2
	local slot = frame("ToastSlot", self.ToastHost, UDim2.new(1, 0, 0, minimumHeight))
	slot.LayoutOrder = self._toastSerial
	local toast = create("CanvasGroup", {
		Name = "Toast",
		Parent = slot,
		Size = UDim2.new(1, 24, 0, minimumHeight + 24),
		Position = UDim2.fromOffset(4, -8),
		GroupTransparency = 1,
		BorderSizePixel = 0,
	})
	toast.BackgroundTransparency = 1
	local shadow = frame("ToastShadow", toast, UDim2.fromScale(1, 1), UDim2.fromOffset(0, 2))
	shadow.ZIndex = 1
	shadowLayers(shadow)
	local surface = frame("Surface", toast, UDim2.new(1, -24, 1, -24), UDim2.fromOffset(12, 12))
	paint(surface, "BackgroundColor3", "Popover")
	surface.BackgroundTransparency = 0.02
	surface.ZIndex = 2
	corner(surface, Theme.Radius.Window)
	stroke(surface, "WindowBorder")
	local copy = frame("Copy", toast, UDim2.new(1, -52, 0, 0), UDim2.fromOffset(26, 12))
	copy.ZIndex = 3
	copy.AutomaticSize = Enum.AutomaticSize.Y
	create("UIPadding", { Parent = copy, PaddingTop = UDim.new(0, padding), PaddingBottom = UDim.new(0, padding) })
	list(copy, 4)
	if hasTitle then
		local heading = label(copy, "Title", title :: string, 12, "Text", UDim2.new(1, 0, 0, 0))
		addIcon(heading, icon, "Text")
		heading.LayoutOrder = 1
		heading.AutomaticSize = Enum.AutomaticSize.Y
		heading.TextWrapped = true
		heading.TextTruncate = Enum.TextTruncate.None
	end
	local body = label(
		copy,
		"Message",
		message,
		if hasTitle then 10 else 11,
		if hasTitle then "TextSecondary" else "Text",
		if hasTitle then UDim2.new(1, 0, 0, 0) else UDim2.new(1, 0, 0, 22)
	)
	body.LayoutOrder = 2
	if not hasTitle then
		addIcon(body, icon, "Text")
	end
	body.AutomaticSize = if hasTitle then Enum.AutomaticSize.Y else Enum.AutomaticSize.None
	body.TextWrapped = hasTitle
	body.TextTruncate = if hasTitle then Enum.TextTruncate.None else Enum.TextTruncate.AtEnd
	local owner = self
	local item: any = {
		Order = self._toastSerial,
		Slot = slot,
		Frame = toast,
		_dead = false,
		_closing = false,
	}
	local enter = TweenService:Create(
		toast,
		TweenInfo.new(Theme.Motion.ToastEnter, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Position = UDim2.fromOffset(-12, -12), GroupTransparency = 0 }
	)
	local exit = TweenService:Create(
		toast,
		TweenInfo.new(Theme.Motion.ToastExit, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			GroupTransparency = 1,
		}
	)
	local collapse: Tween? = nil
	local connections = {}
	local timer: thread? = nil
	local function resize()
		if item._dead or item._closing then
			return
		end
		local scale = if owner.ToastScale then owner.ToastScale.Scale else Theme.Sizes.UIScale
		local height = math.max(minimumHeight, copy.AbsoluteSize.Y / scale)
		slot.Size = UDim2.new(1, 0, 0, height)
		toast.Size = UDim2.new(1, 24, 0, height + 24)
	end
	table.insert(connections, copy:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize))
	function item:Destroy()
		if self._dead then
			return
		end
		self._dead = true
		if timer then
			pcall(task.cancel, timer)
			timer = nil
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		enter:Cancel()
		exit:Cancel()
		enter:Destroy()
		exit:Destroy()
		if collapse then
			collapse:Cancel()
			collapse:Destroy()
		end
		slot:Destroy()
		owner._toasts[self] = nil
		if not next(owner._toasts) then
			owner.ToastLayer.Visible = false
		end
	end
	function item:Dismiss()
		if self._dead or self._closing then
			return
		end
		self._closing = true
		if timer then
			pcall(task.cancel, timer)
			timer = nil
		end
		enter:Cancel()
		exit:Play()
	end
	table.insert(
		connections,
		exit.Completed:Connect(function(state)
			if state == Enum.PlaybackState.Completed then
				local scale = if owner.ToastScale then owner.ToastScale.Scale else Theme.Sizes.UIScale
				local height = slot.AbsoluteSize.Y / scale
				slot.AutomaticSize = Enum.AutomaticSize.None
				slot.Size = UDim2.new(1, 0, 0, height)
				slot.ClipsDescendants = true
				toast.Visible = false
				collapse = TweenService:Create(
					slot,
					TweenInfo.new(Theme.Motion.ToastCollapse, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
					{ Size = UDim2.new(1, 0, 0, 0) }
				)
				table.insert(
					connections,
					collapse.Completed:Connect(function(collapseState)
						if collapseState == Enum.PlaybackState.Completed then
							item:Destroy()
						end
					end)
				)
				collapse:Play()
			end
		end)
	)
	self._toasts[item] = true
	self.ToastLayer.Visible = true
	enter:Play()
	timer = task.delay(duration + Theme.Motion.ToastEnter, function()
		timer = nil
		item:Dismiss()
	end)
	return item
end
