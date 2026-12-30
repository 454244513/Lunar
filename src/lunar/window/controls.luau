--!nonstrict
function Library:_Connect(signal: any, callback: any): RBXScriptConnection
	local connection = signal:Connect(callback)
	table.insert(self._connections, connection)
	return connection
end
function Library:GetWindowBounds(): any
	if self._destroyed or self._destroying then
		return nil
	end
	return {
		Position = self.Window.AbsolutePosition,
		Size = self.Window.AbsoluteSize,
		Scale = self.Scale.Scale * self.WindowAnimationScale.Scale,
		Visible = self._visible == true and self.Gui.Enabled and self.WindowHost.Visible,
	}
end
function Library:GetThemeColors(): any
	return table.clone(self._palettes[self.ThemeName])
end
function Library:_TintSurface(instance: GuiObject, role: string)
	instance:SetAttribute("LunarSurface", role)
	instance.BackgroundTransparency = (self._surfaceTransparency[self.ThemeName] or SurfaceTransparency.Dark)[role]
end
function Library:SetTheme(name: string)
	local registered = findTheme(self._palettes, name)
	assert(registered, "Unknown theme: " .. tostring(name))
	name = registered
	if self._destroyed then
		return
	end
	self.ThemeName = name
	self.Gui:SetAttribute("LunarTheme", name)
	self:_PaintOverview()
	local function apply(instance: any)
		local role = instance:GetAttribute("LunarSurface")
		if role then
			instance.BackgroundTransparency = (self._surfaceTransparency[name] or SurfaceTransparency.Dark)[role]
		end
		local bindings = {}
		for property in ColorProperties do
			local token = instance:GetAttribute("Theme_" .. property)
			if token then
				bindings[property] = token
			end
		end
		if next(bindings) then
			local motion = self._motionGoals and self._motionGoals[instance]
			if motion then
				local goals = table.clone(motion.Goals)
				for property, token in bindings do
					goals[property] = token
				end
				self:_Animate(instance, motion.Duration, goals, motion.Completed)
			else
				for property, token in bindings do
					paint(instance, property, token)
				end
			end
		end
	end
	for _, component in self._components do
		for instance, tween in component._tweens do
			local bound = false
			for property in ColorProperties do
				if instance:GetAttribute("Theme_" .. property) then
					bound = true
					break
				end
			end
			if bound then
				tween:Cancel()
				tween:Destroy()
				component._tweens[instance] = nil
				local goals = component._tweenGoals[instance]
				if goals then
					for property, value in resolveGoals(instance, goals) do
						(instance :: any)[property] = value
					end
				end
			end
		end
	end
	for _, instance in self.Gui:GetDescendants() do
		apply(instance)
	end
	if self.ThemeDropdown and self.ThemeDropdown.Value ~= name then
		self.ThemeDropdown:Set(name, false)
	end
	if self.AccountThemeDropdown and self.AccountThemeDropdown.Value ~= name then
		self.AccountThemeDropdown:Set(name, false)
	end
	self:_ConfigurationChanged()
end
function Library:_ThemeOptions()
	local names = {}
	for name in self._palettes do
		table.insert(names, name)
	end
	table.sort(names)
	return names
end
function Library:RegisterTheme(name, colors, base)
	addTheme(self._palettes, self._surfaceTransparency, name, colors, base or DefaultTheme)
	for _, dropdown in pairs({ self.ThemeDropdown, self.AccountThemeDropdown }) do
		dropdown:Refresh(self:_ThemeOptions(), self.ThemeName)
	end
end
function Library:ChangeTheme(name)
	self:SetTheme(name)
end
function Library:_ClampCenter(center: Vector2): Vector2
	local rootSize = self.Root.AbsoluteSize
	local half = self.WindowHost.AbsoluteSize / 2
	local margin = Theme.Sizes.ViewportMargin
	return Vector2.new(
		math.clamp(
			center.X,
			math.min(half.X + margin, rootSize.X / 2),
			math.max(rootSize.X - half.X - margin, rootSize.X / 2)
		),
		math.clamp(
			center.Y,
			math.min(half.Y + margin, rootSize.Y / 2),
			math.max(rootSize.Y - half.Y - margin, rootSize.Y / 2)
		)
	)
