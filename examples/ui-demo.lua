-- Pass an existing Lunar module, or load it from the host workspace or GitHub.
local Lunar = ...
if Lunar == nil then
	assert(type(loadstring) == "function", "This host must provide loadstring to load src/init.luau")
	local path = "src/init.luau"
	local source, localIssue
	if type(readfile) == "function" and (type(isfile) ~= "function" or isfile(path)) then
		local ok, result = pcall(readfile, path)
		if ok then
			source = result
		elseif type(isfile) == "function" then
			error("Could not read local Lunar module: " .. tostring(result), 0)
		else
			localIssue = tostring(result)
		end
	end
	if source == nil then
		path = "https://raw.githubusercontent.com/454244513/Lunar/main/src/init.luau"
		local ok, result = pcall(function()
			return game:HttpGet(path)
		end)
		if not ok then
			local detail = if localIssue then " Local read failed: " .. localIssue else ""
			error("Could not download Lunar from " .. path .. ": " .. tostring(result) .. detail, 0)
		end
		source = result
	end
	local chunk, issue = loadstring(source, "@" .. path)
	assert(chunk, issue)
	Lunar = chunk()
end
assert(type(Lunar) == "table" and type(Lunar.CreateWindow) == "function", "Expected a Lunar module with CreateWindow")

local window = Lunar:CreateWindow({
	title = "Lunar",
	subtitle = "Control gallery",
	themes = {
		Violet = {
			Accent = Color3.fromRGB(183, 154, 255),
			Background = Color3.fromRGB(29, 24, 43),
			Sidebar = Color3.fromRGB(38, 30, 56),
			Group = Color3.fromRGB(46, 36, 66),
		},
	},
	configuration = {
		fileName = "UiDemo",
		autoSave = false,
		autoLoad = false,
	},
})

local tab = window:CreateTab({ name = "Control gallery", icon = "house" })
local inputs = window:CreateGroup({ parent = tab.MainColumn, title = "Inputs" })
local appearance = window:CreateGroup({ parent = tab.OtherColumn, title = "Appearance" })
local feedbackTab = window:CreateTab({ name = "Feedback" })
local feedback = window:CreateGroup({ parent = feedbackTab.MainColumn, title = "Notifications and dialogs" })

local paletteStatus = window:CreateText({ parent = appearance, text = "Fill transparency: 35%" })
local palette = window:CreateColorpicker({
	parent = appearance,
	text = "Effect palette",
	colors = {
		{ id = "accent", text = "Accent", default = Color3.fromRGB(121, 110, 255) },
		{ id = "fill", text = "Fill", default = Color3.fromRGB(123, 214, 178), transparency = 0.35 },
		{ id = "edge", text = "Edge", default = Color3.fromRGB(255, 192, 105), transparency = 0.1 },
	},
	persist = false,
	callback = function(color, transparency, id)
		paletteStatus.Text =
			string.format("%s %s · %d%% transparent", id, color:ToHex(), math.round(transparency * 100))
	end,
})
palette:SelectColor("fill")
window:CreateTag({ parent = appearance, text = "Preview" })

local level = window:CreateStat({
	parent = appearance,
	text = "Current intensity",
	default = 60,
	suffix = "%",
	display = "change",
	compact = true,
})

window:CreateToggle({
	parent = inputs,
	text = "FX",
	description = "Turn the effect on or off.",
	tag = "Demo",
	default = true,
	persist = false,
	colorpicker = { default = Color3.fromRGB(121, 110, 255), transparency = 0.2 },
	options = function(parent)
		window:CreateToggle({ parent = parent, text = "Soft edges", default = true, persist = false })
	end,
})

window:CreateSlider({
	parent = inputs,
	text = "Intensity",
	tag = "Live",
	min = 0,
	max = 100,
	default = 60,
	step = 1,
	suffix = "%",
	persist = false,
	callback = function(value)
		level:Set(value)
	end,
})

window:CreateDropdown({
	parent = inputs,
	text = "Effects",
	options = { "Breathing", "Pulse", "Steady" },
	default = { "Breathing" },
	multiple = true,
	persist = false,
})

window:CreateDropdown({
	parent = inputs,
	text = "Playback mode",
	options = { "Loop", "Once" },
	default = "Loop",
	persist = false,
})

local message = window:CreateInput({
	parent = feedback,
	text = "Notification text",
	placeholder = "Enter a custom message",
	default = "This is a Lunar notification.",
	persist = false,
})

window:CreateDropdown({
	parent = appearance,
	text = "Theme",
	options = { "Dark", "Light", "Cobalt", "Ember", "Violet" },
	default = "Dark",
	persist = false,
	callback = function(theme)
		window:SetTheme(theme)
	end,
})

window:CreateColorpicker({
	parent = appearance,
	text = "Color",
	default = Color3.fromRGB(121, 110, 255),
	transparency = 0.2,
	persist = false,
})

window:CreateDivider({ parent = feedback })

local function notify(text)
	window:Notify({ title = "Lunar", message = text, duration = 4, icon = "house" })
end

window:CreateButton({
	parent = feedback,
	text = "Show notification",
	callback = function()
		notify(message.Value)
	end,
})

window:CreateButton({
	parent = feedback,
	text = "Open dialog",
	callback = function()
		window:ShowPopup({
			title = "Confirmation dialog",
			message = "Try the confirm and cancel buttons.",
			confirmCallback = function()
				notify("Confirmed.")
			end,
			cancelCallback = function()
				notify("Canceled.")
			end,
		})
	end,
})

window:SelectTab(tab.Name)
window:SetVisible(true)
return window
