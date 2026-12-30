--!nonstrict

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Mock = require("./mock_roblox")

local function loadLunar(mock)
	local source = fs.readFile("src/init.luau")
	local chunk = luau.load(source, {
		debugName = "src/init.luau",
		environment = mock.env,
	})
	return chunk()
end

return function(test)
	test("invariants.lifecycle creates controls and destroys with zero leaked connections", function()
		local mock = Mock.createEnv()
		local Lunar = loadLunar(mock)
		local storage = mock.createMemoryStorage()

		local window = Lunar:CreateWindow({
			title = "InvariantTest",
			configuration = {
				fileName = "Default",
				autoSave = false,
				autoLoad = false,
				storage = storage,
			},
		})
		local tab = window:CreateTab({ name = "General", icon = "house" })
		local group = window:CreateGroup({ parent = tab.MainColumn, title = "Controls" })

		local toggle = window:CreateToggle({
			parent = group,
			text = "Enabled",
			flag = "enabled",
			default = true,
		})
		local slider = window:CreateSlider({
			parent = group,
			text = "Power",
			flag = "power",
			min = 0,
			max = 100,
			default = 40,
		})
		local dropdown = window:CreateDropdown({
			parent = group,
			text = "Mode",
			flag = "mode",
			options = { "Alpha", "Beta" },
			default = "Alpha",
		})
		local input = window:CreateInput({
			parent = group,
			text = "Label",
			flag = "label",
			placeholder = "Name",
			default = "Initial",
		})
		local picker = window:CreateColorpicker({
			parent = group,
			text = "Color",
			flag = "color",
			default = mock.Color3.fromRGB(100, 150, 200),
		})
		local stat = window:CreateStat({
			parent = group,
			text = "Counter",
			default = 10,
			display = "change",
		})
		stat:Set(25)
		stat:ResetBaseline(25)

		window:CreateButton({ parent = group, text = "Ping", callback = function() end })
		window:CreateText({ parent = group, text = "Info" })
		window:CreateTag({ parent = group, text = "Tag" })
		window:CreateDivider({ parent = group })

		toggle:Set(false, false, true)
		slider:Set(75, false, true)
		dropdown:Set("Beta", false)
		input:Set("Updated", false)
		picker:Set(mock.Color3.fromRGB(20, 40, 60), false)

		local okSave, saveErr = window:Save("alpha")
		assert(okSave, "Save failed: " .. tostring(saveErr))

		window:ResetDefaults()
		assert(window:Get("enabled") == true, "Expected default toggle true")
		assert(window:Get("power") == 40, "Expected default slider 40")

		local okLoad, loadErr = window:Load("alpha")
		assert(okLoad, "Load failed: " .. tostring(loadErr))
		assert(window:Get("enabled") == false, "Expected restored toggle false")
		assert(window:Get("power") == 75, "Expected restored slider 75")
		assert(window:Get("mode") == "Beta", "Expected restored dropdown Beta")
		assert(window:Get("label") == "Updated", "Expected restored input Updated")

		assert(window:Save("alpha"), "Second save for .bak failed")
		local alphaPath = nil
		for filePath in storage.files do
			if string.match(filePath, "alpha%.json$") then
				alphaPath = filePath
				break
			end
		end
		assert(alphaPath ~= nil, "Expected saved alpha.json path")
		storage.files[alphaPath] = "{corrupt"
		window:ResetDefaults()
		local recovered, recoverErr = window:Load("alpha")
		assert(recovered, "Backup recovery failed: " .. tostring(recoverErr))
		assert(window:Get("power") == 75, "Expected power recovered from .bak")

		local palette = window:CreateColorpicker({
			parent = group,
			text = "Palette",
			colors = {
				{ id = "accent", default = mock.Color3.fromRGB(51, 153, 255) },
				{ id = "fill", default = mock.Color3.fromRGB(123, 214, 178), transparency = 0.35 },
			},
		})
		palette:SelectColor("fill")
		palette:SetTransparency(0.5, false)

		window:SetAnonymous(true)
		window:SetAnonymous(false)

		window:RegisterTranslations({ fr = { ["Enabled"] = "Active" } })
		window:SetLocale("fr-ca")

		window:RegisterTheme("Mint", { Accent = mock.Color3.fromRGB(80, 220, 160) }, "Dark")
		window:ChangeTheme("Mint")

		for i = 1, 6 do
			window:Notify({ message = "Notice " .. tostring(i) })
		end
		local popup = window:ShowPopup({ title = "Confirm?", message = "Body" })
		assert(popup and type(popup.Close) == "function", "Expected popup handle")
		popup.Close()

		window:Destroy()
		window:Destroy()
		assert(
			mock.getLiveConnectionCount() == 0,
			"Expected 0 live connections, got " .. tostring(mock.getLiveConnectionCount())
		)

		local notifyOk = pcall(function()
			window:Notify({ message = "Should fail" })
		end)
		assert(not notifyOk, "Expected Notify after Destroy to error")
	end)

	test("invariants.demo loads examples/ui-demo.lua and destroys cleanly", function()
		local mock = Mock.createEnv()
		local Lunar = loadLunar(mock)
		local demoSource = fs.readFile("examples/ui-demo.lua")
		local demoChunk = luau.load(demoSource, {
			debugName = "examples/ui-demo.lua",
			environment = mock.env,
		})
		local window = demoChunk(Lunar)
		assert(window ~= nil, "Expected demo to return window")
		window:Destroy()
		assert(
			mock.getLiveConnectionCount() == 0,
			"Expected 0 live connections after demo Destroy, got " .. tostring(mock.getLiveConnectionCount())
		)
	end)

	test("invariants.configuration preferences and autosave snapshot separation", function()
		local mock = Mock.createEnv()
		local Lunar = loadLunar(mock)
		local storage = mock.createMemoryStorage()

		local first = Lunar:CreateWindow({
			title = "ConfigPrefsTest",
			configuration = {
				fileName = "Default",
				autoSave = false,
				autoLoad = false,
				storage = storage,
			},
		})
		local tab1 = first:CreateTab({ name = "Main" })
		local group1 = first:CreateGroup({ parent = tab1.MainColumn, title = "Controls" })
		local toggle1 = first:CreateToggle({ parent = group1, text = "Flag", flag = "flag", default = false })
		toggle1:Set(true, false, true)
		assert(first:Save("Default"), "Initial Save failed")
		assert(first:SetAutomation({ "Load" }), "SetAutomation Load failed")
		first:Destroy()

		local second = Lunar:CreateWindow({
			title = "ConfigPrefsTest",
			configuration = {
				fileName = "Default",
				autoSave = false,
				autoLoad = false,
				storage = storage,
			},
		})
		local tab2 = second:CreateTab({ name = "Main" })
		local group2 = second:CreateGroup({ parent = tab2.MainColumn, title = "Controls" })
		local toggle2 = second:CreateToggle({ parent = group2, text = "Flag", flag = "flag", default = false })
		assert(second.Configuration.AutoLoad == true, "Expected saved AutoLoad preference to override autoLoad=false")
		assert(toggle2.Value == true, "Expected saved toggle restored on startup")
		second:Destroy()

		local autoStorage = mock.createMemoryStorage()
		local third = Lunar:CreateWindow({
			title = "AutoSaveSepTest",
			configuration = {
				fileName = "Default",
				autoSave = true,
				autoLoad = true,
				storage = autoStorage,
			},
		})
		local tab3 = third:CreateTab({ name = "Main" })
		local group3 = third:CreateGroup({ parent = tab3.MainColumn, title = "Controls" })
		local toggle3 = third:CreateToggle({ parent = group3, text = "Flag", flag = "flag", default = false })
		toggle3:Set(true, false, true)
		assert(third:Save("Default"), "Manual snapshot Save failed")
		toggle3:Set(false, true, true)
		assert(third.Configuration.Timer and third.Configuration.Timer.fn, "Expected pending autosave timer")
		third.Configuration.Timer.fn()
		assert(third:Load("Default"), "Manual snapshot Load failed")
		assert(toggle3.Value == true, "Expected manual snapshot preserved after autosave flush")

		toggle3:Set(false, true, true)
		assert(third.Configuration.Timer and third.Configuration.Timer.fn, "Expected pending autosave timer")
		third.Configuration.Timer.fn()
		third:Destroy()

		local fourth = Lunar:CreateWindow({
			title = "AutoSaveSepTest",
			configuration = {
				fileName = "Default",
				autoSave = true,
				autoLoad = true,
				storage = autoStorage,
			},
		})
		local tab4 = fourth:CreateTab({ name = "Main" })
		local group4 = fourth:CreateGroup({ parent = tab4.MainColumn, title = "Controls" })
		local toggle4 = fourth:CreateToggle({ parent = group4, text = "Flag", flag = "flag", default = true })
		assert(toggle4.Value == false, "Expected autosave session state restored on startup")
		assert(fourth:Load("Default"), "Manual snapshot Load after restart failed")
		assert(toggle4.Value == true, "Expected manual snapshot intact after autosave restart")
		fourth:Destroy()
	end)
end
