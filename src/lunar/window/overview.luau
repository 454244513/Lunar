--!nonstrict
function Library:_OverviewTitle()
	local overview = self._overview
	if not overview then
		return
	end
	local title = "Overview"
	for _, tab in self._tabs do
		if
			tab.Name == "Home"
			or tab.Name == "首页"
			or self:_Translate(tab.Name) == localText(self, "Home", "首页")
		then
			title = "Lunar Overview"
			break
		end
	end
	local text = if title == "Overview"
		then localText(self, "Home", "首页")
		else localText(self, title, "Lunar 概览")
	overview.label.Text = text
	if overview.active then
		self:_BindLocale(self.HeaderTitle, "Text", function()
			return text
		end)
		self:_BindLocale(self.HeaderSubtitle, "Text", function()
			return self:_Translate(self.Title) .. " / " .. text
		end)
	end
end

function Library:_LayoutOverview(dimensions)
	local overview = self._overview
	if not overview or not self.ContentScroll then
		return
	end
	local inset = dimensions.ContentPaddingX
	overview.page.Position = UDim2.fromOffset(inset, dimensions.HeaderHeight + dimensions.ContentPaddingTop)
	overview.page.Size = UDim2.new(1, -2 * inset, 1, -dimensions.HeaderHeight - dimensions.ContentPaddingTop)
	overview.button.Size = UDim2.new(1, 0, 0, dimensions.TabHeight)
	local columns = if self.Compact then 2 else 4
	overview.grid.FillDirectionMaxCells = columns
	overview.grid.CellSize = UDim2.new(1 / columns, if columns == 2 then -6 else -9, 0, 100)
	overview.metrics.Size = UDim2.new(1, 0, 0, if columns == 2 then 210 else 100)
	overview.identity.Size = UDim2.new(if self.Compact then 1 else 0.62, -108, 0, 36)
	overview.username.Size = UDim2.new(if self.Compact then 1 else 0.62, -108, 0, 22)
	overview.details.Visible = not self.Compact
end

local function metricIcon(parent, index)
	local tone = if index == 3 then "Success" else "Accent"
	local badge = frame("MetricIcon", parent, UDim2.fromOffset(27, 27), UDim2.fromOffset(12, 12))
	paint(badge, "BackgroundColor3", tone)
	badge.BackgroundTransparency = 0.88
	corner(badge, 7)
	local function mark(x, y, width, height, radius)
		local shape = frame("Mark", badge, UDim2.fromOffset(width, height), UDim2.fromOffset(x, y))
		paint(shape, "BackgroundColor3", tone)
		shape.BackgroundTransparency = 0
		corner(shape, radius)
		return shape
	end
	if index <= 2 then
		local heights = if index == 1 then { 8, 14, 11 } else { 5, 9, 14 }
		for bar, height in heights do
			mark(6 + (bar - 1) * 6, 20 - height, 3, height, 1)
		end
	elseif index == 3 then
		mark(10, 5, 7, 7, 4)
		mark(6, 14, 15, 7, 4)
	else
		local face = mark(6, 6, 15, 15, 8)
		face.BackgroundTransparency = 1
		stroke(face, tone).Thickness = 1.5
		mark(13, 9, 2, 6, 1)
		mark(13, 13, 4, 2, 1)
	end
end

