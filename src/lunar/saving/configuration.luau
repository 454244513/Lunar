--!nonstrict
local profileName = __LunarPure.profileName
function Library:_ConfigRead(path: string): (any, string?)
	local state = self.Configuration
	if not state or not state.IO then
		return nil, "File storage is unavailable in this environment."
	end
	local ok, result = pcall(function()
		if not state.IO.isfile(path) and not state.IO.isfile(path .. ".bak") then
			return nil
		end
		local source = if state.IO.isfile(path) then state.IO.readfile(path) else state.IO.readfile(path .. ".bak")
		assert(type(source) == "string" and #source <= 1048576, "Configuration file is too large")
		local decoded, value = pcall(game:GetService("HttpService").JSONDecode, game:GetService("HttpService"), source)
		if decoded then
			return value
		end
		if state.IO.isfile(path .. ".bak") then
			local backup = state.IO.readfile(path .. ".bak")
			assert(type(backup) == "string" and #backup <= 1048576, "Configuration backup is too large")
			return game:GetService("HttpService"):JSONDecode(backup)
		end
		error(value)
	end)
	return if ok then result else nil, if ok then nil else tostring(result)
end
function Library:_ConfigWrite(path: string, value: any): (boolean, string?)
	local state = self.Configuration
	if not state or not state.IO then
		return false, "File storage is unavailable in this environment."
	end
	local ok, result = pcall(function()
		local cursor = ""
		for segment in path:match("^(.+)/[^/]+$"):gmatch("[^/]+") do
			cursor = if cursor == "" then segment else cursor .. "/" .. segment
			if not state.IO.isfolder(cursor) then
				state.IO.makefolder(cursor)
			end
		end
		local source = game:GetService("HttpService"):JSONEncode(value)
		assert(#source <= 1048576, "Configuration file is too large")
		local temporary = path .. ".tmp"
		state.IO.writefile(temporary, source)
		assert(state.IO.readfile(temporary) == source, "Temporary configuration verification failed")
		if state.IO.isfile(path) then
			local previous = state.IO.readfile(path)
			local valid = pcall(game:GetService("HttpService").JSONDecode, game:GetService("HttpService"), previous)
			if valid then
				state.IO.writefile(path .. ".bak", previous)
				assert(state.IO.readfile(path .. ".bak") == previous, "Configuration backup verification failed")
			end
		end
		state.IO.writefile(path, source)
		assert(state.IO.readfile(path) == source, "Configuration write verification failed")
		state.IO.delfile(temporary)
	end)
	return ok, if ok then nil else tostring(result)
end
function Library:_ReadProfile(name: string)
	local state = self.Configuration
	local saved, issue = self:_ConfigRead(state.ProfilesFolder .. "/" .. name .. ".json")
	if saved == nil and not issue and state.LegacyPending and name == state.InitialProfile then
		local legacy, failure = self:_ConfigRead(state.Folder .. "/" .. name .. ".json")
		return legacy, failure, legacy ~= nil
	end
	return saved, issue, false
end
function Library:_AutoSavePath(): string
	return self.Configuration.GameFolder .. "/autosave.json"
end
function Library:_ClearAutoSave(profileNameOnly: string?)
	local state = self.Configuration
	if not state or not state.IO then
		return
	end
	local path = self:_AutoSavePath()
	if profileNameOnly ~= nil then
		local ok, exists = pcall(function()
			return state.IO.isfile(path) or state.IO.isfile(path .. ".bak")
		end)
		if not ok or not exists then
			return
		end
		local saved = self:_ConfigRead(path)
		if type(saved) == "table" and saved.profile ~= profileNameOnly then
			return
		end
	end
	pcall(function()
		for _, suffix in { "", ".bak", ".tmp" } do
			local target = path .. suffix
			if state.IO.isfile(target) then
				state.IO.delfile(target)
			end
		end
	end)
end
function Library:_ReadAutoSave(name: string)
	local saved, issue = self:_ConfigRead(self:_AutoSavePath())
	if issue then
		return nil, issue
	end
	if type(saved) == "table" and saved.version == 1 and saved.profile == name and type(saved.snapshot) == "table" then
		return saved.snapshot, nil
	end
	return nil, nil
end
function Library:_CollectConfigSnapshot(name: string)
	local state = self.Configuration
	local values = if state.StoredName == name then table.clone(state.Stored) else {}
	for key, component in state.Excluded do
		if not component._dead then
			values[key] = nil
		end
	end
	for key, component in state.Controls do
		if not component._dead then
			values[key] = {
				kind = component.ConfigKind,
				bindings = exportBinds(component),
				value = self:_ConfigValue(component),
			}
		end
	end
	return values,
		{
			version = 1,
			values = values,
			overlays = {
				positions = table.clone(self._hud.positions),
				windows = table.clone(self._hud.windows),
				metrics = table.clone(self._hud.metrics),
			},
			theme = self.ThemeName or DefaultTheme,
			language = self.Language or "en",
		}
end
function Library:_AutoSaveConfiguration(): (boolean, string?)
	local state = self.Configuration
	if not state then
		return false, "Configuration is not initialized"
	end
	local name = state.Selected
	local values, payload = self:_CollectConfigSnapshot(name)
	local ok, issue = self:_ConfigWrite(self:_AutoSavePath(), {
		version = 1,
		profile = name,
		snapshot = payload,
	})
	if not ok then
		return false, issue
	end
	state.Stored, state.StoredName, state.Dirty, state.Suspended, state.Error = values, name, false, false, nil
	return true
end
function Library:_SaveConfigPreferences(): (boolean, string?)
	local state = self.Configuration
	return self:_ConfigWrite(state.GameFolder .. "/settings.json", {
		version = 1,
		legacyPending = state.LegacyPending,
		selected = state.Selected,
		automation = { save = state.AutoSave, load = state.AutoLoad },
		profiles = state.Profiles,
	})
end
function Library:_SyncConfigurationUI(syncName: boolean?)
	local state = self.Configuration
	if not state then
		return
	end
	for _, dropdown in pairs({ self.AccountConfigDropdown, self.ConfigDropdown }) do
		dropdown:Refresh(state.Profiles, state.Selected)
	end
	if syncName then
		for _, input in pairs({ self.AccountConfigName, self.ConfigName }) do
			if not input.TextBox:IsFocused() then
				input:Set(state.Selected, false)
			end
		end
	end
	local automation = {}
	if state.AutoSave then
		table.insert(automation, "Save")
	end
	if state.AutoLoad then
		table.insert(automation, "Load")
	end
	for _, dropdown in pairs({ self.AccountAutomation, self.ConfigAutomation }) do
		dropdown:Set(automation, false)
	end
end
function Library:_InitConfiguration(options: any)
	options = options or {}
	assert(type(options) == "table", "configuration must be a table")
	local name = options.fileName or "Default"
	assert(profileName(name), "Invalid configuration fileName")
	local folder = options.customFolder
		or options.folderName
		or ("Lunar/Configs/" .. (self.Title:gsub("[^%w_%-]", "_")) .. "/" .. tostring(game.PlaceId))
	assert(
		type(folder) == "string"
			and #folder <= 200
			and folder:match("^[%w_/%- ]+$")
			and folder:sub(1, 1) ~= "/"
			and folder:sub(-1) ~= "/"
			and not folder:find("//", 1, true),
		"Invalid configuration folderName"
	)
	for segment in folder:gmatch("[^/]+") do
		assert(profileName(segment), "Invalid configuration folder segment")
	end
	assert(options.storage == nil or type(options.storage) == "table", "configuration.storage must be a table")
	local environment = options.storage or getfenv()
	local io = {}
	for _, key in { "isfile", "readfile", "writefile", "isfolder", "makefolder", "delfile" } do
		if type(environment[key]) ~= "function" then
			assert(options.storage == nil, "Missing configuration storage method: " .. key)
			io = nil
			break
		end
		io[key] = environment[key]
	end
	if io then
		io.listfiles = environment.listfiles
	end
	local state = {
		Folder = folder,
		GameFolder = folder .. "/" .. name,
		ProfilesFolder = folder .. "/" .. name .. "/Profiles",
		InitialProfile = name,
		Selected = name,
		Profiles = { name },
		AutoSave = options.autoSave == true,
		AutoLoad = options.autoLoad ~= false,
		IO = io,
		Controls = {},
		Excluded = {},
		Stored = {},
		Ready = false,
		Busy = false,
		Dirty = false,
		Suspended = false,
	}
	self.Configuration = state
	self.Flags = setmetatable({}, {
		__index = function(_, flag)
			return self:Get(flag)
		end,
		__newindex = function(_, flag, value)
			local ok, issue = self:Set(flag, value)
			assert(ok, issue)
		end,
		__iter = function()
			local snapshot = {}
			for flag in state.Controls do
				snapshot[flag] = self:Get(flag)
			end
			return next, snapshot, nil
		end,
	})
	if io and type(io.listfiles) == "function" then
		local ok, files = pcall(io.listfiles, state.ProfilesFolder)
		if ok and type(files) == "table" then
			for _, path in files do
				if type(path) == "string" then
					local parent, profile = path:gsub("\\", "/"):match("^(.*)/([^/]+)%.json$")
					if
						parent
						and ("/" .. parent):sub(-#state.ProfilesFolder - 1) == "/" .. state.ProfilesFolder
						and profileName(profile)
						and not table.find(state.Profiles, profile)
						and #state.Profiles < 100
					then
						table.insert(state.Profiles, profile)
					end
				end
			end
		end
	end
	if io then
		local preferences, issue = self:_ConfigRead(state.GameFolder .. "/settings.json")
		state.LegacyPending = false
		if preferences == nil and not issue and #state.Profiles == 1 then
			local legacyPath = folder .. "/" .. name .. ".json"
			local ok, exists = pcall(function()
				return io.isfile(legacyPath) or io.isfile(legacyPath .. ".bak")
			end)
			if ok then
				state.LegacyPending = exists == true
			else
				issue = tostring(exists)
			end
		end
		if issue then
			state.Error = issue
			state.Suspended = true
		elseif preferences ~= nil then
			local valid = type(preferences) == "table"
				and preferences.version == 1
				and profileName(preferences.selected)
				and type(preferences.automation) == "table"
				and type(preferences.automation.save) == "boolean"
				and type(preferences.automation.load) == "boolean"
				and type(preferences.profiles) == "table"
				and #preferences.profiles <= 100
			local seen = {}
			if valid then
				for index, item in preferences.profiles do
					if
						type(index) ~= "number"
						or index % 1 ~= 0
						or index < 1
						or index > #preferences.profiles
						or not profileName(item)
						or seen[item]
					then
						valid = false
						break
					end
					seen[item] = true
				end
			end
			if valid and seen[preferences.selected] then
				state.LegacyPending = preferences.legacyPending == true
				state.Selected, state.Profiles = preferences.selected, table.clone(preferences.profiles)
				state.AutoSave = preferences.automation.save
				state.AutoLoad = preferences.automation.load
			else
				state.Error = "Invalid configuration preferences"
				state.Suspended = true
			end
		end
	end
	task.defer(function()
		if self._destroyed then
			return
		end
		if state.AutoLoad and not state.Suspended and state.IO then
			local loadedAuto = false
			if state.AutoSave then
				local autoSaved, autoIssue = self:_ReadAutoSave(state.Selected)
				if autoIssue then
					state.Error = autoIssue
					state.Suspended = true
				elseif autoSaved ~= nil then
					local ok, failure = self:_ApplySavedConfiguration(state.Selected, autoSaved, false)
					if ok then
						loadedAuto = true
					else
						state.Error = failure
						state.Suspended = true
					end
				end
			end
			if not loadedAuto and not state.Suspended then
				local saved, issue = self:_ReadProfile(state.Selected)
				if issue then
					state.Error = issue
					state.Suspended = true
				elseif saved ~= nil then
					local ok, failure = self:LoadConfiguration(state.Selected)
					if not ok then
						state.Error = failure
						state.Suspended = true
					end
				end
			end
		end
		state.Ready = true
		self:_SyncConfigurationUI(true)
		if state.Error then
			self:Notify({ message = state.Error, duration = 5 })
		end
	end)
end
function Library:_ControlChanged(component: any)
	if component.ConfigKey then
		self:_ConfigurationChanged()
	end
end
function Library:_ConfigurationChanged()
	local state = self.Configuration
	if not state or state.Busy or self._destroyed or not state.Ready then
		return
	end
	state.Dirty = true
	if not state.AutoSave or state.Suspended or not state.IO then
		return
	end
	if state.Timer then
		pcall(task.cancel, state.Timer)
	end
	state.Timer = task.delay(0.65, function()
		state.Timer = nil
		if self._destroyed or not state.AutoSave or state.Suspended then
			return
		end
		local ok, issue = self:_AutoSaveConfiguration()
		if not ok then
			state.Error = issue
			state.Suspended = true
			self:Notify({ message = tostring(issue), duration = 5 })
		end
	end)
end
function Library:_ConfigValue(component: any): any
	local value = component.Value
	if component.BindActive and sameValue(value, component.BindActive.value) then
		value = component.BindActive.previous
	end
	if component.ConfigKind == "color" then
		return { color = value:ToHex(), transparency = component.Transparency }
	end
	return if type(value) == "table" then table.clone(value) else value
end
function Library:_ValidateConfigValue(component: any, value: any): boolean
	local kind = component.ConfigKind
	if kind == "toggle" then
		return type(value) == "boolean"
	end
	if kind == "slider" then
		return finite(value) and value >= component.Minimum and value <= component.Maximum
	end
	if kind == "input" then
		return type(value) == "string" and #value <= (component.MaxLength or 1024)
	end
	if kind == "color" then
		return type(value) == "table"
			and type(value.color) == "string"
			and #value.color == 6
			and value.color:match("^%x+$") ~= nil
			and finite(value.transparency)
			and value.transparency >= 0
			and value.transparency <= 1
	end
	if kind == "dropdown" then
		if not component.Multiple then
			return table.find(component.Options, value) ~= nil
		end
		if type(value) ~= "table" or #value > #component.Options then
			return false
		end
		for key, item in value do
			if
				type(key) ~= "number"
				or key % 1 ~= 0
				or key < 1
				or key > #value
				or not table.find(component.Options, item)
			then
				return false
			end
		end
		return true
	end
	return false
end
function Library:_ApplyConfigValue(component: any, value: any)
	if component.ConfigKind == "color" then
		component:SetTransparency(value.transparency, false)
		component:Set(Color3.fromHex(value.color), true)
	else
		component:Set(value, true, true)
	end
end
function Library:_RegisterConfig(component: any, config: any, kind: string)
	assert(config.persist == nil or type(config.persist) == "boolean", "Control persist must be boolean")
	local state = self.Configuration
	if not state then
		return
	end
	local current = config.parent
	while current and current ~= self.Gui do
		if current:GetAttribute("ConfigExcluded") then
			return
		end
		current = current.Parent
	end
	local key = config.flag
	if key == nil then
		local path = { config.text }
		current = config.parent
		while current and current ~= self.Window do
			local scope = current:GetAttribute("ConfigScope")
			if scope then
				table.insert(path, 1, scope)
			end
			current = current.Parent
		end
		key = table.concat(path, "/")
	end
	assert(type(key) == "string" and #key > 0 and #key <= 256, "Configuration flag must be 1\u{2013}256 bytes")
	assert(not state.Controls[key] or state.Controls[key]._dead, "Duplicate configuration flag: " .. key)
	assert(not state.Excluded[key] or state.Excluded[key]._dead, "Duplicate configuration flag: " .. key)
	Overlays.attach(self, component, config, kind)
	if config.persist == false then
		state.Controls[key] = nil
		state.Excluded[key] = component
		return
	end
	state.Excluded[key] = nil
	component.ConfigKind, component.ConfigKey = kind, key
	component.ConfigDefault = self:_ConfigValue(component)
	state.Controls[key] = component
	local originalSet = component.Set
	component.Set = function(control: any, ...: any)
		originalSet(control, ...)
		if not control._dead then
			self:_ControlChanged(control)
		end
	end
	if kind == "color" then
		local originalTransparency = component.SetTransparency
		component.SetTransparency = function(control: any, ...: any)
			originalTransparency(control, ...)
			if not control._dead then
				self:_ControlChanged(control)
			end
		end
	end
	if state.StoredName == state.Selected and state.Stored[key] ~= nil then
		local saved = state.Stored[key]
		if saved.kind == kind and self:_ValidateConfigValue(component, saved.value) then
			local wasBusy = state.Busy
			state.Busy = true
			local ok, issue = pcall(function()
				self:_ApplyConfigValue(component, saved.value)
				restoreBinds(self, component, saved.bindings)
				if saved.bindings then
					Overlays.refresh(self)
				end
			end)
			state.Busy = wasBusy
			if not ok then
				state.Suspended = true
				state.Error = tostring(issue)
				self:Notify({ message = state.Error, duration = 5 })
			end
		else
			state.Suspended = true
			state.Error = "Invalid configuration value: " .. key
			self:Notify({ message = state.Error, duration = 5 })
		end
	end
end
function Library:Get(flag: string): any
	local component = self.Configuration.Controls[flag]
	if component and not component._dead then
		local value = component.Value
		return if type(value) == "table" then table.clone(value) else value
	end
	return nil
end
function Library:Set(flag: string, value: any): (boolean, string?)
	local component = self.Configuration.Controls[flag]
	if not component or component._dead then
		return false, "Unknown configuration flag: " .. tostring(flag)
	end
	if component.ConfigKind == "color" and typeof(value) == "Color3" then
		value = { color = value:ToHex(), transparency = component.Transparency }
	end
	if not self:_ValidateConfigValue(component, value) then
		return false, "Invalid value for configuration flag: " .. flag
	end
	self:_ApplyConfigValue(component, value)
	return true
end
function Library:ResetDefaults(): (boolean, string?)
	local state = self.Configuration
	if not state or state.Busy then
		return false, "Configuration is unavailable or busy"
	end
	for key, component in state.Controls do
		if not component._dead and not self:_ValidateConfigValue(component, component.ConfigDefault) then
			return false, "Default is no longer available for configuration flag: " .. key
		end
	end
	self:_ReleaseBindings()
	state.Busy = true
	local ok, issue = pcall(function()
		for _, component in state.Controls do
			if not component._dead then
				self:_ApplyConfigValue(component, component.ConfigDefault)
			end
		end
	end)
	state.Busy = false
	self:_ConfigurationChanged()
	if not ok then
		return false, tostring(issue)
	end
	return true
end
function Library:SaveConfiguration(name: string?): (boolean, string?)
	local state = self.Configuration
	if not state then
		return false, "Configuration is not initialized"
	end
	name = name or state.Selected
	if not profileName(name) then
		return false, "Use 1\u{2013}48 letters, digits, spaces, - or _ for a profile name."
	end
	if not table.find(state.Profiles, name) and #state.Profiles >= 100 then
		return false, "Maximum of 100 profiles reached"
	end
	if state.Timer then
		pcall(task.cancel, state.Timer)
		state.Timer = nil
	end
	local values, payload = self:_CollectConfigSnapshot(name)
	local ok, issue = self:_ConfigWrite(state.ProfilesFolder .. "/" .. name .. ".json", payload)
	if not ok then
		return false, issue
	end
	self:_ClearAutoSave()
	if name == state.InitialProfile then
		state.LegacyPending = false
	end
	state.Selected, state.Stored, state.Dirty, state.Suspended, state.StoredName = name, values, false, false, name
	state.Error = nil
	if not table.find(state.Profiles, name) then
		table.insert(state.Profiles, name)
		table.sort(state.Profiles)
	end
	local preferencesOK, preferencesIssue = self:_SaveConfigPreferences()
	self:_SyncConfigurationUI(true)
	return preferencesOK, preferencesIssue
end
function Library:_ApplySavedConfiguration(name: string, saved: any, legacy: boolean?): (boolean, string?)
	local state = self.Configuration
	if not state then
		return false, "Configuration is not initialized"
	end
	if
		type(saved) ~= "table"
		or saved.version ~= 1
		or type(saved.values) ~= "table"
		or (saved.theme ~= "Default" and not findTheme(self._palettes, saved.theme))
		or not self:_ResolveLocale(saved.language)
	then
		return false, "Invalid configuration file"
	end
	local count = 0
	for key, entry in saved.values do
		count += 1
		if
			count > 1000
			or type(key) ~= "string"
			or #key > 256
			or type(entry) ~= "table"
			or type(entry.kind) ~= "string"
		then
			return false, "Invalid configuration values"
		end
		local component = state.Controls[key]
		if
			component
			and not component._dead
			and (entry.kind ~= component.ConfigKind or not self:_ValidateConfigValue(component, entry.value))
		then
			return false, "Invalid configuration value: " .. key
		end
	end
	if state.Timer then
		pcall(task.cancel, state.Timer)
		state.Timer = nil
	end
	local previousSelected, previousStored, previousStoredName = state.Selected, state.Stored, state.StoredName
	state.Selected, state.Stored, state.StoredName = name, saved.values, name
	local controls = table.clone(state.Controls)
	state.Busy = true
	self:_CloseBindings()
	self:_ReleaseBindings()
	self:_CancelSlider()
	self:_CloseDropdown(true)
	local ok, failure = pcall(function()
		self:SetTheme(if saved.theme == "Default" then "Dark" else saved.theme)
		self:SetLocale(saved.language)
		for key, component in controls do
			if not component._dead then
				local entry = saved.values[key]
				if entry then
					self:_ApplyConfigValue(component, entry.value)
				end
				restoreBinds(self, component, entry and entry.bindings)
			end
		end
		Overlays.load(self, saved.overlays)
	end)
	state.Busy = false
	if not ok then
		state.Selected, state.Stored, state.StoredName = previousSelected, previousStored, previousStoredName
		return false, tostring(failure)
	end
	if legacy then
		local copied, copyFailure = self:_ConfigWrite(state.ProfilesFolder .. "/" .. name .. ".json", saved)
		if not copied then
			return false, copyFailure
		end
	end
	if name == state.InitialProfile then
		state.LegacyPending = false
	end
	state.Dirty, state.Suspended, state.Error = false, false, nil
	if not table.find(state.Profiles, name) then
		table.insert(state.Profiles, name)
		table.sort(state.Profiles)
	end
	self:_SyncConfigurationUI(true)
	return true
end
function Library:LoadConfiguration(name: string?): (boolean, string?)
	local state = self.Configuration
	if not state then
		return false, "Configuration is not initialized"
	end
	name = name or state.Selected
	if not profileName(name) then
		return false, "Invalid profile name"
	end
	local saved, issue, legacy = self:_ReadProfile(name)
	if not table.find(state.Profiles, name) and #state.Profiles >= 100 then
		return false, "Maximum of 100 profiles reached"
	end
	if issue then
		return false, issue
	end
	if saved == nil then
		return false, "Profile does not exist: " .. name
	end
	local ok, failure = self:_ApplySavedConfiguration(name, saved, legacy)
	if not ok then
		return false, failure
	end
	self:_ClearAutoSave()
	if state.Ready then
		return self:_SaveConfigPreferences()
	end
	return true
end
function Library:DeleteConfiguration(name: string?): (boolean, string?)
	local state = self.Configuration
	if not state or not state.IO then
		return false, "File storage is unavailable in this environment."
	end
	name = name or state.Selected
	if not profileName(name) then
		return false, "Invalid profile name"
	end
	local path = state.ProfilesFolder .. "/" .. name .. ".json"
	local ok, issue = pcall(function()
		assert(state.IO.isfile(path), "Profile does not exist")
		state.IO.delfile(path)
		assert(not state.IO.isfile(path), "Profile deletion failed")
		for _, suffix in
			{
				".bak",
				".tmp",
			}
		do
			if state.IO.isfile(path .. suffix) then
				state.IO.delfile(path .. suffix)
			end
		end
	end)
	if not ok then
		return false, tostring(issue)
	end
	if state.Timer then
		pcall(task.cancel, state.Timer)
		state.Timer = nil
	end
	local index = table.find(state.Profiles, name)
	if index then
		table.remove(state.Profiles, index)
	end
	if #state.Profiles == 0 then
		state.Profiles = { state.InitialProfile }
	end
	if name == state.InitialProfile then
		state.LegacyPending = false
	end
	if state.Selected == name then
		state.Selected = state.Profiles[1]
		state.Stored = {}
		state.StoredName = nil
		state.Dirty = false
	end
	self:_ClearAutoSave(name)
	self:_SyncConfigurationUI(true)
	return self:_SaveConfigPreferences()
end
function Library:SetAutomation(options: { string }): (boolean, string?)
	local state = self.Configuration
	if not state then
		return false, "Configuration is not initialized"
	end
	for _, item in options do
		assert(item == "Save" or item == "Load", "Invalid automation option")
	end
	state.AutoSave, state.AutoLoad = table.find(options, "Save") ~= nil, table.find(options, "Load") ~= nil
	if state.Timer then
		pcall(task.cancel, state.Timer)
		state.Timer = nil
	end
	if not state.AutoSave then
		self:_ClearAutoSave()
	end
	local ok, issue = self:_SaveConfigPreferences()
	if ok and state.AutoSave and not state.Suspended then
		self:_ConfigurationChanged()
	end
	self:_SyncConfigurationUI(false)
	return ok, issue
end
function Library:_ConfigAction(action: string, name: string?)
	local method = if action == "Save"
		then self.SaveConfiguration
		elseif action == "Load" then self.LoadConfiguration
		else self.DeleteConfiguration
	local ok, issue = method(self, name)
	self:Notify({
		message = if ok then action .. ": " .. (name or self.Configuration.Selected) else tostring(issue),
		duration = 3,
	})
end
function Library:Save(name: string?): (boolean, string?)
	return self:SaveConfiguration(name)
end
function Library:Load(name: string?): (boolean, string?)
	return self:LoadConfiguration(name)
end
function Library:DeleteConfig(name: string?): (boolean, string?)
	return self:DeleteConfiguration(name)
end
function Library:ListConfigs(): { string }
	return if self.Configuration then table.clone(self.Configuration.Profiles) else {}
end
