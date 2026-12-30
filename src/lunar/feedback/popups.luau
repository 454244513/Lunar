--!nonstrict
function Library:_ClosePopup(notifyCancel: boolean, instant: boolean?, afterClose: any)
	local popup = self._popup
	if not popup then
		if instant then
			self:_FinishClosingViews(self.ModalLayer)
		end
		return
	end
	self._popup = nil
	for _, connection in popup.Connections do
		connection:Disconnect()
	end
	popup.Layer = self.ModalLayer
	popup.OnClosed = function()
		invoke(if notifyCancel then popup.Cancel else afterClose, nil)
	end
	self:_RetireView(popup, instant)
end
function Library:ShowPopup(config: {
	icon: (number | string)?,
	title: string,
	message: string,
	confirmCallback: any,
	cancelCallback: any,
}): any
	assert(type(config) == "table", "ShowPopup expects a configuration table")
	local title, message, confirmCallback, cancelCallback =
		config.title, config.message, config.confirmCallback, config.cancelCallback
	local icon = resolveIcon(config.icon)
	assert(not self._destroyed, "Window destroyed")
	assert(
		type(title) == "string" and type(message) == "string" and #title <= 256 and #message <= 2048,
		"Popup text too long"
	)
	assert(confirmCallback == nil or type(confirmCallback) == "function", "Confirm callback must be function")
	assert(cancelCallback == nil or type(cancelCallback) == "function", "Cancel callback must be function")
	self:_CloseToggleOptions(true)
	self:_CloseAccountSettings(true)
	self:_ClosePopup(false, true)
	if self._destroyed or self._destroying then
		return nil
	end
	self:_CloseDropdown(true)
	self:_CancelSlider()
	self._drag = nil
	local focused = UserInputService:GetFocusedTextBox()
	if focused then
		focused:ReleaseFocus()
	end
	local dimmer = create("TextButton", {
		Name = "Dimmer",
		Parent = self.ModalLayer,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(),
		BackgroundTransparency = 0.4,
		BorderSizePixel = 0,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 1,
		Modal = true,
	})
	local host = create("CanvasGroup", {
		Name = "DialogHost",
		Parent = self.ModalLayer,
		Size = UDim2.fromOffset(math.min(420, (self.Root.AbsoluteSize.X - 32) / self.Scale.Scale), 0),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	host.AutomaticSize = Enum.AutomaticSize.Y
	host.AnchorPoint = Vector2.new(0.5, 0.5)
	host.ZIndex = 2
	create("UIScale", { Parent = host, Scale = self.Scale.Scale })
	local dialog = create("TextButton", {
		Name = "ConfirmDialog",
		Parent = host,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BorderSizePixel = 0,
		Active = true,
	})
	paint(dialog, "BackgroundColor3", "Group")
	dialog.BackgroundTransparency = 0
	corner(dialog, 12)
	stroke(dialog, "DropdownBorder")
	create("UIPadding", {
		Parent = dialog,
		PaddingTop = UDim.new(0, 20),
		PaddingBottom = UDim.new(0, 20),
		PaddingLeft = UDim.new(0, 22),
		PaddingRight = UDim.new(0, 22),
	})
	list(dialog, 14)
	local heading = label(dialog, "Title", title, 15, "Text", UDim2.new(1, 0, 0, 0))
	addIcon(heading, icon, "Text")
	heading.AutomaticSize = Enum.AutomaticSize.Y
	heading.TextWrapped = true
	heading.TextTruncate = Enum.TextTruncate.None
	heading.LayoutOrder = 1
	local body = label(dialog, "Message", message, 12, "TextSecondary", UDim2.new(1, 0, 0, 0))
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.TextWrapped = true
	body.TextTruncate = Enum.TextTruncate.None
	body.LayoutOrder = 2
	local actions = frame("Actions", dialog, UDim2.new(1, 0, 0, 33))
	actions.LayoutOrder = 3
	local cancel = create("TextButton", {
		Name = "Cancel",
		Parent = actions,
		Size = UDim2.new(0.5, -5, 1, 0),
		Text = "Cancel",
		BackgroundColor3 = "Control",
		TextColor3 = "TextSecondary",
		BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium,
		TextSize = 12 * Theme.Sizes.FontScale,
	})
	local confirm = create("TextButton", {
		Name = "Confirm",
		Parent = actions,
		Position = UDim2.new(0.5, 5, 0, 0),
		Size = UDim2.new(0.5, -5, 1, 0),
		Text = "Confirm",
		BackgroundColor3 = "Accent",
		TextColor3 = "OnAccent",
		BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium,
		TextSize = 12 * Theme.Sizes.FontScale,
	})
	corner(cancel, 6)
	corner(confirm, 6)
	local connections = {}
	local popup = { Host = host, Dimmer = dimmer, Connections = connections, Cancel = cancelCallback }
	self._popup = popup
	self.ModalLayer.Visible = true
	dimmer.BackgroundTransparency = 1
	self:_Animate(dimmer, Theme.Motion.Enter, { BackgroundTransparency = 0.4 })
	host.Position = UDim2.new(0.5, 0, 0.5, 8)
	host.GroupTransparency = 1
	self:_Animate(host, Theme.Motion.Enter, {
		Position = UDim2.fromScale(0.5, 0.5),
		GroupTransparency = 0,
	})
	table.insert(
		connections,
		cancel.Activated:Connect(function()
			if self._popup == popup then
				self:_ClosePopup(true)
			end
		end)
	)
	table.insert(
		connections,
		dimmer.Activated:Connect(function()
			if self._popup == popup then
				self:_ClosePopup(true)
			end
		end)
	)
	table.insert(
		connections,
		confirm.Activated:Connect(function()
			if self._popup == popup then
				self:_ClosePopup(false, false, confirmCallback)
			end
		end)
	)
	return {
		Close = function()
			if self._popup == popup then
				self:_ClosePopup(false)
			end
		end,
	}
end
