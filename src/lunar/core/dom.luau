--!nonstrict
local bindCreatedText: any
local function create(className: string, properties: { [string]: any }?, children: { Instance }?): any
	local instance: any = Instance.new(className)
	local ok, message = pcall(function()
		if className == "TextLabel" or className == "TextButton" or className == "TextBox" then
			instance.Font = Enum.Font.GothamMedium
		end
		if properties then
			for key, value in properties do
				if key ~= "Parent" then
					if not ColorProperties[key] then
						instance[key] = value
					end
				end
			end
		end
		if children then
			for _, child in children do
				child.Parent = instance
			end
		end
		if properties and properties.Parent then
			instance.Parent = properties.Parent
		end
		if properties then
			for key, value in properties do
				if ColorProperties[key] then
					paint(instance, key, value)
				end
			end
		end
	end)
	if not ok then
		instance:Destroy()
		error(tostring(message), 2)
	end
	if bindCreatedText then
		bindCreatedText(instance, className)
	end
	return instance
end
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local Library: any = {}
Library.__index = Library
