--!nonstrict
local iconRegistry = {
	house = "rbxassetid://93364949241311",
	["lucide:house"] = "rbxassetid://93364949241311",
}

local assetIcon = __LunarPure.assetIcon

function Library:RegisterIcons(namespace, icons)
	assert(type(namespace) == "string" and namespace:match("^[%w_-]+$"), "Invalid icon namespace")
	assert(type(icons) == "table", "Expected an icon table")
	local entries = {}
	for name, value in icons do
		assert(type(name) == "string" and name:match("^[%w_-]+$"), "Invalid icon name")
		local image = assetIcon(value)
		assert(image, "Invalid image asset for icon: " .. name)
		entries[namespace .. ":" .. name] = image
	end
	for name, image in entries do
		iconRegistry[name] = image
	end
end

local function resolveIcon(value)
	if value == nil then
		return nil
	end
	local image = assetIcon(value) or iconRegistry[value]
	assert(image, "Unknown icon: " .. tostring(value))
	return image
end

local function addIcon(caption, image, color)
	if not image then
		return
	end
	local size, inset = 14, 20
	create("UIPadding", { Parent = caption, PaddingLeft = UDim.new(0, inset) })
	create("ImageLabel", {
		Name = "Icon",
		Parent = caption,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -inset, 0.5, 0),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		Image = image,
		ImageColor3 = color,
		ScaleType = Enum.ScaleType.Fit,
		ZIndex = caption.ZIndex,
	})
end

local function label(
	parent: Instance,
	name: string,
	text: string,
	size: number,
	color: Color3 | string,
	dimensions: UDim2,
	position: UDim2?
): TextLabel
	return create("TextLabel", {
		Name = name,
		Parent = parent,
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = size * Theme.Sizes.FontScale,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = dimensions,
		Position = position or UDim2.new(),
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
end
local function list(parent: Instance, gap: number, direction: Enum.FillDirection?): UIListLayout
	return create("UIListLayout", {
		Parent = parent,
		Padding = UDim.new(0, gap),
		FillDirection = direction or Enum.FillDirection.Vertical,
		SortOrder = Enum.SortOrder.LayoutOrder,
		VerticalAlignment = Enum.VerticalAlignment.Top,
	})
end
