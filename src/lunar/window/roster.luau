--!nonstrict
local rosterColors = { Whitelist = Color3.fromRGB(101, 203, 145), Blacklist = Color3.fromRGB(237, 114, 114) }
local rosterLabels = {
	None = "无",
	Whitelist = "白名单",
	Blacklist = "黑名单",
	Online = "在线",
	Offline = "离线",
	["No other players"] = "暂无其他玩家",
	Players = "玩家",
	["No matching players"] = "没有匹配的玩家",
	["Username, display name or UserID"] = "用户名、昵称或 UserID",
}
local function rosterId(player)
	assert(typeof(player) == "Instance" and player:IsA("Player"), "Expected Player")
	return tostring(player.UserId)
end
function Library:GetPlayerStatus(player)
	local id = rosterId(player)
	local entry = self._roster and self._roster.Records[id]
	return if entry then entry.Status else "None"
end
function Library:IsWhitelisted(player)
	return self:GetPlayerStatus(player) == "Whitelist"
end
function Library:IsBlacklisted(player)
	return self:GetPlayerStatus(player) == "Blacklist"
end
function Library:SetPlayerStatus(player, status)
	local roster = assert(self._roster, "Call tab:PlayerList() first")
	local id = rosterId(player)
	assert(id ~= tostring(self.Player.UserId), "Local player is excluded")
	assert(status == "None" or rosterColors[status], "Invalid player status")
	roster.Change(id, status, player)
