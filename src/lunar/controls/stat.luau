--!nonstrict
function Library:CreateStat(config: {
	parent: Instance,
	text: string,
	default: number,
	prefix: string?,
	suffix: string?,
	compact: boolean?,
	display: string?,
}): any
	assert(type(config) == "table", "CreateStat expects a configuration table")
	assert(finite(config.default), "Stat default must be finite")
	assert(config.prefix == nil or type(config.prefix) == "string", "Stat prefix must be a string")
	assert(config.suffix == nil or type(config.suffix) == "string", "Stat suffix must be a string")
	assert(
		config.display == nil or config.display == "value" or config.display == "change",
		"Stat display must be value or change"
	)
	local row = self:_Row(config.parent, "StatRow", if config.compact then 58 else 72)
	row.Size = UDim2.new(1, 0, 0, if config.compact then 58 else 72)
	label(row, "Label", config.text, 11, "TextSecondary", UDim2.new(1, 0, 0, 24))
	local valueLabel = label(row, "Value", "", 14, "Text", UDim2.new(0.7, 0, 0, 28), UDim2.fromOffset(0, 26))
	local deltaLabel = label(row, "Change", "", 11, "TextSecondary", UDim2.new(0.3, 0, 0, 28), UDim2.new(0.7, 0, 0, 26))
	deltaLabel.TextXAlignment = Enum.TextXAlignment.Right
	deltaLabel.Visible = config.display ~= "value"
	local component = self:_Component(row)
	component.Value = config.default
	component.Baseline = config.default
	component.Change = 0
	local function render()
		valueLabel.Text = (config.prefix or "") .. string.format("%.15g", component.Value) .. (config.suffix or "")
		deltaLabel.Text = string.format("%+.15g", component.Change) .. (config.suffix or "")
		paint(
			deltaLabel,
			"TextColor3",
			if component.Change < 0 then "Danger" elseif component.Change > 0 then "Success" else "TextSecondary"
		)
	end
	function component:Set(value: number)
		assert(finite(value), "Stat value must be finite")
		if self._dead then
			return
		end
		self.Value = value
		self.Change = value - self.Baseline
		render()
	end
	function component:ResetBaseline(value: number?)
		value = if value == nil then self.Value else value
		assert(finite(value), "Stat baseline must be finite")
		if self._dead then
			return
		end
		self.Baseline = value
		self:Set(value)
	end
	render()
	return component
end