function Library:_InitOverview(gameName)
	self:CreateSidebar({})
	self:CreateContentArea({})
	local overview = { active = true, started = os.time(), values = {}, chips = {} }
	self._overview = overview
	local button = create("TextButton", {
		Name = "LunarOverviewTab",
		Parent = self.Navigation,
		Text = "",
		LayoutOrder = 0,
		AutoButtonColor = false,
		BorderSizePixel = 0,
		BackgroundColor3 = "TabSelected",
	})
	corner(button, 8)
	overview.button = button
	overview.label = label(button, "Label", "", 12, "Text", UDim2.new(1, -34, 1, 0), UDim2.fromOffset(17, 0))
	local marker = frame("Selection", button, UDim2.fromOffset(3, 20), UDim2.new(0, 4, 0.5, -10))
	marker.BackgroundTransparency = 0
	paint(marker, "BackgroundColor3", "Accent")
	corner(marker, 3)
	overview.marker = marker
	local page = create("ScrollingFrame", {
		Name = "LunarOverview",
		Parent = self.Content,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = "Border",
	})
	overview.page = page
	list(page, 14)
	local hero = frame("Identity", page, UDim2.new(1, 0, 0, 166))
	hero.LayoutOrder = 1
	hero.BackgroundTransparency = 0
	hero.BackgroundColor3 = Color3.new(1, 1, 1)
	corner(hero, 12)
	overview.gradient = create("UIGradient", { Parent = hero, Rotation = 18 })
	local avatar = create("ImageLabel", {
		Name = "Avatar",
		Parent = hero,
		Size = UDim2.fromOffset(70, 70),
		Position = UDim2.fromOffset(20, 48),
		BackgroundColor3 = "Control",
		BorderSizePixel = 0,
	})
	corner(avatar, 35)
	stroke(avatar, "Accent")
	overview.avatar = avatar
	overview.greeting =
		label(hero, "Greeting", "", 10, "TextSecondary", UDim2.new(1, -120, 0, 22), UDim2.fromOffset(106, 45))
	overview.identity =
		label(hero, "DisplayName", "", 19, "Text", UDim2.new(0.62, -108, 0, 36), UDim2.fromOffset(106, 66))
	overview.identity.Font = Enum.Font.GothamBold
	local username =
		label(hero, "Username", "", 10, "TextSecondary", UDim2.new(0.62, -108, 0, 22), UDim2.fromOffset(106, 103))
	overview.username = username
	local details = frame("Details", hero, UDim2.new(0.34, -12, 1, 0), UDim2.fromScale(0.66, 0))
	overview.details = details
	overview.clock = label(details, "Time", "—", 16, "Text", UDim2.new(1, -6, 0, 32), UDim2.fromOffset(0, 56))
	local gameLabel = label(
		details,
		"Game",
		gameName or game.Name or self.Title,
		10,
		"TextSecondary",
		UDim2.new(1, -6, 0, 26),
		UDim2.fromOffset(0, 91)
	)
	overview.clock.TextXAlignment = Enum.TextXAlignment.Right
	gameLabel.TextXAlignment = Enum.TextXAlignment.Right
	local metrics = frame("Metrics", page, UDim2.new(1, 0, 0, 100))
	metrics.LayoutOrder = 2
	overview.metrics = metrics
	overview.grid = create(
		"UIGridLayout",
		{ Parent = metrics, CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }
	)
	for index, name in { "FPS", "Ping", "Players", "Session" } do
		local card = frame(name, metrics, UDim2.new())
		card.LayoutOrder = index
		self:_TintSurface(card, "Group")
		paint(card, "BackgroundColor3", "Group")
		corner(card, 12)
		stroke(card, "GroupBorder")
		metricIcon(card, index)
		local caption =
			label(card, "Caption", name, 10, "TextSecondary", UDim2.new(1, -53, 0, 27), UDim2.fromOffset(46, 12))
		local value = label(card, "Value", "—", 18, "Text", UDim2.new(1, -20, 0, 38), UDim2.fromOffset(12, 48))
		value.Font = Enum.Font.GothamBold
		overview.values[index] = { caption = caption, value = value }
	end
	local enabled = frame("Enabled", page, UDim2.new(1, 0, 0, 0))
	enabled.LayoutOrder = 3
	enabled.AutomaticSize = Enum.AutomaticSize.Y
	self:_TintSurface(enabled, "Group")
	paint(enabled, "BackgroundColor3", "Group")
	corner(enabled, 12)
	stroke(enabled, "GroupBorder")
	create("UIPadding", {
		Parent = enabled,
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 14),
	})
	list(enabled, 8)
	local heading = frame("Heading", enabled, UDim2.new(1, 0, 0, 28))
	heading.LayoutOrder = 1
	list(heading, 8, Enum.FillDirection.Horizontal)
	local title = label(heading, "Title", "", 12, "Text", UDim2.fromOffset(0, 28))
	title.AutomaticSize = Enum.AutomaticSize.X
	title.Font = Enum.Font.GothamMedium
	overview.enabledTitle = title
	local badge = label(heading, "Count", "0", 10, "Success", UDim2.fromOffset(26, 28))
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.LayoutOrder = 2
	badge.TextXAlignment = Enum.TextXAlignment.Center
	badge.BackgroundTransparency = 0.88
	paint(badge, "BackgroundColor3", "Success")
	corner(badge, 8)
	overview.count = badge
	overview.tags = frame("Tags", enabled, UDim2.new(1, 0, 0, 0))
	overview.tags.LayoutOrder = 2
	overview.tags.AutomaticSize = Enum.AutomaticSize.Y
	create("UIListLayout", {
		Parent = overview.tags,
		FillDirection = Enum.FillDirection.Horizontal,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
		Wraps = true,
	})
	self:_Connect(button.Activated, function()
		if not self._popup then
			self:_ShowTab(nil)
		end
	end)
	self:_Connect(button.MouseEnter, function()
		if not overview.active then
			button.BackgroundTransparency = 0
		end
	end)
	self:_Connect(button.MouseLeave, function()
		if not overview.active then
			button.BackgroundTransparency = 1
		end
	end)
	self:_PaintOverview()
	self:_ShowTab(nil)
