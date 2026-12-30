--!nonstrict
local Theme = {
	Colors = table.freeze({
		Background = Color3.fromRGB(20, 23, 29),
		Sidebar = Color3.fromRGB(25, 29, 37),
		TabHover = Color3.fromRGB(34, 40, 52),
		TabSelected = Color3.fromRGB(38, 55, 84),
		Group = Color3.fromRGB(32, 37, 46),
		Control = Color3.fromRGB(42, 48, 59),
		Hover = Color3.fromRGB(52, 61, 75),
		Popover = Color3.fromRGB(37, 43, 53),
		Accent = Color3.fromRGB(117, 167, 255),
		Text = Color3.fromRGB(243, 245, 250),
		TextSecondary = Color3.fromRGB(171, 181, 197),
		TextMuted = Color3.fromRGB(146, 159, 179),
		Border = Color3.fromRGB(52, 60, 73),
		Stroke = Color3.fromRGB(61, 70, 85),
		WindowBorder = Color3.fromRGB(69, 78, 93),
		GroupBorder = Color3.fromRGB(45, 53, 66),
		Dropdown = Color3.fromRGB(40, 47, 59),
		DropdownBorder = Color3.fromRGB(68, 78, 94),
		DropdownText = Color3.fromRGB(226, 232, 242),
		SliderTrack = Color3.fromRGB(69, 79, 97),
		ToggleOff = Color3.fromRGB(57, 67, 83),
		ToggleOn = Color3.fromRGB(54, 113, 229),
		ToggleKnobOff = Color3.fromRGB(165, 176, 195),
		ToggleKnobOn = Color3.fromRGB(255, 255, 255),
		Success = Color3.fromRGB(123, 214, 178),
		Danger = Color3.fromRGB(245, 139, 154),
		HeaderAction = Color3.fromRGB(37, 43, 53),
		HeaderActionHover = Color3.fromRGB(52, 61, 75),
		HeaderActionBorder = Color3.fromRGB(52, 60, 73),
		DestroyActionHover = Color3.fromRGB(69, 41, 50),
		CheckerDark = Color3.fromRGB(52, 60, 73),
		CheckerLight = Color3.fromRGB(101, 113, 134),
		OnAccent = Color3.fromRGB(20, 23, 29),
		OverviewStart = Color3.fromRGB(38, 55, 82),
		OverviewEnd = Color3.fromRGB(32, 37, 46),
	}),
	Transparency = table.freeze({
		Control = 0,
		Dropdown = 0,
		Container = 1,
		Selected = 0.88,
	}),
	Radius = table.freeze({ Window = 16, Group = 12, Control = 8, Dropdown = 8, Option = 8 }),
	Sizes = table.freeze({
		BaseWidth = 1000,
		BaseHeight = 720,
		UIScale = 0.68,
		FontScale = 1.8,
		SidebarWidth = 260,
		HeaderHeight = 72,
		HeaderActionSize = 30,
		HeaderActionGap = 6,
		ContentPaddingX = 18,
		ContentPaddingTop = 16,
		ContentPaddingBottom = 24,
		ColumnGap = 14,
		GroupGap = 14,
		GroupHeaderHeight = 42,
		GroupPaddingX = 18,
		GroupPaddingTop = 8,
		GroupPaddingBottom = 10,
		ControlGap = 6,
		ControlPaddingX = 10,
		LabelHeight = 24,
		LabelGap = 8,
		ButtonHeight = 38,
		ColorRowHeight = 36,
		TabHeight = 46,
		ToggleRowHeight = 44,
		ToggleWidth = 42,
		ToggleHeight = 23,
		ToggleKnobSize = 15,
		ToggleOptionsHeight = 400,
		ColorButtonWidth = 29,
		ColorButtonHeight = 22,
		ColorToggleGap = 10,
		SliderTrackHeight = 8,
		SliderHitHeight = 30,
		SliderFieldGap = 4,
		SliderValueWidth = 64,
		SliderValueHeight = 26,
		SliderValueGap = 10,
		InlineFieldWidth = 0.48,
		SliderDragPointSize = 14,
		DropdownHeight = 34,
		DropdownVisibleOptions = 5,
		DropdownScrollBar = 2,
		InputHeight = 34,
		LauncherSize = 42,
		PopoverGap = 6,
		ViewportMargin = 10,
	}),
	Mobile = table.freeze({
		Breakpoint = 768,
		SidebarWidth = 140,
		HeaderHeight = 60,
		ContentPaddingX = 13,
		ContentPaddingTop = 15,
		ContentPaddingBottom = 24,
		ColumnGap = 16,
		GroupGap = 16,
		GroupHeaderHeight = 43,
		GroupPaddingX = 16,
		GroupPaddingTop = 12,
		GroupPaddingBottom = 12,
		ControlGap = 12,
		ButtonHeight = 36,
		ToggleRowHeight = 40,
		ColorRowHeight = 40,
		SliderHitHeight = 32,
		SliderFieldGap = 4,
		SliderValueWidth = 64,
		SliderValueHeight = 26,
		SliderValueGap = 10,
		TabHeight = 42,
		ToggleWidth = 32,
		ToggleHeight = 18,
		ToggleKnobSize = 12,
		DropdownHeight = 36,
		InputHeight = 36,
		WindowMarginX = 12,
		WindowReservedHeight = 104,
		MaxLogicalHeight = 740,
	}),
	Motion = table.freeze({
		Hover = 0.14,
		Release = 0.18,
		Fast = 0.12,
		Enter = 0.16,
		Exit = 0.14,
		Window = 0.2,
		ToastEnter = 0.28,
		ToastExit = 0.22,
		ToastCollapse = 0.16,
		SliderFollow = 0.085,
		EasingStyle = Enum.EasingStyle.Quad,
		EasingDirection = Enum.EasingDirection.Out,
	}),
	Layers = table.freeze({ Window = 10, Settings = 40, Options = 40, Popover = 50, Modal = 70, Toast = 90 }),
}
table.freeze(Theme)
local windows = setmetatable({}, { __mode = "k" })
local DefaultTheme = "Dark"
local LunarLogo = "rbxassetid://72715500995356"
local Palettes: { [string]: { [string]: Color3 } } = {
	Dark = Theme.Colors,
	Light = table.freeze({
		Background = Color3.fromRGB(244, 246, 249),
		Sidebar = Color3.fromRGB(250, 251, 253),
		TabHover = Color3.fromRGB(238, 241, 246),
		TabSelected = Color3.fromRGB(228, 237, 255),
		Group = Color3.fromRGB(255, 255, 255),
		Control = Color3.fromRGB(238, 241, 246),
		Hover = Color3.fromRGB(228, 233, 242),
		Popover = Color3.fromRGB(255, 255, 255),
		Accent = Color3.fromRGB(36, 95, 209),
		Text = Color3.fromRGB(25, 33, 48),
		TextSecondary = Color3.fromRGB(85, 97, 117),
		TextMuted = Color3.fromRGB(100, 112, 135),
		Border = Color3.fromRGB(220, 226, 235),
		Stroke = Color3.fromRGB(203, 212, 225),
		WindowBorder = Color3.fromRGB(198, 207, 222),
		GroupBorder = Color3.fromRGB(220, 226, 235),
		Dropdown = Color3.fromRGB(238, 241, 246),
		DropdownBorder = Color3.fromRGB(198, 207, 222),
		DropdownText = Color3.fromRGB(39, 52, 73),
		SliderTrack = Color3.fromRGB(189, 200, 218),
		ToggleOff = Color3.fromRGB(188, 199, 217),
		ToggleOn = Color3.fromRGB(40, 100, 217),
		ToggleKnobOff = Color3.fromRGB(86, 100, 123),
		ToggleKnobOn = Color3.fromRGB(255, 255, 255),
		Success = Color3.fromRGB(22, 118, 79),
		Danger = Color3.fromRGB(183, 40, 66),
		HeaderAction = Color3.fromRGB(238, 241, 246),
		HeaderActionHover = Color3.fromRGB(228, 233, 242),
		HeaderActionBorder = Color3.fromRGB(220, 226, 235),
		DestroyActionHover = Color3.fromRGB(252, 228, 233),
		CheckerDark = Color3.fromRGB(199, 208, 222),
		CheckerLight = Color3.fromRGB(236, 240, 246),
		OnAccent = Color3.fromRGB(255, 255, 255),
		OverviewStart = Color3.fromRGB(224, 236, 255),
		OverviewEnd = Color3.fromRGB(246, 249, 255),
	}),
}
local SurfaceTransparency = {
	Dark = { Window = 0.13, Sidebar = 0.3, Navigation = 0.2, Group = 0.21 },
	Light = { Window = 0.09, Sidebar = 0.28, Navigation = 0.13, Group = 0.14 },
}
local buildPalette = __LunarPure.buildPalette

