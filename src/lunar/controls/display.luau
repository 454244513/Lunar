--!nonstrict
function Library:CreateDivider(config: { parent: Instance }): Frame
	assert(type(config) == "table", "CreateDivider expects a configuration table")
	local parent = config.parent
	local row = self:_Row(parent, "DividerRow", 1)
	local line = frame("Line", row, UDim2.new(1, 0, 0, 1))
	paint(line, "BackgroundColor3", "Stroke")
	line.BackgroundTransparency = 0
	return row
end
function Library:CreateText(config: { parent: Instance, text: string, color: Color3? }): TextLabel
	assert(type(config) == "table", "CreateText expects a configuration table")
	local parent, text, color = config.parent, config.text, config.color
	local row = self:_Row(parent, "TextRow", 0)
	row.AutomaticSize = Enum.AutomaticSize.Y
	local textLabel = label(row, "Text", text, 12, color or "TextSecondary", UDim2.new(1, 0, 0, 0))
	textLabel.AutomaticSize = Enum.AutomaticSize.Y
	textLabel.TextWrapped = true
	textLabel.TextTruncate = Enum.TextTruncate.None
	return textLabel
end
function Library:CreateTag(config: { parent: Instance, text: string, color: Color3? }): TextLabel
	assert(type(config) == "table", "CreateTag expects a configuration table")
	local parent, text, color = config.parent, config.text, config.color
	local row = self:_Row(parent, "TagRow", 22)
	local tag = label(row, "Tag", text, 9, color or "Accent", UDim2.new(0, 0, 0, 22))
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.TextXAlignment = Enum.TextXAlignment.Center
	tag.TextTruncate = Enum.TextTruncate.None
	paint(tag, "BackgroundColor3", color or "Accent")
	tag.BackgroundTransparency = 0.9
	create("UIPadding", { Parent = tag, PaddingLeft = UDim.new(0, 7), PaddingRight = UDim.new(0, 7) })
	corner(tag, 4)
	return tag
end
