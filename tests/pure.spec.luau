--!nonstrict

local Pure = require("../src/lunar/core/pure")
local Mock = require("./mock_roblox")

return function(test)
	local env = Mock.createEnv()
	local Color3 = env.Color3

	test("pure.buildPalette clones and freezes overrides", function()
		local base = table.freeze({
			Background = Color3.fromRGB(10, 10, 10),
			Accent = Color3.fromRGB(50, 100, 200),
		})
		local custom = Pure.buildPalette(base, { Accent = Color3.fromRGB(200, 50, 50) })
		assert(custom.Background == base.Background, "Expected unchanged Background")
		assert(custom.Accent ~= base.Accent, "Expected overridden Accent")
		assert(table.isfrozen(custom), "Expected frozen palette")
	end)

	test("pure.findTheme is case-insensitive", function()
		local palettes = { Dark = {}, Light = {} }
		assert(Pure.findTheme(palettes, "dark") == "Dark", "Expected Dark")
		assert(Pure.findTheme(palettes, "LIGHT") == "Light", "Expected Light")
		assert(Pure.findTheme(palettes, "missing") == nil, "Expected nil")
	end)

	test("pure.localeId normalizes and rejects invalid tags", function()
		assert(Pure.localeId("zh_CN") == "zh-cn", "Expected zh-cn")
		assert(Pure.localeId(" fr-CA ") == "fr-ca", "Expected fr-ca")
		assert(Pure.baseLocale("fr-ca") == "fr", "Expected base fr")
		assert(Pure.localeId("") == nil, "Expected nil for empty")
		assert(Pure.localeId("12345") == nil, "Expected nil for numeric")
	end)

	test("pure.assetIcon and resolveIcon handle IDs and registry", function()
		assert(Pure.assetIcon(12345) == "rbxassetid://12345", "Expected numeric rbxassetid")
		assert(Pure.assetIcon(" 67890 ") == "rbxassetid://67890", "Expected string digits")
		assert(Pure.assetIcon("rbxassetid://42") == "rbxassetid://42", "Expected passthrough")
		assert(Pure.assetIcon("rbxasset://textures/a.png") == "rbxasset://textures/a.png", "Expected rbxasset")
		assert(Pure.assetIcon("not-an-icon") == nil, "Expected nil")
		assert(Pure.resolveIcon("HOME", { home = "rbxassetid://99" }) == "rbxassetid://99", "Expected registry lookup")
	end)

	test("pure.finite rejects NaN and infinities", function()
		assert(Pure.finite(0) == true, "Expected 0 finite")
		assert(Pure.finite(3.14) == true, "Expected 3.14 finite")
		assert(Pure.finite(math.huge) == false, "Expected huge non-finite")
		assert(Pure.finite(-math.huge) == false, "Expected -huge non-finite")
		assert(Pure.finite(0 / 0) == false, "Expected NaN non-finite")
	end)

	test("pure.sameValue compares scalars and arrays", function()
		assert(Pure.sameValue("a", "a") == true, "Expected equal strings")
		assert(Pure.sameValue({ "a", "b" }, { "a", "b" }) == true, "Expected equal arrays")
		assert(Pure.sameValue({ "a" }, { "a", "b" }) == false, "Expected unequal lengths")
		assert(Pure.sameValue({ "a", "c" }, { "a", "b" }) == false, "Expected unequal items")
	end)

	test("pure.profileName validates names and blocks traversal", function()
		assert(Pure.profileName("Default") == true, "Expected Default valid")
		assert(Pure.profileName("my-profile_01") == true, "Expected slug valid")
		assert(Pure.profileName("..") == false, "Expected .. rejected")
		assert(Pure.profileName("a/b") == false, "Expected slash rejected")
		assert(Pure.profileName(" leading") == false, "Expected leading space rejected")
	end)

	test("pure.sanitizeFolderName replaces invalid characters", function()
		assert(Pure.sanitizeFolderName("Lunar UI!") == "Lunar_UI", "Expected sanitized folder")
		assert(Pure.sanitizeFolderName("!!!") == "Lunar", "Expected fallback Lunar")
	end)
end
