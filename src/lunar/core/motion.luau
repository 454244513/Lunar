--!nonstrict
function Library:_Animate(instance: Instance, duration: number, goals: { [string]: any }, completed: (() -> ())?)
	if self._destroyed or self._destroying then
		return
	end
	self._motionGoals = self._motionGoals or {}
	self._motionGoals[instance] = { Goals = goals, Duration = duration, Completed = completed }
	goals = resolveGoals(instance, goals)
	self._motionConnections = self._motionConnections or {}
	local connection = self._motionConnections[instance]
	if connection then
		connection:Disconnect()
		self._motionConnections[instance] = nil
	end
	local previous = self._visualTweens[instance]
	if previous then
		previous:Cancel()
		previous:Destroy()
	end
	if duration <= 0 or self:_ReducedMotion() then
		self._visualTweens[instance] = nil
		self._motionGoals[instance] = nil
		for property, value in goals do
			(instance :: any)[property] = value
		end
		if completed then
			completed()
		end
		return
	end
	local tween = TweenService:Create(
		instance,
		TweenInfo.new(duration, Theme.Motion.EasingStyle, Theme.Motion.EasingDirection),
		goals
	)
	self._visualTweens[instance] = tween
	self._motionConnections[instance] = tween.Completed:Connect(function(state)
		if self._visualTweens[instance] ~= tween then
			return
		end
		self._motionConnections[instance]:Disconnect()
		self._motionConnections[instance] = nil
		self._visualTweens[instance] = nil
		self._motionGoals[instance] = nil
		tween:Destroy()
		if state == Enum.PlaybackState.Completed and completed then
			completed()
		end
	end)
	tween:Play()
end
function Library:_CancelMotionTree(root: Instance, rootOnly: boolean?)
	local remove = {}
	for instance in self._visualTweens do
		if instance == root or (not rootOnly and instance:IsDescendantOf(root)) then
			table.insert(remove, instance)
		end
	end
	for _, instance in remove do
		if self._motionGoals then
			self._motionGoals[instance] = nil
		end
		local connection = self._motionConnections and self._motionConnections[instance]
		if connection then
			connection:Disconnect()
			self._motionConnections[instance] = nil
		end
		local tween = self._visualTweens[instance]
		tween:Cancel()
		tween:Destroy()
		self._visualTweens[instance] = nil
	end
end
function Library:_EnterPopover(host: CanvasGroup)
	local destination = host.Position
	host.Position = destination + UDim2.fromOffset(0, 4)
	host.GroupTransparency = 1
	self:_Animate(host, Theme.Motion.Enter, {
		Position = destination,
		GroupTransparency = 0,
	})
end
function Library:_FinishView(view: any)
	if view.Finished then
		return
	end
	view.Finished = true
	if self._closingViews then
		self._closingViews[view] = nil
	end
	self:_CancelMotionTree(view.Host)
	view.Host:Destroy()
	local backdrop = view.Dimmer or view.Dismiss
	self:_CancelMotionTree(backdrop)
	backdrop:Destroy()
	local active = if view.Dimmer then self._popup else self._openDropdown
	local closing = false
	for other in self._closingViews or {} do
		if other.Layer == view.Layer then
			closing = true
			break
		end
	end
	view.Layer.Visible = active ~= nil or closing
	if view.OnClosed and not self._destroyed and not self._destroying then
		view.OnClosed()
	end
end
function Library:_FinishClosingViews(layer: Instance?)
	local views = {}
	for view in self._closingViews or {} do
		if layer == nil or view.Layer == layer then
			table.insert(views, view)
		end
	end
	for _, view in views do
		self:_FinishView(view)
	end
end
function Library:_RetireView(view: any, instant: boolean?)
	if instant then
		self:_FinishView(view)
		return
	end
	self._closingViews = self._closingViews or {}
	self._closingViews[view] = true
	if view.Dimmer then
		self:_Animate(view.Dimmer, Theme.Motion.Exit, { BackgroundTransparency = 1 })
	end
	self:_Animate(
		view.Host,
		Theme.Motion.Exit,
		{ Position = view.Host.Position + UDim2.fromOffset(0, 6), GroupTransparency = 1 },
		function()
			self:_FinishView(view)
		end
	)
end
