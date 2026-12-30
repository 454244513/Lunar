--!nonstrict
local function mouseInside(surface, point)
	if not surface or not surface.Visible then
		return false
	end
	local origin, size = surface.AbsolutePosition, surface.AbsoluteSize
	return point.X >= origin.X and point.Y >= origin.Y and point.X < origin.X + size.X and point.Y < origin.Y + size.Y
end
function Library:_BindCameraDrag()
	self:_Connect(UserInputService.InputBegan, function(input, processed)
		if not self._mouseState or input.UserInputType ~= Enum.UserInputType.MouseButton2 then
			return
		end
		local point = input.Position
		self._cameraDrag = not processed
			and not self._popup
			and not mouseInside(self.WindowHost, point)
			and not mouseInside(self.SettingsPanel, point)
			and not mouseInside(self._toggleOptions and self._toggleOptions.OptionsPanel, point)
			and not mouseInside(self._openDropdown and self._openDropdown.Host, point)
	end)
	local function finish()
		if not self._cameraDrag then
			return
		end
		self._cameraDrag = nil
		self:_UpdateMouse()
	end
	self:_Connect(UserInputService.InputEnded, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			finish()
		end
	end)
	self:_Connect(UserInputService.WindowFocusReleased, finish)
end
function Library:_ReleaseMouse(hiding: boolean?)
	if self._mouseBinding then
		RunService:UnbindFromRenderStep(self._mouseBinding)
	end
	local saved = self._mouseState
	self._mouseBinding, self._mouseState, self._cameraDrag = nil, nil, nil
	if not saved then
		return
	end
	-- A free cursor still needs an icon after the menu disappears.
	if hiding and UserInputService.MouseBehavior == Enum.MouseBehavior.Default then
		UserInputService.MouseIconEnabled = true
	elseif UserInputService.MouseIconEnabled then
		UserInputService.MouseIconEnabled = saved.IconEnabled
	end
end
function Library:_UpdateMouse()
	if
		self._destroyed
		or self._destroying
		or not self._visible
		or not self.Gui
		or not self.Gui.Parent
		or self.Gui.Enabled == false
		or not UserInputService.MouseEnabled
	then
		self:_ReleaseMouse(false)
		return
	end
	if not self._mouseState then
		self._mouseState = { IconEnabled = UserInputService.MouseIconEnabled }
		self._mouseBinding = "LunarUI_Mouse_" .. tostring(self)
		RunService:BindToRenderStep(self._mouseBinding, Enum.RenderPriority.Last.Value + 1, function()
			self:_UpdateMouse()
		end)
	end
	if self._cameraDrag then
		return
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
end
local function window(instance: Instance): any
	local current: Instance? = instance
	while current do
		if windows[current] then
			return windows[current]
		end
		current = current.Parent
	end
	return nil
end
