--!nonstrict
local function keyName(value: any): string
	if typeof(value) == "EnumItem" and value.EnumType == Enum.KeyCode then
		value = value.Name
	end
	assert(type(value) == "string", "Keybind value must be a key name")
	if value == "None" then
		return value
	end
	local ok, key = pcall(function()
		return Enum.KeyCode[value]
	end)
	assert(
		ok and typeof(key) == "EnumItem" and key.EnumType == Enum.KeyCode and key ~= Enum.KeyCode.Unknown,
		"Unknown key name: " .. value
	)
	return value
end
local Overlays = {}
local copyValue = __LunarPure.copyValue
local sameValue = __LunarPure.sameValue

local function localText(win, en, zh)
	return win:_Translate(en, zh)
end

local function surface(parent, name, width, height, radius)
	local panel = create("CanvasGroup", {
		Name = name,
		Parent = parent,
		Size = UDim2.fromOffset(width, height),
		Position = UDim2.new(),
		BorderSizePixel = 0,
		GroupTransparency = 0,
	})
	panel.BackgroundTransparency = 0
	paint(panel, "BackgroundColor3", "Popover")
	corner(panel, radius or Theme.Radius.Group)
	stroke(panel, "DropdownBorder")
	return panel
end

local function action(parent, name, text, x, y, width, role)
	local button = create("TextButton", {
		Parent = parent,
		Name = name,
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 10 * Theme.Sizes.FontScale,
		TextColor3 = role or "Text",
		BackgroundColor3 = "Control",
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, 28),
		BorderSizePixel = 0,
		AutoButtonColor = false,
	})
	corner(button, Theme.Radius.Control)
	return button
end

local keyMetrics = game:GetService("TextService")
local keyRowHeight, keyGap = 46, 0
local overlayHeight = 34
local metricUnits = { FPS = "FPS", Ping = "ms" }
local metricSamples = { Date = "WWW,00,0000", Time = "00:00:00", FPS = "0000", Ping = "0000" }

local function keyWidth(text, size, font)
	local pixels = math.ceil(size * Theme.Sizes.FontScale)
	if not keyMetrics then
		return #text * pixels
	end
	return math.ceil(
		keyMetrics:GetTextSize(text, pixels, font or Enum.Font.GothamMedium, Vector2.new(1000000, 1000000)).X
	) + 2
end

local function keyValue(control)
	if control.BindKind == "toggle" then
		return "", 40
	end
	if control.BindKind == "dropdown" then
		local text = control.Trigger:FindFirstChild("SelectedText").Text:gsub("[%c]+", " ")
		return text, keyWidth(text, 9) + 28
	end
	local text = if control.BindKind == "slider" then control.ValueInput.Text else tostring(control.Value)
	text = text:gsub("[%c]+", " ")
	return text, math.max(12, keyWidth(text, 9))
end

local function drawBindingValue(row, control, text, width)
	local value = control.Value
	if control.BindKind == "toggle" then
		local track = frame("ToggleButton", row, UDim2.fromOffset(40, 22), UDim2.new(1, -48, 0.5, -11))
		track.BackgroundTransparency = 0
		paint(track, "BackgroundColor3", if value then "ToggleOn" else "ToggleOff")
		corner(track, 11)
		local knob = frame("Knob", track, UDim2.fromOffset(14, 14), UDim2.fromOffset(if value then 22 else 4, 4))
		knob.BackgroundTransparency = 0
		paint(knob, "BackgroundColor3", if value then "ToggleKnobOn" else "ToggleKnobOff")
		corner(knob, 7)
	elseif control.BindKind == "dropdown" then
		local trigger = frame("Trigger", row, UDim2.fromOffset(width, 24), UDim2.new(1, -width - 8, 0.5, -12))
		trigger.BackgroundTransparency = Theme.Transparency.Dropdown
		paint(trigger, "BackgroundColor3", "Dropdown")
		corner(trigger, Theme.Radius.Control)
		stroke(trigger, "DropdownBorder")
		local id = if not control.Multiple then value elseif #value == 1 then value[1] else nil
		label(
			trigger,
			"SelectedText",
			text,
			9,
			(id and control.OptionColors[id]) or "DropdownText",
			UDim2.new(1, -28, 1, 0),
			UDim2.fromOffset(7, 0)
		)
		for i, angle in { 45, -45 } do
			local arrow =
				frame("Arrow" .. i, trigger, UDim2.fromOffset(6, 1), UDim2.new(1, if i == 1 then -16 else -12, 0.5, 0))
			arrow.Rotation = angle
			arrow.BackgroundTransparency = 0
			paint(arrow, "BackgroundColor3", "TextMuted")
		end
	else
		local detail = label(
			row,
			"Value",
			text,
			9,
			"TextSecondary",
			UDim2.fromOffset(width, keyRowHeight),
			UDim2.new(1, -width - 8, 0, 0)
		)
		detail.TextXAlignment = Enum.TextXAlignment.Right
	end
end

local metricOrder = { "Date", "Time", "FPS", "Ping" }
local months = { "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec" }

local function sampleDataPing(h)
	local stat = h.pingStat
	if not stat or not stat.Parent then
		local network = game:GetService("Stats"):FindFirstChild("Network")
		local server = network and network:FindFirstChild("ServerStatsItem")
		stat = server and server:FindFirstChild("Data Ping")
		h.pingStat = stat
	end
	if stat then
		return stat:GetValue()
	end
	return nil
end

local function readDataPing(h)
	local ok, ms = pcall(sampleDataPing, h)
	if not ok or not finite(ms) or ms < 0 then
		h.pingStat = nil
		return "--"
	end
	return tostring(math.round(ms))
end

