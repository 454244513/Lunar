--!nonstrict
local supportsReducedMotion = GuiService and pcall(function()
	return GuiService.ReducedMotionEnabled
end)
function Library:_ReducedMotion(): boolean
	return supportsReducedMotion and GuiService.ReducedMotionEnabled == true or false
end

local FeedbackSkip = {
	DismissBindings = true,
	DismissArea = true,
	DismissOptions = true,
	DismissSettings = true,
	Dimmer = true,
	ConfirmDialog = true,
	HitArea = true,
}
function Library:_BindFeedback(target)
	if FeedbackSkip[target.Name] then
		return
	end
	local hovered, focused, pressed = false, false, false
	local edge, knobScale
	local function render(instant)
		if not edge then
			if not (hovered or focused or pressed) then
				return
			end
			edge = stroke(target, "Accent")
			edge.Name = "InteractionOutline"
			edge.Transparency = 1
			local knob = target:FindFirstChild("Knob")
			if knob then
				knobScale = create("UIScale", { Name = "InteractionScale", Parent = knob, Scale = 1 })
			end
		end
		local alpha = if pressed then 0.22 elseif focused then 0.34 elseif hovered then 0.63 else 1
		local duration = if instant then 0 elseif hovered or focused then Theme.Motion.Hover else Theme.Motion.Release
		self:_Animate(edge, duration, { Transparency = alpha })
		if knobScale then
			self:_Animate(knobScale, duration, { Scale = if pressed and not self:_ReducedMotion() then 0.88 else 1 })
		end
	end
	local function clear()
		hovered, focused, pressed = false, false, false
		render(true)
	end
	local function release()
		pressed = false
		render(false)
	end
	target.MouseEnter:Connect(function()
		if target.Interactable == false then
			return
		end
		hovered = true
		render(false)
	end)
	target.MouseLeave:Connect(function()
		hovered = false
		if self._feedbackPress and self._feedbackPress.target == target then
			self._feedbackPress = nil
		end
		release()
	end)
	local gain = if target:IsA("TextBox") then target.Focused else target.SelectionGained
	local lost = if target:IsA("TextBox") then target.FocusLost else target.SelectionLost
	if gain and lost then
		gain:Connect(function()
			focused = true
			render(false)
		end)
		lost:Connect(function()
			focused = false
			release()
		end)
	end
	target.InputBegan:Connect(function(input)
		if target.Interactable == false then
			return
		end
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		local previous = self._feedbackPress
		if previous then
			previous.release()
		end
		self._feedbackPress = { target = target, input = input, origin = input.Position, release = release }
		pressed = true
		render(true)
	end)
	target:GetPropertyChangedSignal("Interactable"):Connect(function()
		if target.Interactable == false then
			clear()
		end
	end)
	self._feedbackViews = self._feedbackViews or {}
	self._feedbackViews[target] = clear
	target.Destroying:Connect(function()
		self._feedbackViews[target] = nil
		if self._feedbackPress and self._feedbackPress.target == target then
			self._feedbackPress = nil
		end
		if edge then
			self:_CancelMotionTree(edge, true)
		end
		if knobScale then
			self:_CancelMotionTree(knobScale, true)
		end
	end)
end

function Library:_ClearFeedback()
	self._feedbackPress = nil
	for _, clear in self._feedbackViews or {} do
		clear()
	end
end

function Library:_BindFeedbackInput()
	self:_Connect(UserInputService.InputEnded, function(input)
		local press = self._feedbackPress
		if
			press
			and (
				input == press.input
				or (
					input.UserInputType == Enum.UserInputType.MouseButton1
					and press.input.UserInputType == Enum.UserInputType.MouseButton1
				)
			)
		then
			self._feedbackPress = nil
			press.release()
		end
	end)
	self:_Connect(UserInputService.InputChanged, function(input)
		local press = self._feedbackPress
		if
			press
			and input == press.input
			and input.UserInputType == Enum.UserInputType.Touch
			and press.origin
			and (input.Position - press.origin).Magnitude >= 7
		then
			self._feedbackPress = nil
			press.release()
		end
	end)
	self:_Connect(UserInputService.WindowFocusReleased, function()
		self:_ClearFeedback()
	end)
end
