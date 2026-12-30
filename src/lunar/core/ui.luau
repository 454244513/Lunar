--!nonstrict
local function frame(name: string, parent: Instance, size: UDim2, position: UDim2?): Frame
	return create("Frame", {
		Name = name,
		Parent = parent,
		Size = size,
		Position = position or UDim2.new(),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	})
end
local function corner(parent: Instance, radius: number)
	return create("UICorner", { Parent = parent, CornerRadius = UDim.new(0, radius) })
end
local function shadowLayers(parent: Instance)
	for spread = 8, 1, -1 do
		local shadow = frame(
			"ShadowLayer",
			parent,
			UDim2.new(1, -24 + 2 * spread, 1, -24 + 2 * spread),
			UDim2.fromOffset(12 - spread, 12 - spread)
		)
		shadow.BackgroundColor3 = Color3.new(0, 0, 0)
		local falloff = 1 - spread / 9
		shadow.BackgroundTransparency = 1 - 0.08 * falloff * falloff
		corner(shadow, Theme.Radius.Window + spread)
	end
end
local function checkerboard(parent: GuiObject, columns: number, rows: number)
	paint(parent, "BackgroundColor3", "CheckerDark")
	parent.BackgroundTransparency = 0
	for y = 0, rows - 1 do
		for x = 0, columns - 1 do
			if (x + y) % 2 == 0 then
				local tile = frame(
					"Checker",
					parent,
					UDim2.fromScale(1 / columns, 1 / rows),
					UDim2.fromScale(x / columns, y / rows)
				)
				paint(tile, "BackgroundColor3", "CheckerLight")
				tile.BackgroundTransparency = 0
			end
		end
	end
end
local function stroke(parent: Instance, color: Color3 | string)
	return create("UIStroke", {
		Parent = parent,
		Color = color,
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
	})
end
