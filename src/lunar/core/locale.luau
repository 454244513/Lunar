--!nonstrict
local localeNames = table.freeze({
	en = "English",
	es = "Español",
	zh = "简体中文",
})

local localeId = __LunarPure.localeId
local baseLocale = __LunarPure.baseLocale

function Library:_ResolveLocale(locale: any): string?
	local id = localeId(locale)
	if id then
		local base = baseLocale(id)
		if self.LocaleOptions[id] then
			return id
		elseif self.LocaleOptions[base] then
			return base
		end
	end
	return nil
end

function Library:_Translate(source: string, chinese: string?): string
	local locale = self.Language
	local base = baseLocale(locale)
	if self.Translator then
		local value = self.Translator(source, locale)
		if type(value) == "string" and value ~= "" then
			return value
		end
	end
	local catalog = self.Translations[locale]
	local value = if catalog then catalog[source] else nil
	if value == nil and base ~= locale and self.Translations[base] then
		value = self.Translations[base][source]
	end
	return value or (if base == "zh" then chinese or source else source)
end

local function localeOptions(window)
	local options = {}
	for id in window.LocaleOptions do
		table.insert(options, id)
	end
	table.sort(options)
	return options
end

function Library:RegisterTranslations(translations)
	assert(type(translations) == "table", "translations must be a table")
	local catalogs = table.clone(self.Translations)
	local options = table.clone(self.LocaleOptions)
	for locale, entries in translations do
		local id = localeId(locale)
		assert(id and type(entries) == "table", "Expected locale ID and translation table")
		local catalog = table.clone(catalogs[id] or {})
		for source, value in entries do
			assert(type(source) == "string" and type(value) == "string", "Expected translation strings")
			catalog[source] = if value ~= "" then value else nil
		end
		catalogs[id] = catalog
		options[id] = true
	end
	local count = 0
	for _ in options do
		count += 1
	end
	assert(count <= 100, "Lunar supports up to 100 locales per window")
	self.Translations, self.LocaleOptions = catalogs, options
	for _, dropdown in pairs({ self.LanguageDropdown, self.AccountLanguageDropdown }) do
		dropdown:Refresh(localeOptions(self), self.Language)
	end
	if self.Gui and not self._destroyed then
		self:SetLocale(self.Language)
	end
end
function Library:_BindLocale(instance: any, property: string, source: any)
	self._localeBindings = self._localeBindings or setmetatable({}, { __mode = "k" })
	local properties = self._localeBindings[instance]
	if not properties then
		properties = {}
		self._localeBindings[instance] = properties
	end
	local binding = properties[property]
	if binding then
		binding.Source = source
	else
		binding = { Source = source }
		properties[property] = binding
		if instance:GetAttribute("LocaleExcluded") ~= true then
			binding.Connection = instance:GetPropertyChangedSignal(property):Connect(function()
				if
					binding.Updating
					or self._destroyed
					or type(binding.Source) == "function"
					or instance[property] == binding.Rendered
				then
					return
				end
				binding.Source = instance[property]
				binding.Updating = true
				binding.Rendered = self:_Translate(binding.Source)
				instance[property] = binding.Rendered
				binding.Updating = false
			end)
			binding.Destroying = instance.Destroying:Connect(function()
				binding.Connection:Disconnect()
				binding.Destroying:Disconnect()
				properties[property] = nil
			end)
		end
	end
	binding.Updating = true
	binding.Rendered = if type(source) == "function" then source() else self:_Translate(source)
	instance[property] = binding.Rendered
	binding.Updating = false
end
function Library:_RefreshLocale()
	for instance, properties in self._localeBindings or {} do
		if instance.Parent then
			for property, binding in properties do
				binding.Updating = true
				binding.Rendered = if type(binding.Source) == "function"
					then binding.Source()
					else self:_Translate(binding.Source)
				instance[property] = binding.Rendered
				binding.Updating = false
			end
		end
	end
	if self.ActiveTab then
		self:_BindLocale(self.HeaderTitle, "Text", self.ActiveTab.Name)
		self:_BindLocale(self.HeaderSubtitle, "Text", function()
			return self:_Translate(self.Title) .. " / " .. self:_Translate(self.ActiveTab.Name)
		end)
	end
end
bindCreatedText = function(instance: any, className: string)
	local owner = window(instance)
	if not owner then
		return
	end
	if className == "TextButton" or className == "ImageButton" or className == "TextBox" then
		owner:_BindFeedback(instance)
	end
	local current = instance.Parent
	while current do
		if current:GetAttribute("LocaleExcluded") then
			return
		end
		current = current.Parent
	end
	if
		(className == "TextLabel" or className == "TextButton")
		and type(instance.Text) == "string"
		and instance.Text ~= ""
		and instance.Name ~= "Username"
		and instance.Name ~= "Expiry"
		and instance.Name ~= "SelectedText"
	then
		owner:_BindLocale(instance, "Text", instance.Text)
	elseif className == "TextBox" and type(instance.PlaceholderText) == "string" and instance.PlaceholderText ~= "" then
		owner:_BindLocale(instance, "PlaceholderText", instance.PlaceholderText)
	end
end
local function defaultLanguage(window, player: Player): string
	local ok, locale = pcall(function()
		return player.LocaleId
	end)
	if ok and type(locale) == "string" and locale ~= "" then
		local id = window:_ResolveLocale(locale)
		if id then
			return id
		end
	end
	local serviceOK, localization = pcall(function()
		return game:GetService("LocalizationService")
	end)
	if serviceOK and localization then
		for _, property in { "RobloxLocaleId", "SystemLocaleId" } do
			local readOK, value = pcall(function()
				return (localization :: any)[property]
			end)
			if readOK and type(value) == "string" and value ~= "" then
				local id = window:_ResolveLocale(value)
				if id then
					return id
				end
			end
		end
	end
	return "en"
end