end
function Library:_CreateRoster(tab, columns, options)
	assert(not self._destroyed and type(options) == "table", "Invalid PlayerList")
	if self._roster then
		assert(self._roster.Tab == tab, "Only one PlayerList per window")
		return self._roster.Handle
	end
	assert(options.callback == nil or type(options.callback) == "function", "Expected callback")
	assert(options.persist == nil or type(options.persist) == "boolean", "Expected persist boolean")
	assert(
		not tab.MainColumn:GetAttribute("NextLayoutOrder") and not tab.OtherColumn:GetAttribute("NextLayoutOrder"),
		"PlayerList needs an empty tab"
	)
	columns.Roster = true
	tab.OtherColumn.Visible = false
	local root = tab.MainColumn
	root.Size = UDim2.new(1, 0, 0, 0)
	columns.MainLayout.Padding = UDim.new(0, 8)
	root:SetAttribute("ConfigExcluded", true)
	root:SetAttribute("LocaleExcluded", true)
	local records, online, cards = {}, {}, {}
	local roster = { Tab = tab, Records = records, Handle = table.freeze({ Tab = tab }) }
	self._roster = roster
	local localId = tostring(self.Player.UserId)
	local config = self.Configuration
	local path = config.Folder .. "/" .. config.InitialProfile .. "/PlayerList.json"
	local persist = options.persist ~= false and config.IO ~= nil
	local function chinese()
		return baseLocale(self.Language) == "zh"
	end
	local function text(key)
		return self:_Translate(key, rosterLabels[key])
	end
	local function storageError(issue)
		persist = false
		self:Notify({ title = "PlayerList", message = tostring(issue):sub(1, 512), duration = 5 })
	end
	if persist then
		local data, issue = self:_ConfigRead(path)
		if issue or (data ~= nil and type(data) ~= "table") then
			storageError(issue or "Invalid PlayerList data")
		elseif data then
			for id, entry in data do
				if
					type(id) ~= "string"
					or not id:match("^%-?%d+$")
					or type(entry) ~= "table"
					or not rosterColors[entry.Status]
					or type(entry.Name) ~= "string"
					or type(entry.DisplayName) ~= "string"
				then
					storageError("Invalid PlayerList record")
					break
				end
				if id ~= localId then
					records[id] = entry
				end
			end
		end
	end
	local writing, dirty = false, false
	local function save()
		if not persist then
			return
		end
		if writing then
			dirty = true
			return
		end
		writing = true
		repeat
			dirty = false
			local ok, issue = self:_ConfigWrite(path, records)
			if not ok then
				if self._roster == roster then
					storageError(issue)
				end
				break
			end
		until not dirty
		writing = false
	end
	local header = frame("RosterHeader", root, UDim2.new(1, 0, 0, 30))
	local heading = label(header, "PlayerCount", "", 12, "TextSecondary", UDim2.new(0.45, -8, 1, 0))
	local search = create("TextBox", {
		Name = "PlayerSearch",
		Parent = header,
		Size = UDim2.new(0.55, 0, 1, 0),
		Position = UDim2.fromScale(0.45, 0),
		BackgroundColor3 = "Control",
		BorderSizePixel = 0,
		Font = Enum.Font.GothamMedium,
		TextSize = 11 * Theme.Sizes.FontScale,
		TextColor3 = "Text",
		PlaceholderColor3 = "TextMuted",
		Text = "",
		ClearTextOnFocus = false,
		ClipsDescendants = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	corner(search, 4)
	stroke(search, "Border")
	create("UIPadding", { Parent = search, PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) })
	self:_BindLocale(search, "PlaceholderText", function()
		return text("Username, display name or UserID")
	end)
	local empty = label(root, "EmptyRoster", "", 12, "TextMuted", UDim2.new(1, 0, 0, 80))
	empty.TextXAlignment = Enum.TextXAlignment.Center
	local count, serial, matched, query = 0, 0, 0, ""
	local function updateCount()
		empty.Visible = matched == 0
		self:_BindLocale(empty, "Text", function()
			return text(if query == "" then "No other players" else "No matching players")
		end)
		self:_BindLocale(heading, "Text", function()
			return text("Players") .. "  ·  " .. (if query == "" then "" else matched .. "/") .. count
		end)
	end
	local function filterCard(id, card)
		local visible = query == ""
			or string.find(id, query, 1, true) ~= nil
			or string.find(string.lower(card.Username.Text), query, 1, true) ~= nil
			or string.find(string.lower(card.Display.Text), query, 1, true) ~= nil
		if visible ~= card.Matched then
			matched += if visible then 1 else -1
			card.Matched = visible
		end
		card.Frame.Visible = visible
	end
	self:_Connect(search:GetPropertyChangedSignal("Text"), function()
		query = string.lower(string.match(search.Text, "^%s*(.-)%s*$"))
		for id, card in cards do
			filterCard(id, card)
		end
		updateCount()
	end)
	local function render(id)
		local current, entry, card = online[id], records[id], cards[id]
		local status = if entry then entry.Status else "None"
		if not current and status ~= "Blacklist" then
			if card then
				cards[id] = nil
				local index = table.find(self._components, card.Menu)
				if index then
					table.remove(self._components, index)
				end
				card.Menu:Destroy()
				card.Frame:Destroy()
				count -= 1
				if card.Matched then
					matched -= 1
				end
				updateCount()
			end
			return
		end
		if not card then
			serial += 1
			local row = frame("Player_" .. id, root, UDim2.new(1, 0, 0, 64))
			row.BackgroundTransparency = 0
			paint(row, "BackgroundColor3", "Group")
			corner(row, Theme.Radius.Group)
			stroke(row, "Border")
			local avatar = create("ImageLabel", {
				Name = "Avatar",
				Parent = row,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(44, 44),
				Position = UDim2.fromOffset(10, 10),
				Image = "rbxthumb://type=AvatarHeadShot&id=" .. id .. "&w=150&h=150",
				ScaleType = Enum.ScaleType.Crop,
			})
			corner(avatar, 9)
			local display = label(row, "DisplayName", "", 12, "Text", UDim2.fromOffset(0, 25), UDim2.fromOffset(66, 7))
			local username =
				label(row, "Username", "", 10, "TextSecondary", UDim2.new(0.825, -81, 0, 22), UDim2.fromOffset(66, 34))
			local presence = label(row, "Presence", "", 9, "TextMuted", UDim2.fromOffset(0, 22))
			presence.AutomaticSize = Enum.AutomaticSize.X
			presence.TextTruncate = Enum.TextTruncate.None
			presence.TextXAlignment = Enum.TextXAlignment.Center
			presence.BackgroundTransparency = 0.9
			presence.AnchorPoint = Vector2.new(0, 0.5)
			create("UIPadding", { Parent = presence, PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) })
			corner(presence, 4)
			local slot = frame("Status", row, UDim2.new(0.175, -5, 1, 0), UDim2.new(0.825, -5, 0, 0))
			local menu = self:CreateDropdown({
				parent = slot,
				text = "",
				persist = false,
				options = { "None", "Whitelist", "Blacklist" },
				default = status,
				optionColors = rosterColors,
				callback = function(value)
					if self._roster == roster and cards[id] == card then
						roster.Change(id, value, online[id])
					end
				end,
			})
			menu.StatusText = text
			local function positionTag()
				local scale = guiScale(row)
				local available =
					math.max(0, math.floor((row.AbsoluteSize.X * 0.825 - presence.AbsoluteSize.X) / scale) - 89)
				display.Size = UDim2.fromOffset(available, 25)
				local nameWidth = math.min(available, math.ceil(display.TextBounds.X / scale))
				presence.Position = UDim2.fromOffset(74 + nameWidth, 19.5)
			end
			menu:Connect(row:GetPropertyChangedSignal("AbsoluteSize"), positionTag)
			menu:Connect(presence:GetPropertyChangedSignal("AbsoluteSize"), positionTag)
			menu:Connect(display:GetPropertyChangedSignal("TextBounds"), positionTag)
			menu.Resize = function()
				positionTag()
				menu.Row.Size = UDim2.fromScale(1, 1)
				menu.Trigger.Size =
					UDim2.new(1, 0, 0, if self.Compact then Theme.Mobile.InputHeight else Theme.Sizes.InputHeight)
			end
			menu.Resize()
			card = {
				Frame = row,
				Menu = menu,
				Display = display,
				Username = username,
				Presence = presence,
				Order = serial,
				Matched = false,
			}
			cards[id] = card
			count += 1
		end
		local info = current or entry
		card.Display.Text = info.DisplayName
		card.Username.Text = "@" .. info.Name
		filterCard(id, card)
		updateCount()
		card.Frame.LayoutOrder = card.Order + (if current then 0 else 1000000)
		local tint = if current then "Success" else "TextMuted"
		paint(card.Presence, "TextColor3", tint)
		paint(card.Presence, "BackgroundColor3", tint)
		self:_BindLocale(card.Presence, "Text", function()
			return text(if online[id] then "Online" else "Offline")
		end)
		card.Menu:Set(status, false)
	end
	function roster.Change(id, status, player)
		local old = if records[id] then records[id].Status else "None"
		if status == old then
			return
		end
		local info = online[id] or records[id] or player
		records[id] = if status == "None"
			then nil
			else { Name = info.Name, DisplayName = info.DisplayName, Status = status }
		render(id)
		save()
		invoke(options.callback, online[id] or player, status, old, tonumber(id))
	end
	local function notify(player, joined)
		local suffix = if chinese()
			then (if joined then " 加入了服务器。" else " 离开了服务器。")
			else (if joined then " joined the server." else " left the server.")
		self:Notify({
			title = text("Blacklist"),
			message = player.DisplayName .. " (@" .. player.Name .. ")" .. suffix,
			duration = 5,
		})
	end
	local function join(player, initial)
		local id = rosterId(player)
		if self._roster ~= roster or id == localId or online[id] == player then
			return
		end
		local entry = records[id]
		local wasOnline = online[id] ~= nil
		online[id] = player
		local changed = entry and (entry.Name ~= player.Name or entry.DisplayName ~= player.DisplayName)
		if changed then
			entry.Name, entry.DisplayName = player.Name, player.DisplayName
		end
		render(id)
		if not initial and not wasOnline and entry and entry.Status == "Blacklist" then
			notify(player, true)
		end
		if changed and not initial then
			save()
		end
		return changed
	end
	self:_Connect(Players.PlayerAdded, function(player)
		join(player, false)
	end)
	self:_Connect(Players.PlayerRemoving, function(player)
		local id = rosterId(player)
		if self._roster ~= roster or online[id] ~= player then
			return
		end
		online[id] = nil
		render(id)
		if records[id] and records[id].Status == "Blacklist" then
			notify(player, false)
		end
	end)
	local changed = false
	for _, player in Players:GetPlayers() do
		if join(player, true) then
			changed = true
		end
	end
	for id, entry in records do
		if entry.Status == "Blacklist" and not online[id] then
			render(id)
		end
	end
	if changed then
		save()
	end
	updateCount()
	return roster.Handle
end
