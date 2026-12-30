--!strict

local Pure = {}

local function isColor3(value: any): boolean
	if type(value) == "table" then
		local mt = getmetatable(value :: any)
		return mt ~= nil and mt.__type == "Color3"
	end
	return typeof(value) == "Color3" :: any
end

function Pure.buildPalette(base: { [string]: any }, overrides: { [string]: any }): { [string]: any }
	assert(type(overrides) == "table", "Theme overrides must be a table")
	local palette = table.clone(base)
	for key, color in overrides do
		assert(base[key] ~= nil and isColor3(color), "Invalid theme color: " .. tostring(key))
		palette[key] = color
	end
	return table.freeze(palette)
end

function Pure.findTheme(palettes: { [string]: any }, name: any): string?
	if type(name) ~= "string" then
		return nil
	end
	local key = string.lower(name)
	for registered in palettes do
		if string.lower(registered) == key then
			return registered
		end
	end
	return nil
end

function Pure.addTheme(
	palettes: { [string]: any },
	surfaces: { [string]: any },
	name: any,
	overrides: { [string]: any },
	base: any
)
	assert(type(name) == "string" and string.match(name, "%S") ~= nil and #name <= 64, "Invalid theme name")
	assert(not Pure.findTheme(palettes, name), "Theme already exists: " .. name)
	local baseName = Pure.findTheme(palettes, base)
	assert(baseName, "Unknown base theme: " .. tostring(base))
	local count = 0
	for _ in palettes do
		count += 1
	end
	assert(count < 100, "Lunar supports up to 100 themes per window")
	palettes[name] = Pure.buildPalette(palettes[baseName], overrides)
	surfaces[name] = surfaces[baseName] or surfaces.Dark
end

function Pure.localeId(locale: any): string?
	if type(locale) ~= "string" then
		return nil
	end
	local normalized = string.lower((string.gsub(locale, "_", "-")))
	normalized = string.match(normalized, "^%s*(.-)%s*$") or ""
	if normalized == "" then
		return nil
	end
	if string.match(normalized, "^[a-z][a-z][a-z]?$") or string.match(normalized, "^[a-z][a-z][a-z]?%-[a-z0-9]+$") then
		return normalized
	end
	return nil
end

function Pure.baseLocale(id: string): string
	return string.match(id, "^([a-z]+)") or id
end

function Pure.assetIcon(value: any): string?
	if type(value) == "number" and value > 0 and value % 1 == 0 then
		return "rbxassetid://" .. string.format("%.0f", value)
	end
	if type(value) ~= "string" then
		return nil
	end
	local trimmed = string.match(value, "^%s*(.-)%s*$") or ""
	if string.match(trimmed, "^%d+$") then
		return "rbxassetid://" .. trimmed
	end
	if string.match(trimmed, "^rbxassetid://%d+$") or string.match(trimmed, "^rbxasset://[%w%-%./_]+$") then
		return trimmed
	end
	return nil
end

function Pure.resolveIcon(value: any, registry: { [string]: string }): string?
	local asset = Pure.assetIcon(value)
	if asset then
		return asset
	end
	if type(value) ~= "string" then
		return nil
	end
	local trimmed = string.lower(string.match(value, "^%s*(.-)%s*$") or "")
	return registry[trimmed]
end

function Pure.finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Pure.copyValue(value: any): any
	return if type(value) == "table" then table.clone(value) else value
end

function Pure.sameValue(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	if #a ~= #b then
		return false
	end
	for index, value in a do
		if b[index] ~= value then
			return false
		end
	end
	return true
end

function Pure.profileName(value: any): boolean
	if type(value) ~= "string" then
		return false
	end
	local length = #value
	if length < 1 or length > 64 then
		return false
	end
	if string.match(value, "^%s") ~= nil or string.match(value, "%s$") ~= nil then
		return false
	end
	if value == "." or value == ".." or string.find(value, "%.%.") ~= nil then
		return false
	end
	return string.match(value, "^[%w%-%s_%.]+$") ~= nil
end

function Pure.sanitizeFolderName(title: string): string
	local sanitized = string.gsub(title, "[^%w_%-]", "_")
	sanitized = string.gsub(sanitized, "^_+", "")
	sanitized = string.gsub(sanitized, "_+$", "")
	return if sanitized == "" then "Lunar" else sanitized
end

function Pure.clampAxis(value: number, half: number, viewport: number, margin: number): number
	local minValue = margin + half
	local maxValue = viewport - margin - half
	if maxValue < minValue then
		return viewport / 2
	end
	return math.clamp(value, minValue, maxValue)
end

return Pure