end

function Library:_PaintOverview()
	local overview = self._overview
	if not overview then
		return
	end
	local colors = self._palettes[self.ThemeName]
	overview.gradient.Color = ColorSequence.new(colors.OverviewStart, colors.OverviewEnd)
end

function Library:_RefreshOverview()
	local overview, h = self._overview, self._hud
	updateClock(self, h)
	overview.clock.Text = h.time or "—"
	overview.greeting.Text = localText(self, "Welcome", "欢迎")
	local seconds = math.max(0, os.time() - overview.started)
	local playersOk, players = pcall(function()
		return Players:GetPlayers()
	end)
	local values = {
		h.fps and tostring(h.fps) or "—",
		if h.ping and h.ping ~= "--" then h.ping .. " ms" else "—",
		if playersOk then tostring(#players) else "—",
		string.format("%02d:%02d", math.floor(seconds / 60), seconds % 60),
	}
	for index, item in overview.values do
		item.value.Text = values[index]
		item.caption.Text = localText(
			self,
			({ "FPS", "Latency", "Online", "Session" })[index],
			({ "帧率", "延迟", "在线", "本次时长" })[index]
		)
	end
	local panelOwners = {}
	for _, component in self._components do
		if component.OptionsPanel then
			panelOwners[component.OptionsPanel] = component
		end
	end
	local byPage, totals, count = {}, {}, 0
	for _, component in self._components do
		if component.OverviewToggle and not component._dead and component.Value then
			local node, enabled = component.Row, true
			while node and not node:IsDescendantOf(self.Content) do
				local owner = panelOwners[node]
				if owner then
					enabled = enabled and (not owner.OverviewToggle or owner.Value == true)
					node = owner.Row
				else
					node = node.Parent
				end
			end
			if enabled and node then
				for _, tab in self._tabs do
					if node:IsDescendantOf(tab.Page) then
						local text = self:_Translate(component.OverviewToggle)
						byPage[tab] = byPage[tab] or {}
						table.insert(byPage[tab], text)
						totals[text] = (totals[text] or 0) + 1
						count += 1
						break
					end
				end
			end
		end
	end
	overview.enabledTitle.Text = localText(self, "Enabled", "已开启")
	overview.count.Text = tostring(count)
	local entries, key = {}, {}
	for _, tab in self._tabs do
		for _, text in byPage[tab] or {} do
			local caption = if totals[text] > 1 then text .. " / " .. self:_Translate(tab.Name) else text
			table.insert(entries, { tab = tab, caption = caption })
			table.insert(key, string.format("%q %q", tab.Name, caption))
		end
	end
	local signature = self.Language .. table.concat(key, " ")
	if overview.signature == signature then
		return
	end
	overview.signature = signature
	for _, chip in overview.chips do
		chip:Destroy()
	end
	table.clear(overview.chips)
	if count == 0 then
		table.insert(
			overview.chips,
			label(
				overview.tags,
				"Empty",
				localText(self, "No enabled switches", "暂无已开启的开关"),
				10,
				"TextSecondary",
				UDim2.new(1, 0, 0, 28)
			)
		)
	end
	for index, entry in entries do
		local chip = create("TextButton", {
			Name = "EnabledSwitch",
			Parent = overview.tags,
			LayoutOrder = index,
			Size = UDim2.fromOffset(math.clamp(keyWidth(entry.caption, 10) + 34, 56, 230), 30),
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = "Control",
			BorderSizePixel = 0,
		})
		corner(chip, 8)
		local dot = frame("Status", chip, UDim2.fromOffset(6, 6), UDim2.new(0, 9, 0.5, -3))
		dot.BackgroundTransparency = 0
		paint(dot, "BackgroundColor3", "Success")
		corner(dot, 3)
		label(chip, "Caption", entry.caption, 10, "Text", UDim2.new(1, -27, 1, 0), UDim2.fromOffset(21, 0))
		chip.MouseEnter:Connect(function()
			paint(chip, "BackgroundColor3", "Hover")
		end)
		chip.MouseLeave:Connect(function()
			paint(chip, "BackgroundColor3", "Control")
		end)
		chip.Activated:Connect(function()
			if not self._popup then
				self:SelectTab(entry.tab.Name)
			end
		end)
		table.insert(overview.chips, chip)
	end
end