end
function Library:SetVisible(visible: boolean, showLauncher: boolean?)
	if self._destroyed then
		return
	end
	self._drag = nil
	self._launcherDrag = nil
	self._launcherSuppressClick = false
	if not visible then
		self:_ClearFeedback()
		self:_FinishOverlayDrag()
		self:_CloseBindings()
		self:_CloseToggleOptions(true)
		self:_CloseAccountSettings(true)
		self:_CloseDropdown(true)
		self:_CancelSlider()
		self:_ClosePopup(false, true)
	end
	if self._destroyed or self._destroying then
		return
	end
	self.MobileLauncher.Visible = showLauncher == true and not visible
	local changed = self._visible ~= visible
	self._visible = visible
	if visible then
		self:_UpdateMouse()
	else
		self:_ReleaseMouse(true)
	end
	if not visible then
		self.PopoverLayer.Visible = false
		self.ModalLayer.Visible = false
	end
	if not changed then
		return
	end
	if visible then
		self.WindowHost.Visible = true
	elseif not self.WindowHost.Visible then
		self.Window.GroupTransparency = 1
		self.WindowShadow.GroupTransparency = 1
		self.WindowAnimationScale.Scale = 0.96
		return
	end
	self:_Animate(self.WindowAnimationScale, Theme.Motion.Window, { Scale = visible and 1 or 0.96 })
	self:_Animate(self.WindowShadow, Theme.Motion.Window, { GroupTransparency = visible and 0 or 1 })
	self:_Animate(self.Window, Theme.Motion.Window, {
		GroupTransparency = visible and 0 or 1,
	}, function()
		if not self._visible then
			self.WindowHost.Visible = false
		end
	end)
end
function Library:Toggle()
	self:SetVisible(not self._visible)
end
function Library:_ClampLauncher(position: Vector2): Vector2
	local viewport = self.Root.AbsoluteSize
	local size = self.MobileLauncher.AbsoluteSize
	local maxX = math.max(0, viewport.X - size.X)
	local maxY = math.max(0, viewport.Y - size.Y)
	local marginX = math.min(Theme.Sizes.ViewportMargin, maxX / 2)
	local marginY = math.min(Theme.Sizes.ViewportMargin, maxY / 2)
	return Vector2.new(math.clamp(position.X, marginX, maxX - marginX), math.clamp(position.Y, marginY, maxY - marginY))
end
function Library:_BindLauncher()
	local button = self.MobileLauncher
	local function matches(input: InputObject, drag: any): boolean
		return input == drag.Input
			or (
				drag.Input.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseMovement
			)
	end
	local function update(input: InputObject)
		local drag = self._launcherDrag
		if not drag then
			return
		end
		local delta = Vector2.new(input.Position.X, input.Position.Y) - drag.Origin
		if not drag.Moved and delta.Magnitude < 6 then
			return
		end
		drag.Moved = true
		self._launcherSuppressClick = true
		local position = self:_ClampLauncher(drag.Position + delta)
		drag.Target = position
	end
	self:_Connect(button.InputBegan, function(input: InputObject)
		if (self._launcherDrag and not self._launcherDrag.Released) or not button.Visible or self._destroyed then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		self._launcherSuppressClick = false
		local viewport = self.Root.AbsoluteSize
		local position = button.Position
		local origin = Vector2.new(
			position.X.Scale * viewport.X + position.X.Offset,
			position.Y.Scale * viewport.Y + position.Y.Offset
		)
		self._launcherDrag = {
			Input = input,
			Origin = Vector2.new(input.Position.X, input.Position.Y),
			Position = origin,
			Current = origin,
			Target = origin,
			Moved = false,
		}
	end)
	self:_Connect(UserInputService.InputChanged, function(input: InputObject)
		local drag = self._launcherDrag
		if drag and not drag.Released and matches(input, drag) then
			update(input)
		end
	end)
	self:_Connect(UserInputService.InputEnded, function(input: InputObject)
		local drag = self._launcherDrag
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
			drag.Released = true
		end
	end)
	self:_Connect(UserInputService.WindowFocusReleased, function()
		if self._launcherDrag then
			self._launcherSuppressClick = true
			self._launcherDrag = nil
		end
	end)
	self:_Connect(button.Activated, function()
		if button.Visible and not self._destroyed and not self._launcherSuppressClick then
			self:SetVisible(true)
		end
	end)
	self:_Connect(RunService.RenderStepped, function(delta: number)
		local drag = self._launcherDrag
		if not drag then
			return
		end
		if not drag.Moved then
			if drag.Released then
				self._launcherDrag = nil
			end
			return
		end
		drag.Current = drag.Current:Lerp(drag.Target, 1 - math.exp(-24 * math.min(delta, 0.1)))
		button.Position = UDim2.fromOffset(drag.Current.X, drag.Current.Y)
		if drag.Released and (drag.Current - drag.Target).Magnitude < 0.05 then
			button.Position = UDim2.fromOffset(drag.Target.X, drag.Target.Y)
			self._launcherDrag = nil
		end
	end)
