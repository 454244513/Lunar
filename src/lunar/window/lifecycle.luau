--!nonstrict
function Library:Destroy()
	if self._destroyed or self._destroying then
		return
	end
	self:_FinishOverlayDrag()
	self._destroying = true
	self:_CloseBindings()
	self:_ReleaseBindings()
	self._roster = nil
	self:_ReleaseMouse()
	for _, properties in self._localeBindings or {} do
		for _, binding in properties do
			if binding.Connection then
				binding.Connection:Disconnect()
			end
			if binding.Destroying then
				binding.Destroying:Disconnect()
			end
		end
	end
	self._localeBindings = nil
	windows[self.Gui] = nil
	local configuration = self.Configuration
	if configuration then
		if configuration.Timer then
			pcall(task.cancel, configuration.Timer)
			configuration.Timer = nil
		end
		if configuration.Ready and configuration.AutoSave and configuration.Dirty and not configuration.Suspended then
			local ok, issue = self:_AutoSaveConfiguration()
			if not ok then
				configuration.Error = issue
			end
		end
	end
	self:_CloseToggleOptions(true)
	self:_CloseAccountSettings(true)
	self:_CloseDropdown(true)
	self:_CancelSlider()
	self:_ClosePopup(false, true)
	self:_FinishClosingViews()
	local notices = {}
	for notice in self._toasts do
		table.insert(notices, notice)
	end
	for _, notice in notices do
		notice:Destroy()
	end
	for _, connection in self._motionConnections or {} do
		connection:Disconnect()
	end
	for instance, tween in self._visualTweens do
		tween:Cancel()
		tween:Destroy()
		self._visualTweens[instance] = nil
	end
	table.clear(self._motionConnections or {})
	table.clear(self._motionGoals or {})
	self._destroyed = true
	self._drag = nil
	self._launcherDrag = nil
	for _, component in self._components do
		component:Destroy()
	end
	table.clear(self._components)
	table.clear(self._groups)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._columns)
	table.clear(self._tabs)
	self.Gui:Destroy()
end