Palettes.Cobalt = buildPalette(Palettes.Dark, {
	Accent = Color3.fromRGB(100, 164, 255),
	Background = Color3.fromRGB(18, 27, 44),
	Sidebar = Color3.fromRGB(22, 34, 55),
	Group = Color3.fromRGB(29, 44, 70),
})
Palettes.Ember = buildPalette(Palettes.Dark, {
	Accent = Color3.fromRGB(255, 156, 102),
	Background = Color3.fromRGB(37, 24, 25),
	Sidebar = Color3.fromRGB(48, 30, 30),
	Group = Color3.fromRGB(56, 37, 35),
})

local findTheme = __LunarPure.findTheme
local addTheme = __LunarPure.addTheme

local ColorProperties = {
	BackgroundColor3 = true,
	ImageColor3 = true,
	TextColor3 = true,
	PlaceholderColor3 = true,
	ScrollBarImageColor3 = true,
	Color = true,
}
local function colorsFor(instance: Instance): { [string]: Color3 }
	local current: Instance? = instance
	while current do
		local owner = windows[current]
		if owner then
			return owner._palettes[owner.ThemeName]
		end
		current = current.Parent
	end
	return Palettes[DefaultTheme]
end
local function paint(instance: any, property: string, value: Color3 | string)
	if type(value) == "string" then
		instance:SetAttribute("Theme_" .. property, value)
		instance[property] = colorsFor(instance)[value]
	else
		instance:SetAttribute("Theme_" .. property, nil)
		instance[property] = value
	end
end
local function resolveGoals(instance: Instance, goals: { [string]: any }): { [string]: any }
	local resolved = table.clone(goals)
	for key, value in goals do
		if ColorProperties[key] then
			instance:SetAttribute("Theme_" .. key, if type(value) == "string" then value else nil)
			resolved[key] = if type(value) == "string" then colorsFor(instance)[value] else value
		end
	end
	return resolved
end