end
function Library:_BindDrag(surface: GuiObject, headerOnly: boolean)
	self:_Connect(surface.InputBegan, function(input: InputObject)
		local kind = input.UserInputType
		if
			(self._drag and not self._drag.Released)
			or (kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch)
		then
			return
		end
		if not self._visible or self.ModalLayer.Visible then
			return
		end
		local point = Vector2.new(input.Position.X, input.Position.Y)
		local hostPos = self.WindowHost.AbsolutePosition
		local scale = self.Scale.Scale
		if headerOnly then
			local right = hostPos.X + self.WindowHost.AbsoluteSize.X
			if
				point.Y
				> hostPos.Y + (self.Compact and Theme.Mobile.HeaderHeight or Theme.Sizes.HeaderHeight) * scale
			then
				return
			end
			local padding = (self.Compact and Theme.Mobile or Theme.Sizes).ContentPaddingX
			local actionWidth = padding + 2 * Theme.Sizes.HeaderActionSize + Theme.Sizes.HeaderActionGap
			if point.X > right - actionWidth * scale then
				return
			end
		end
		self:_CloseToggleOptions(true)
		self:_CloseAccountSettings(true)
		self:_CloseDropdown()
		local position = self.WindowHost.Position
		local rootSize = self.Root.AbsoluteSize
		local center = Vector2.new(
			position.X.Scale * rootSize.X + position.X.Offset,
			position.Y.Scale * rootSize.Y + position.Y.Offset
		)
		self._drag = {
			input = input,
			origin = point,
			center = center,
			current = center,
			target = center,
			Released = false,
		}
	end)
	self:_Connect(surface.InputChanged, function(input: InputObject)
		local drag = self._drag
		if
			drag
			and not drag.Released
			and (input.UserInputType == Enum.UserInputType.MouseMovement or input == drag.input)
		then
			drag.target = self:_ClampCenter(drag.center + Vector2.new(input.Position.X, input.Position.Y) - drag.origin)
		end
	end)
end
function Library:_BindInteractions()
	self:_BindDrag(self.Window, true)
	self:_Connect(UserInputService.InputChanged, function(input: InputObject)
		local drag = self._drag
		if
			drag
			and not drag.Released
			and (
				input == drag.input
				or (
					drag.input.UserInputType == Enum.UserInputType.MouseButton1
					and input.UserInputType == Enum.UserInputType.MouseMovement
				)
			)
		then
			drag.target = self:_ClampCenter(drag.center + Vector2.new(input.Position.X, input.Position.Y) - drag.origin)
		end
	end)
	self:_Connect(UserInputService.InputEnded, function(input: InputObject)
		local drag = self._drag
		if
			drag
			and (
				input == drag.input
				or (
					input.UserInputType == Enum.UserInputType.MouseButton1
					and drag.input.UserInputType == Enum.UserInputType.MouseButton1
				)
			)
		then
			drag.Released = true
		end
	end)
	self:_Connect(UserInputService.WindowFocusReleased, function()
		self._drag = nil
	end)
	self:_Connect(RunService.RenderStepped, function(delta: number)
		local drag = self._drag
		if drag then
			if not drag.Started then
				if (drag.target - drag.center).Magnitude < 2 then
					if drag.Released then
						self._drag = nil
					end
					return
				end
				drag.Started = true
				self._moved = true
			end
			local nextPosition = drag.current:Lerp(drag.target, 1 - math.exp(-24 * math.min(delta, 0.1)))
			drag.current = nextPosition
			self.WindowHost.Position = UDim2.fromOffset(nextPosition.X, nextPosition.Y)
			if drag.Released and (nextPosition - drag.target).Magnitude < 0.05 then
				self.WindowHost.Position = UDim2.fromOffset(drag.target.X, drag.target.Y)
				self._drag = nil
			end
		end
	end)
	self:_Connect(UserInputService.InputBegan, function(input: InputObject, processed: boolean)
		if
			(self._hud and self._hud.menu and (self._hud.capture or input.KeyCode == Enum.KeyCode.Escape))
			or self._keyCaptureInput == input
			or processed
			or UserInputService:GetFocusedTextBox()
		then
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape and self._popup then
			self:_ClosePopup(true)
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape and self._toggleOptions and not self._openDropdown then
			self:_CloseToggleOptions()
			return
		end
		if input.KeyCode == Enum.KeyCode.Escape and self._settingsOpen and not self._openDropdown then
			self:_CloseAccountSettings()
			return
		end
		if input.KeyCode == Enum.KeyCode.Insert or input.KeyCode == Enum.KeyCode.Delete then
			self:Toggle()
		end
	end)
	self:_BindLauncher()
end