local function updateClock(win, h)
	local now = os.time()
	if h.second == now and h.clockLanguage == win.Language then
		return
	end
	h.second, h.clockLanguage = now, win.Language
	local t
	if DateTime then
		local stamp = DateTime.fromUnixTimestamp(now):ToLocalTime()
		t = {
			year = stamp.Year,
			month = stamp.Month,
			day = stamp.Day,
			hour = stamp.Hour,
			min = stamp.Minute,
			sec = stamp.Second,
		}
	else
		t = os.date("*t", now)
	end
	local chinese = baseLocale(win.Language) == "zh"
	h.date = if chinese
		then string.format("%04d,%02d,%02d", t.year, t.month, t.day)
		else string.format("%s,%02d,%04d", months[t.month], t.day, t.year)
	h.time = string.format("%02d:%02d:%02d", t.hour, t.min, t.sec)
end

local function bounds(win, panel)
	local size = win.Root.AbsoluteSize
	local w, height = panel.Size.X.Offset, panel.Size.Y.Offset
	local scale = math.min(Theme.Sizes.UIScale, math.max(1, size.X - 16) / w, math.max(1, size.Y - 16) / height)
	return scale, math.max(0, size.X - w * scale - 16), math.max(0, size.Y - height * scale - 16)
end

local function place(win, panel, visible)
	local h = win._hud
	local state = h.panels[panel]
	local scale, x, y = bounds(win, panel)
	local pos = h.positions[panel.Name]
	local px = if pos then x * pos.x elseif panel == h.bar then math.max(0, x - 8) else math.min(16, x)
	local py = if pos then y * pos.y elseif panel == h.bar then math.min(8, y) else y / 2
	panel.Position = UDim2.fromOffset(8 + px, 8 + py)
	if state.visible == visible then
		if not visible then
			state.zoom.Scale = scale
		elseif state.scale ~= scale then
			win:_Animate(state.zoom, Theme.Motion.Fast, { Scale = scale })
		end
		state.scale = scale
		return
	end
	state.visible, state.scale = visible, scale
	if visible then
		if not panel.Visible then
			panel.GroupTransparency = 1
			state.zoom.Scale = scale * 0.94
		end
		panel.Visible = true
	end
	win:_Animate(state.zoom, Theme.Motion.Enter, { Scale = if visible then scale else scale * 0.94 })
	win:_Animate(
		panel,
		if visible then Theme.Motion.Enter else Theme.Motion.Exit,
		{ GroupTransparency = if visible then 0 else 1 },
		function()
			if not state.visible then
				panel.Visible = false
			end
		end
	)
end

local function finishDrag(win)
	local h = win._hud
	local drag = h.drag
	if not drag then
		return
	end
	h.drag = nil
	win:_Animate(h.panels[drag.panel].dragOutline, Theme.Motion.Release, { Transparency = 1 })
	if drag.panel == h.keys and h.pendingSize then
		h.keys.Size, h.pendingSize = h.pendingSize, nil
		place(win, h.keys, true)
	end
	if drag.target then
		local _, x, y = bounds(win, drag.panel)
		drag.target = Vector2.new(math.clamp(drag.target.X, 0, x), math.clamp(drag.target.Y, 0, y))
		win:_Animate(
			drag.panel,
			Theme.Motion.Fast,
			{ Position = UDim2.fromOffset(8 + drag.target.X, 8 + drag.target.Y), GroupTransparency = 0 }
		)
		h.positions[drag.panel.Name] = { x = drag.target.X / math.max(1, x), y = drag.target.Y / math.max(1, y) }
		win:_ConfigurationChanged()
	end
end

local function draggable(win, panel, handle)
	local h = win._hud
	local zoom = create("UIScale", { Parent = panel, Scale = Theme.Sizes.UIScale })
	panel.Visible = false
	panel.ZIndex = Theme.Layers.Window + 1
	local outline = stroke(panel, "Accent")
	outline.Transparency = 1
	h.panels[panel] = { zoom = zoom, visible = false, scale = Theme.Sizes.UIScale, dragOutline = outline }
	win:_Connect(handle.InputBegan, function(input)
		if not win._visible or win._popup or h.menu or h.drag or not h.panels[panel].visible then
			return
		end
		local touch = input.UserInputType == Enum.UserInputType.Touch
		if not touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		-- Keep independent row transitions alive when the title starts moving.
		win:_CancelMotionTree(panel, true)
		win:_CancelMotionTree(zoom)
		panel.GroupTransparency = 0
		zoom.Scale = h.panels[panel].scale
		win:_Animate(outline, 0, { Transparency = 0.36 })
		h.drag = {
			panel = panel,
			input = input,
			touch = touch,
			start = input.Position,
			origin = Vector2.new(panel.Position.X.Offset - 8, panel.Position.Y.Offset - 8),
		}
	end)
end

function Library:_FinishOverlayDrag()
	if self._hud then
		finishDrag(self)
		self._hud.touch = nil
	end
end

local KeyDisplay = {
	LeftShift = "L Shift",
	RightShift = "R Shift",
	LeftControl = "L Ctrl",
	RightControl = "R Ctrl",
	LeftAlt = "L Alt",
	RightAlt = "R Alt",
	LeftMeta = "L Meta",
	RightMeta = "R Meta",
}

