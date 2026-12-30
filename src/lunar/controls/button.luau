--!nonstrict
function Library:_BindClickFeedback(component: any, button: TextButton)
	local flash = frame("ClickFeedback", button, UDim2.fromScale(1, 1))
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.ZIndex = 3
	corner(flash, Theme.Radius.Control)
	component:Connect(button.Activated, function()
		if component._dead or self._popup or not self._visible then
			return
		end
		flash.BackgroundTransparency = 0.78
		component:Tween(flash, 0.22, { BackgroundTransparency = 1 })
	end)
end
function Library:CreateButton(config: {
	icon: (number | string)?,
	description: string?,
	parent: Instance,
	text: string,
	callback: any,
}): any
	assert(type(config) == "table", "CreateButton expects a configuration table")
	local parent, text, callback = config.parent, config.text, config.callback
	assert(callback == nil or type(callback) == "function", "Callback must be a function")
	local icon = resolveIcon(config.icon)
	local row = self:_Row(parent, "ButtonRow", Theme.Sizes.ButtonHeight)
	local button = create("TextButton", {
		Name = "Button",
		Parent = row,
		Size = UDim2.fromScale(1, 1),
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 11 * Theme.Sizes.FontScale,
		TextColor3 = "Text",
		BackgroundColor3 = "Control",
		BorderSizePixel = 0,
		AutoButtonColor = false,
	})
	corner(button, Theme.Radius.Control)
	stroke(button, "Border")
	if icon then
		local caption = label(button, "Caption", text, 11, "Text", UDim2.new(1, -24, 1, 0), UDim2.fromOffset(12, 0))
		caption.TextXAlignment = Enum.TextXAlignment.Center
		button.Text = ""
		addIcon(caption, icon, "Text")
	end
	local component = self:_Component(row)
	component.Button = button
	self:_BindClickFeedback(component, button)
	component.Resize = function()
		row.Size = UDim2.new(1, 0, 0, self.Compact and Theme.Mobile.ButtonHeight or Theme.Sizes.ButtonHeight)
	end
	component.Resize()
	component:Connect(button.MouseEnter, function()
		component:Tween(button, Theme.Motion.Fast, { BackgroundColor3 = "Hover" })
	end)
	component:Connect(button.MouseLeave, function()
		component:Tween(button, Theme.Motion.Fast, { BackgroundColor3 = "Control" })
	end)
	component:Connect(button.Activated, function()
		if not self._popup then
			invoke(callback, nil)
		end
	end)
	self:_Describe(component, config)
	return component
end
