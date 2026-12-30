--!nonstrict
function Library:SelectTab(tabName: string)
	assert(not self._destroyed, "Window destroyed")
	local selected = nil
	for _, tab in self._tabs do
		if tab.Name == tabName then
			selected = tab
			break
		end
	end
	assert(selected, "Unknown tab: " .. tabName)
	self:_ShowTab(selected)
end
function Library:_ShowTab(selected)
	self:_ClearFeedback()
	local tabName = if selected then selected.Name else nil
	local changed = self.ActiveTab ~= selected
	self:_CloseToggleOptions(true)
	self:_CloseDropdown()
	self:_CancelSlider()
	local focused = UserInputService:GetFocusedTextBox()
	if focused then
		focused:ReleaseFocus()
	end
	self.ContentScroll.Visible = false
	for _, tab in self._tabs do
		local active = tab == selected
		tab.Page.Visible = active
		tab.Fade.Visible = active
		self:_Animate(
			tab.Button,
			Theme.Motion.Fast,
			{ BackgroundColor3 = active and "TabSelected" or "TabHover", BackgroundTransparency = active and 0 or 1 }
		)
		self:_Animate(tab.Label, Theme.Motion.Fast, { TextColor3 = active and "Text" or "TextSecondary" })
		tab.Button:SetAttribute("Selected", active)
		tab.Marker.Visible = active
	end
	self.ActiveTab = selected
	local overview = self._overview
	overview.active = selected == nil
	overview.page.Visible = overview.active
	overview.button:SetAttribute("Selected", overview.active)
	paint(overview.button, "BackgroundColor3", if overview.active then "TabSelected" else "TabHover")
	overview.button.BackgroundTransparency = if overview.active then 0 else 1
	overview.marker.Visible = overview.active
	paint(overview.label, "TextColor3", if overview.active then "Text" else "TextSecondary")
	if overview.active then
		self:_RefreshOverview()
	end
	if selected then
		self:_BindLocale(self.HeaderTitle, "Text", tabName)
		self:_BindLocale(self.HeaderSubtitle, "Text", function()
			return self:_Translate(self.Title) .. " / " .. self:_Translate(tabName)
		end)
	else
		self:_OverviewTitle()
	end
	self.Gui:SetAttribute("ActiveTab", tabName)
	if changed and selected then
		selected.Fade.GroupTransparency = 1
		self:_Animate(selected.Fade, Theme.Motion.Enter, { GroupTransparency = 0 })
	end
end