local function bindingRow(win, control, active, top)
	local h = win._hud
	local name = win:_Translate(control.BindName):gsub("[%c]+", " ")
	local key = KeyDisplay[active.key] or active.key
	local mode = if active.binding.hold then localText(win, "Hold", "按住") else localText(win, "Toggle", "切换")
	local text, valueWidth = keyValue(control)
	local keySize = math.clamp(keyWidth(key, 11, Enum.Font.GothamBold), 48, 110)
	local nameWidth = keyWidth(name, 11)
	local available = math.max(120, math.floor((win.Root.AbsoluteSize.X - 16) / Theme.Sizes.UIScale) - 48 - keySize)
	local minimum = if control.BindKind == "dropdown" then 60 else 40
	valueWidth = math.min(valueWidth, math.max(minimum, available - math.min(nameWidth, math.floor(available / 2))))
	nameWidth = math.min(nameWidth, available - valueWidth)
	local width = math.max(290, nameWidth + keySize + valueWidth + 48)
	local old = h.entries[control]
	if
		old
		and old.active == active
		and old.name == name
		and old.text == text
		and old.width == width
		and old.mode == mode
	then
		if old.top ~= top then
			old.top = top
			win:_Animate(old.row, Theme.Motion.Enter, { Position = UDim2.fromOffset(0, top), GroupTransparency = 0 })
		end
		return old.row
	end
	if old then
		win:_CancelMotionTree(old.row)
		old.row:Destroy()
	end
	local row = create("CanvasGroup", {
		Name = "Binding",
		Parent = h.keys,
		Size = UDim2.fromOffset(width, keyRowHeight),
		Position = UDim2.fromOffset(0, top),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
	local divider = frame("Divider", row, UDim2.new(1, -16, 0, 1), UDim2.fromOffset(8, 0))
	paint(divider, "BackgroundColor3", "Border")
	divider.BackgroundTransparency = 0.35
	local chip = frame("KeyCap", row, UDim2.fromOffset(keySize + 12, 28), UDim2.fromOffset(10, 9))
	chip.BackgroundTransparency = 0
	paint(chip, "BackgroundColor3", "Control")
	corner(chip, 5)
	stroke(chip, if active.binding.hold then "Accent" else "DropdownBorder").Transparency = 0.22
	local keyLabel = label(chip, "Key", key, 11, "Text", UDim2.new(1, -8, 1, 0), UDim2.fromOffset(4, 0))
	keyLabel.TextXAlignment = Enum.TextXAlignment.Center
	keyLabel.Font = Enum.Font.GothamBold
	label(
		row,
		"Name",
		name,
		11,
		"Text",
		UDim2.new(1, -keySize - valueWidth - 42, 0, 21),
		UDim2.fromOffset(keySize + 32, 4)
	)
	label(
		row,
		"Mode",
		mode,
		10,
		if active.binding.hold then "Accent" else "TextSecondary",
		UDim2.new(1, -keySize - valueWidth - 42, 0, 18),
		UDim2.fromOffset(keySize + 32, 24)
	)
	drawBindingValue(row, control, text, valueWidth)
	h.entries[control] = { row = row, active = active, name = name, text = text, width = width, top = top, mode = mode }
	row.GroupTransparency = 1
	win:_Animate(row, Theme.Motion.Enter, { GroupTransparency = 0 })
	return row
end

function Overlays.renderKeys(win)
	local h = win._hud
	if not h or win._destroying or win._destroyed then
		return
	end
	if h.drag and h.drag.panel == h.keys then
		finishDrag(win)
	end
	local shown = table.find(h.windows, "Keybind") ~= nil
	local width, height = h.titleWidth, overlayHeight
	local live = {}
	table.clear(h.rows)
	for _, control in h.controls do
		local active = control.RunningBind
		if not shown or not active or not active.binding.show or control._dead then
			continue
		end
		live[control] = true
		local row = bindingRow(win, control, active, height + keyGap)
		table.insert(h.rows, row)
		width = math.max(width, h.entries[control].width)
		height += keyRowHeight + keyGap
	end
	for control, entry in h.entries do
		if live[control] then
			continue
		end
		h.entries[control] = nil
		local row = entry.row
		win:_Animate(row, Theme.Motion.Exit, { GroupTransparency = 1 }, function()
			row:Destroy()
		end)
	end
	-- Keep outgoing rows inside the CanvasGroup until their fade finishes.
	h.keyCaption.Text = localText(win, "Keybind", "快捷键")
	h.keyCount.Text = tostring(#h.rows)
	h.keyEmpty.Visible = #h.rows == 0
	if #h.rows == 0 then
		h.keyEmpty.Text = localText(win, "No active bindings", "暂无运行中的绑键")
		height += 28
	end
	local target = UDim2.fromOffset(width, height)
	h.pendingSize = nil
	h.layoutVersion += 1
	local previous = h.keys.Size
	for _, row in h.rows do
		row.Size = UDim2.fromOffset(width, keyRowHeight)
	end
	h.keys.Size = UDim2.fromOffset(math.max(width, previous.X.Offset), math.max(height, previous.Y.Offset))
	place(win, h.keys, shown)
	if win:_ReducedMotion() then
		h.keys.Size = target
		place(win, h.keys, shown)
	elseif previous.X.Offset > width or previous.Y.Offset > height then
		local version = h.layoutVersion
		task.delay(Theme.Motion.Enter, function()
			if win._destroyed or win._destroying or version ~= h.layoutVersion then
				return
			end
			if h.drag and h.drag.panel == h.keys then
				h.pendingSize = target
				return
			end
			h.keys.Size = target
			place(win, h.keys, shown)
		end)
	end
end

function Overlays.watermark(win, dt)
	local h = win._hud
	if dt then
		if not finite(dt) or dt <= 0 then
			return
		end
		h.frames += 1
		h.elapsed += dt
		if h.elapsed < 1 - 1e-7 then
			return
		end
		h.fps = math.round(h.frames / h.elapsed)
		h.frames, h.elapsed, h.ping = 0, 0, nil
	end
	if win._overview and win._overview.active and win._visible and win.Gui.Enabled then
		h.ping = h.ping or readDataPing(h)
		win:_RefreshOverview()
	end
	if dt and not h.panels[h.bar].visible then
		return
	end
	local texts = {}
	for _, id in h.metrics do
		if id == "Date" or id == "Time" then
			updateClock(win, h)
			texts[id] = if id == "Date" then h.date else h.time
		elseif id == "FPS" then
			texts[id] = tostring(h.fps or "--")
		elseif id == "Ping" then
			h.ping = h.ping or readDataPing(h)
			texts[id] = h.ping
		end
	end
	for id, segment in h.segments do
		segment.Visible = texts[id] ~= nil
		if h.units[id] then
			h.units[id].Visible = segment.Visible
		end
		if texts[id] and segment.Text ~= texts[id] then
			segment.Text = texts[id]
		end
	end
	local cursor = h.brand.Position.X.Offset + h.brand.Size.X.Offset
	for index, id in ipairs(h.metrics) do
		local width = h.metricWidths[id]
		local divider = h.dividers[index]
		divider.Visible = true
		divider.Position = UDim2.fromOffset(cursor + 5, (overlayHeight - 12) / 2)
		local segment = h.segments[id]
		segment.Size = UDim2.fromOffset(width, overlayHeight)
		segment.Position = UDim2.fromOffset(cursor + 10, 0)
		cursor += 10 + width
		local unit = h.units[id]
		if unit then
			unit.Position = UDim2.fromOffset(cursor + 4, 0)
			cursor += 4 + unit.Size.X.Offset
		end
	end
	for index = #h.metrics + 1, #h.dividers do
		h.dividers[index].Visible = false
	end
	local width = cursor + 6
	if width ~= h.bar.Size.X.Offset then
		h.bar.Size = UDim2.fromOffset(width, overlayHeight)
		if not h.drag or h.drag.panel ~= h.bar then
			place(win, h.bar, true)
		end
	end
end

function Overlays.refresh(win)
	local h = win._hud
	if not h or win._destroying or win._destroyed then
		return
	end
	finishDrag(win)
	local show = #h.metrics > 0 and table.find(h.windows, "Watermark") ~= nil
	if show then
		Overlays.watermark(win)
	elseif not (win._overview and win._overview.active and win._visible and win.Gui.Enabled) then
		h.frames, h.elapsed, h.fps, h.ping = 0, 0, nil, nil
	end
	place(win, h.bar, show)
	Overlays.renderKeys(win)
end

local function discard(win, menu)
	if not menu then
		return
	end
	local h = win._hud
	if h.closing == menu then
		h.closing = nil
	end
	win:_CancelMotionTree(menu.layer)
	for _, editor in { menu.editor, menu.visibility } do
		local i = table.find(win._components, editor)
		if i then
			table.remove(win._components, i)
		end
		editor:Destroy()
	end
	menu.layer:Destroy()
end

function Overlays.close(win, replacing, instant)
	local h = win._hud
	if not h then
		return
	end
	discard(win, h.closing)
	local menu = h.menu
	if not menu then
		return
	end
	h.menu, h.capture = nil, nil
	if win._openDropdown and win._openDropdown.Owner == menu.editor then
		win:_CloseDropdown(true)
	end
	if instant or win._destroying or not menu.host then
		discard(win, menu)
		return
	end
	h.closing = menu
	menu.layer.ZIndex = Theme.Layers.Popover - 2
	menu.layer.Interactable = false
	if not replacing then
		win:_Animate(menu.zoom, Theme.Motion.Exit, { Scale = menu.scale * 0.95 })
	end
	win:_Animate(menu.host, Theme.Motion.Fast, { GroupTransparency = 1 }, function()
		if h.closing == menu then
			discard(win, menu)
		end
	end)
end

local function changed(win, control)
	if control.ConfigKey then
		win:_ConfigurationChanged()
	end
	Overlays.refresh(win)
end

local function release(win, control, key)
	local active = control.BindActive
	if not active or (key and active.key ~= key) then
		return
	end
	control.BindActive, control.RunningBind = nil, nil
	if not control._dead and sameValue(active.value, control.Value) then
		if not sameValue(active.previous, control.Value) then
			control:Set(copyValue(active.previous), true)
		end
	end
	Overlays.renderKeys(win)
end

local function updateBinding(win, control, b)
	if control.RunningBind and control.RunningBind.binding == b then
		release(win, control, nil)
		control.RunningBind = nil
	end
	changed(win, control)
end

function Overlays.open(win, control, index, _all, _point)
	local h = win._hud
	if win._destroyed or control._dead or not win._visible or win._popup then
		return
	end
	local previous = h.menu
	win:_CancelSlider()
	local anchor, anchorSize = control.Row.AbsolutePosition - win.Root.AbsolutePosition, control.Row.AbsoluteSize
	Overlays.close(win, previous ~= nil)
	win:_CloseDropdown(true)
	local layer = frame("BindingLayer", win.Root, UDim2.fromScale(1, 1))
	layer.ZIndex = Theme.Layers.Popover - 1
	layer:SetAttribute("ConfigExcluded", true)
	layer:SetAttribute("LocaleExcluded", true)
	local menu = { layer = layer, control = control, anchor = anchor, index = index }
	h.menu = menu
	local dismiss = action(layer, "DismissBindings", "", 0, 0, 1)
	dismiss.Size = UDim2.fromScale(1, 1)
	dismiss.BackgroundTransparency = 1
	dismiss.Activated:Connect(function()
		if h.menu == menu then
			Overlays.close(win)
		end
	end)
	local b = control.Binds[index]
	local options = {}
	local function entry(name, title, fn, role)
		table.insert(options, { name, title, fn, role })
	end
	for j, item in control.Binds do
		entry("Binding" .. j, (if item.key == "" then localText(win, "Unbound", "未绑定") else item.key), function()
			Overlays.open(win, control, j)
		end, if j == index then "Accent" else "Text")
	end
	entry("AddBinding", localText(win, "Add binding", "添加新按键"), function()
		local target = if control.BindKind == "toggle" then not control.Value else copyValue(control.Value)
		table.insert(control.Binds, { key = "", hold = false, value = target, show = true })
		changed(win, control)
		Overlays.open(win, control, #control.Binds)
	end, "Accent")
	local size, margin = win.Root.AbsoluteSize, Theme.Sizes.ViewportMargin
	local height = math.min(6, #options) * 32 + 38
	local scale =
		math.min(win.Scale.Scale, math.max(1, size.X - margin * 2) / 420, math.max(1, size.Y - margin * 2) / 236)
	local widthPx, heightPx, gap = 420 * scale, 236 * scale, Theme.Sizes.PopoverGap
	local x = anchor.X
	if x + widthPx > size.X - margin then
		x = anchor.X + anchorSize.X - widthPx
	end
	local y = anchor.Y + anchorSize.Y + gap
	if y + heightPx > size.Y - margin then
		y = anchor.Y - heightPx - gap
	end
	x = math.clamp(x, margin, math.max(margin, size.X - widthPx - margin))
	y = math.clamp(y, margin, math.max(margin, size.Y - heightPx - margin))
	local host = create("CanvasGroup", {
		Name = "BindingHost",
		Parent = layer,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(420, 236),
		Position = UDim2.fromOffset(x, y),
		GroupTransparency = if previous then 0 else 1,
	})
	menu.host, menu.scale, menu.height = host, scale, height
	host.ZIndex = 2
	menu.zoom = create("UIScale", { Parent = host, Scale = if previous then scale else scale * 0.95 })
	if not previous then
		win:_Animate(menu.zoom, Theme.Motion.Enter, { Scale = scale })
		win:_Animate(host, Theme.Motion.Enter, { GroupTransparency = 0 })
	end
	local first = surface(host, "BindingList", 166, if previous then previous.height else height)
	if previous and previous.height ~= height then
		win:_Animate(first, Theme.Motion.Fast, { Size = UDim2.fromOffset(166, height) })
	end
	first.Active = true
	local listTitle = label(
		first,
		"Heading",
		localText(win, "Bindings", "按键绑定"),
		10,
		"Text",
		UDim2.new(1, -24, 0, 26),
		UDim2.fromOffset(12, 3)
	)
	listTitle.Font = Enum.Font.GothamBold
	local scroll = create("ScrollingFrame", {
		Name = "Entries",
		Parent = first,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 31),
		Size = UDim2.new(1, -16, 1, -38),
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = "Border",
		CanvasSize = UDim2.fromOffset(0, #options * 32),
	})
	for j, item in options do
		local button = action(scroll, item[1], item[2], 0, (j - 1) * 32, 148, item[4])
		button.TextTruncate = Enum.TextTruncate.AtEnd
		button.AutoButtonColor = false
		if j == index then
			paint(button, "BackgroundColor3", "TabSelected")
			stroke(button, "Accent").Transparency = 0.65
		end
		button.Activated:Connect(function()
			if h.menu == menu then
				item[3]()
			end
		end)
	end
	if not b then
		return
	end
	local second = surface(host, "BindingDetail", 246, 226)
	second.Position = UDim2.fromOffset(if previous and previous.index == index then 174 else 160, 0)
	second.GroupTransparency = 1
	win:_Animate(second, Theme.Motion.Enter, { GroupTransparency = 0, Position = UDim2.fromOffset(174, 0) })
	second.Active = true
	local function caption(en, zh, y)
		label(second, en, localText(win, en, zh), 12, "Text", UDim2.fromOffset(86, 28), UDim2.fromOffset(12, y))
	end
	caption("Key", "按键", 8)
	local unbound = localText(win, "Unbound", "未绑定")
	local key = action(
		second,
		"Capture",
		if b.key == "" then unbound else b.key,
		104,
		8,
		130,
		if b.key == "" then "TextMuted" else "Text"
	)
	local keyBorder = stroke(key, "DropdownBorder")
	local keyHelp = label(
		second,
		"CaptureHelp",
		localText(win, "Esc clears", "Esc 清空"),
		10,
		"TextSecondary",
		UDim2.fromOffset(130, 18),
		UDim2.fromOffset(104, 36)
	)
	keyHelp.Visible = false
	key.TextTruncate = Enum.TextTruncate.AtEnd
	key.Activated:Connect(function()
		if h.menu ~= menu then
			return
		end
		h.capture = { binding = b, button = key, border = keyBorder, help = keyHelp, unbound = unbound }
		keyHelp.Visible = true
		paint(keyBorder, "Color", "Accent")
		key.Text = localText(win, "Press key", "请按键")
		win:_Animate(key, Theme.Motion.Fast, { BackgroundColor3 = "Accent", TextColor3 = "OnAccent" })
	end)
	caption("Mode", "模式", 58)
	for j, title in { localText(win, "Toggle", "切换"), localText(win, "Hold", "按住") } do
		local hold = j == 2
		local button = action(
			second,
			"Mode" .. j,
			title,
			104 + (j - 1) * 66,
			58,
			64,
			if hold == b.hold then "Accent" else "TextSecondary"
		)
		button.TextSize = 19
		if hold == b.hold then
			paint(button, "BackgroundColor3", "TabSelected")
			stroke(button, "Accent").Transparency = 0.55
		end
		button.Activated:Connect(function()
			if h.menu ~= menu then
				return
			end
			b.hold = hold
			updateBinding(win, control, b)
			Overlays.open(win, control, index)
		end)
	end
	local slot = frame("Value", second, UDim2.fromOffset(222, 62), UDim2.fromOffset(12, 88))
	local cfg = {
		parent = slot,
		text = localText(win, "Target value", "目标值"),
		default = copyValue(b.value),
		persist = false,
		callback = function(value)
			if h.menu ~= menu then
				return
			end
			b.value = copyValue(value)
			updateBinding(win, control, b)
		end,
	}
	if control.BindKind == "toggle" then
		menu.editor = win:CreateToggle(cfg)
	elseif control.BindKind == "dropdown" then
		cfg.options, cfg.multiple, cfg.optionColors = control.Options, control.Multiple, control.OptionColors
		menu.editor = win:CreateDropdown(cfg)
	elseif control.BindKind == "slider" then
		cfg.min, cfg.max, cfg.step = control.Minimum, control.Maximum, control.Step
		cfg.suffix, cfg.valueLabels = control.BindSuffix, control.BindLabels
		menu.editor = win:CreateSlider(cfg)
	else
		cfg.maxLength, cfg.placeholder = control.MaxLength, ""
		menu.editor = win:CreateInput(cfg)
	end
	local visibility = frame("Visibility", second, UDim2.fromOffset(222, 44), UDim2.fromOffset(12, 143))
	menu.visibility = win:CreateToggle({
		parent = visibility,
		text = localText(win, "Visible", "可视"),
		default = b.show,
		persist = false,
		callback = function(value)
			if h.menu ~= menu then
				return
			end
			b.show = value
			changed(win, control)
		end,
	})
	action(second, "DeleteBinding", localText(win, "Delete", "删除"), 12, 188, 222, "Danger").Activated:Connect(
		function()
			if h.menu ~= menu then
				return
			end
			if control.RunningBind and control.RunningBind.binding == b then
				release(win, control, nil)
				control.RunningBind = nil
			end
			table.remove(control.Binds, index)
			changed(win, control)
			Overlays.open(win, control, 0)
		end
	)
end

local function exportBinds(control)
	if not control.Binds or #control.Binds == 0 then
		return nil
	end
	local result = {}
	for _, b in control.Binds do
		table.insert(result, { key = b.key, hold = b.hold, show = b.show, value = copyValue(b.value) })
	end
	return result
end

local function restoreBinds(win, control, entries)
	if not control.Binds then
		return
	end
	control.RunningBind, control.BindActive = nil, nil
	control.Binds = {}
	if type(entries) ~= "table" then
		return
	end
	for _, b in ipairs(entries) do
		if type(b) ~= "table" or type(b.key) ~= "string" or type(b.show) ~= "boolean" or type(b.hold) ~= "boolean" then
			continue
		end
		if b.key ~= "" and (b.key == "Escape" or b.key == "None" or not pcall(keyName, b.key)) then
			continue
		end
		if control.BindKind == "dropdown" and not control.Multiple and type(b.value) ~= "string" then
			continue
		end
		if win:_ValidateConfigValue(control, b.value) then
			table.insert(control.Binds, { key = b.key, hold = b.hold, show = b.show, value = copyValue(b.value) })
		end
	end
end

function Overlays.attach(win, control, config, kind)
	local h = win._hud
	if not h or not table.find({ "toggle", "dropdown", "slider", "input" }, kind) then
		return
	end
	control.Binds, control.BindName, control.BindKind = {}, config.text, kind
	control.BindDefault = copyValue(control.Value)
	control.BindSuffix, control.BindLabels = config.suffix, config.valueLabels
	table.insert(h.controls, control)
	local set = control.Set
	control.Set = function(self, ...)
		set(self, ...)
		local active = self.RunningBind
		if active and not sameValue(self.Value, active.value) then
			self.RunningBind, self.BindActive = nil, nil
			Overlays.renderKeys(win)
		end
	end
	control:Connect(control.Row.InputBegan, function(input)
		if not win._visible or win._popup or h.menu or win._destroyed then
			return
		end
		local point = Vector2.new(input.Position.X, input.Position.Y) - win.Root.AbsolutePosition
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			Overlays.open(win, control, 0, false, point)
		elseif input.UserInputType == Enum.UserInputType.Touch then
			local touch = { input = input, start = input.Position }
			h.touch = touch
			task.delay(0.48, function()
				if h.touch ~= touch or control._dead or win._destroyed or not win._visible then
					return
				end
				h.touch = nil
				Overlays.open(win, control, 0, false, point)
			end)
		end
	end)
	local destroy = control.Destroy
	control.Destroy = function(self)
		if self._dead then
			return
		end
		destroy(self)
		if win._destroying or win._destroyed then
			return
		end
		if h.menu and h.menu.control == control then
			Overlays.close(win)
		end
		local pos = table.find(h.controls, control)
		if pos then
			table.remove(h.controls, pos)
		end
		Overlays.refresh(win)
	end
	if kind == "dropdown" then
		local refresh = control.Refresh
		control.Refresh = function(self, options, value)
			refresh(self, options, value)
			if h.menu and h.menu.control == self then
				Overlays.close(win)
			end
			self.BindActive, self.RunningBind = nil, nil
			self.BindDefault = copyValue(self.Value)
			for _, b in self.Binds do
				if self.Multiple then
					local selected = {}
					for _, id in self.Options do
						if table.find(b.value, id) then
							table.insert(selected, id)
						end
					end
					b.value = selected
				elseif not table.find(self.Options, b.value) then
					b.value = self.Value
				end
			end
			Overlays.refresh(win)
		end
	end
end

local function dispatch(win, input, processed)
	local h = win._hud
	if win._destroying or win._destroyed then
		return
	end
	local code = input.KeyCode
	if not code or code == Enum.KeyCode.Unknown or not code.Name then
		return
	end
	if h.capture then
		local capture = h.capture
		h.capture = nil
		win._keyCaptureInput = input
		capture.binding.key = if code == Enum.KeyCode.Escape then "" else code.Name
		capture.button.Text = if capture.binding.key == "" then capture.unbound else code.Name
		capture.help.Visible = false
		paint(capture.border, "Color", "DropdownBorder")
		win:_Animate(
			capture.button,
			Theme.Motion.Release,
			{ BackgroundColor3 = "Control", TextColor3 = if capture.binding.key == "" then "TextMuted" else "Text" }
		)
		updateBinding(win, h.menu.control, capture.binding)
		return
	end
	if processed or win._keyCaptureInput == input or win._popup or UserInputService:GetFocusedTextBox() then
		return
	end
	if h.menu and code == Enum.KeyCode.Escape then
		Overlays.close(win)
		return
	end
	if h.down[code.Name] then
		return
	end
	local dirty = false
	for _, control in table.clone(h.controls) do
		if control._dead then
			continue
		end
		for _, b in control.Binds do
			if b.key ~= code.Name then
				continue
			end
			h.down[code.Name] = true
			release(win, control, nil)
			local current, target = copyValue(control.Value), copyValue(b.value)
			local active = control.RunningBind
			if active and active.binding == b then
				control.RunningBind = nil
				target = active.previous
			else
				-- A restored toggle may already equal its saved target on the first press.
				if not b.hold and sameValue(current, target) then
					if control.BindKind == "toggle" then
						target = not current
					elseif control.BindKind == "dropdown" and not control.Multiple then
						target = if control.Options[1] == current
							then control.Options[2] or current
							else control.Options[1]
					else
						target = copyValue(control.BindDefault)
					end
				end
				local running = { binding = b, key = b.key, previous = current, value = target }
				control.RunningBind = running
				if b.hold then
					control.BindActive = running
				end
			end
			if not sameValue(current, target) then
				control:Set(target, true)
			end
			dirty = true
			break
		end
	end
	if dirty then
		Overlays.renderKeys(win)
	end
end

function Library:_CloseBindings()
	Overlays.close(self, false, true)
end

function Library:_ReleaseBindings()
	local h = self._hud
	if not h then
		return
	end
	self._keyCaptureInput = nil
	table.clear(h.down)
	for _, control in table.clone(h.controls) do
		release(self, control, nil)
	end
end

function Library:_InitOverlays()
	local h = {
		controls = {},
		rows = {},
		windows = {},
		metrics = table.clone(metricOrder),
		down = {},
		frames = 0,
		elapsed = 0,
	}
	self._hud = h
	h.bar = surface(self.Root, "Watermark", 1, overlayHeight, 10)
	h.bar.BackgroundTransparency = 0.08
	h.panels, h.positions = {}, {}
	h.bar:SetAttribute("LocaleExcluded", true)
	h.brand = frame(
		"Brand",
		h.bar,
		UDim2.fromOffset(keyWidth("Lunar", 10, Enum.Font.GothamBold) + 32, overlayHeight),
		UDim2.fromOffset(8, 0)
	)
	create("ImageLabel", {
		Name = "LunarMark",
		Parent = h.brand,
		Size = UDim2.fromOffset(26, 26),
		Position = UDim2.new(0, 0, 0.5, -13),
		BackgroundTransparency = 1,
		Image = LunarLogo,
		ScaleType = Enum.ScaleType.Fit,
	})
	local brandText = label(h.brand, "Caption", "Lunar", 10, "Text", UDim2.new(1, -26, 1, 0), UDim2.fromOffset(26, 0))
	brandText.Font = Enum.Font.GothamBold
	h.segments, h.dividers, h.units, h.metricWidths = {}, {}, {}, {}
	for _, id in metricOrder do
		local segment = label(h.bar, "Metric_" .. id, "", 11, "Text", UDim2.fromOffset(1, overlayHeight))
		segment.TextXAlignment = Enum.TextXAlignment.Right
		segment.TextTruncate = Enum.TextTruncate.AtEnd
		segment.Visible = false
		segment.Font = Enum.Font.GothamBold
		h.segments[id] = segment
		h.metricWidths[id] = keyWidth(metricSamples[id], 11, Enum.Font.GothamBold) + 3
		if metricUnits[id] then
			local unit = metricUnits[id]
			h.units[id] = label(
				h.bar,
				"Unit_" .. id,
				unit,
				10,
				"TextSecondary",
				UDim2.fromOffset(keyWidth(unit, 10), overlayHeight)
			)
			h.units[id].Visible = false
		end
	end
	for index = 1, #metricOrder do
		local divider = frame("Divider" .. index, h.bar, UDim2.fromOffset(1, 12))
		divider.BackgroundTransparency = 0
		paint(divider, "BackgroundColor3", "Border")
		divider.Visible = false
		h.dividers[index] = divider
	end
	h.titleWidth = 216
	h.keys = surface(self.Root, "Keybind", h.titleWidth, overlayHeight, 10)
	h.keys.BackgroundTransparency = 0.1
	h.keys:SetAttribute("LocaleExcluded", true)
	h.entries, h.layoutVersion = {}, 0
	h.title = frame("Title", h.keys, UDim2.new(1, 0, 0, overlayHeight))
	h.title.Active = true
	local keyboard = frame("Keyboard", h.title, UDim2.fromOffset(18, 12), UDim2.new(0, 11, 0.5, -6))
	corner(keyboard, 3)
	stroke(keyboard, "Accent")
	for index = 1, 3 do
		local key = frame("Key", keyboard, UDim2.fromOffset(2, 2), UDim2.fromOffset(index * 4 - 1, 3))
		paint(key, "BackgroundColor3", "Accent")
		key.BackgroundTransparency = 0
	end
	local space = frame("Space", keyboard, UDim2.fromOffset(10, 2), UDim2.fromOffset(4, 7))
	paint(space, "BackgroundColor3", "Accent")
	space.BackgroundTransparency = 0
	h.keyCaption = label(h.title, "Caption", "Keybind", 10, "Text", UDim2.new(1, -84, 1, 0), UDim2.fromOffset(36, 0))
	h.keyCaption.Font = Enum.Font.GothamBold
	h.keyCount =
		label(h.title, "Count", "0", 9, "TextSecondary", UDim2.fromOffset(28, overlayHeight), UDim2.new(1, -37, 0, 0))
	h.keyCount.TextXAlignment = Enum.TextXAlignment.Right
	h.keyEmpty =
		label(h.keys, "Empty", "", 9, "TextSecondary", UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, overlayHeight))
	draggable(self, h.bar, h.bar)
	draggable(self, h.keys, h.title)
	self:_Connect(self.Root:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:_FinishOverlayDrag()
		Overlays.close(self)
		place(self, h.bar, h.panels[h.bar].visible)
		Overlays.renderKeys(self)
	end)
	self:_Connect(UserInputService.InputChanged, function(input)
		if h.touch and h.touch.input == input and (input.Position - h.touch.start).Magnitude > 9 then
			h.touch = nil
		end
		local d = h.drag
		if
			not d or not (if d.touch then input == d.input else input.UserInputType == Enum.UserInputType.MouseMovement)
		then
			return
		end
		local _, x, y = bounds(self, d.panel)
		local delta = input.Position - d.start
		d.target = Vector2.new(math.clamp(d.origin.X + delta.X, 0, x), math.clamp(d.origin.Y + delta.Y, 0, y))
	end)
	Overlays.refresh(self)
	self:_Connect(RunService.RenderStepped, function(dt)
		local drag = h.drag
		if drag and drag.target then
			local panel = drag.panel
			local current = Vector2.new(panel.Position.X.Offset - 8, panel.Position.Y.Offset - 8)
			local nextPoint = current:Lerp(drag.target, 1 - math.exp(-32 * dt))
			panel.Position = UDim2.fromOffset(8 + nextPoint.X, 8 + nextPoint.Y)
		end
		if
			not h.panels[h.bar].visible
			and not (self._overview and self._overview.active and self._visible and self.Gui.Enabled)
		then
			h.frames, h.elapsed = 0, 0
			return
		end
		Overlays.watermark(self, dt)
	end)
	self:_Connect(UserInputService.InputBegan, function(input, processed)
		dispatch(self, input, processed)
	end)
	self:_Connect(UserInputService.InputEnded, function(input)
		-- Suppress the capture event only until release, even if the host reuses the same InputObject.
		local captured = self._keyCaptureInput
		if captured and (captured == input or captured.KeyCode == input.KeyCode) then
			self._keyCaptureInput = nil
		end
		if h.touch and h.touch.input == input then
			h.touch = nil
		end
		if
			h.drag
			and (input == h.drag.input or (not h.drag.touch and input.UserInputType == Enum.UserInputType.MouseButton1))
		then
			finishDrag(self)
		end
		local key = input.KeyCode and input.KeyCode.Name
		if not key or not h.down[key] then
			return
		end
		h.down[key] = nil
		for _, control in table.clone(h.controls) do
			release(self, control, key)
		end
	end)
	self:_Connect(UserInputService.WindowFocusReleased, function()
		self:_FinishOverlayDrag()
		Overlays.close(self)
		self:_ReleaseBindings()
	end)
end

function Overlays.load(win, data)
	local h = win._hud
	if not h then
		return
	end
	local function selection(ids, fallback)
		if type(ids) ~= "table" then
			return fallback
		end
		local result = {}
		for _, id in fallback do
			if table.find(ids, id) then
				table.insert(result, id)
			end
		end
		return result
	end
	if type(data) ~= "table" then
		data = {}
	end
	h.drag, h.positions = nil, {}
	if type(data.positions) == "table" then
		for _, name in { "Watermark", "Keybind" } do
			local pos = data.positions[name]
			if type(pos) == "table" and finite(pos.x) and finite(pos.y) then
				h.positions[name] = { x = math.clamp(pos.x, 0, 1), y = math.clamp(pos.y, 0, 1) }
			end
		end
	end
	h.windows = selection(data.windows or {}, { "Watermark", "Keybind" })
	h.metrics = selection(data.metrics, table.clone(metricOrder))
	if h.switch then
		h.switch:Set(h.windows, false)
		h.fields:Set(h.metrics, false)
	end
	Overlays.refresh(win)
end

function Overlays.settings(win, body, caption)
	local h = win._hud
	if not h then
		return
	end
	h.switch = win:CreateDropdown({
		parent = body,
		text = "Overlays",
		options = { "Watermark", "Keybind" },
		multiple = true,
		default = h.windows,
		persist = false,
		callback = function(values)
			h.windows = values
			Overlays.refresh(win)
			win:_ConfigurationChanged()
		end,
		subOptions = function(parent)
			parent:SetAttribute("LocaleExcluded", true)
			h.fields = win:CreateDropdown({
				parent = parent,
				text = "Watermark fields",
				options = table.clone(metricOrder),
				multiple = true,
				default = h.metrics,
				persist = false,
				callback = function(values)
					h.metrics = values
					Overlays.refresh(win)
					win:_ConfigurationChanged()
				end,
			})
			caption(h.fields, "Watermark fields", "Watermark 内容")
		end,
	})
	caption(h.switch, "Overlays", "悬浮窗口")
	h.switch.OptionsHeight = 114
	local title = h.switch.OptionsPanel:FindFirstChild("Surface"):FindFirstChild("Title")
	win:_SettingsText(title, "Text", "Watermark", "Watermark")
	win.OptionsLayer.ZIndex = Theme.Layers.Settings + 1
end
