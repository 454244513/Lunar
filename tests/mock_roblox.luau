--!nonstrict

local serde = require("@lune/serde")

local Mock = {}

local function makeColor3(r: number, g: number, b: number)
	local self = { R = r, G = g, B = b }
	return setmetatable(self, {
		__type = "Color3",
		__eq = function(a, c)
			return math.abs(a.R - c.R) < 1e-4 and math.abs(a.G - c.G) < 1e-4 and math.abs(a.B - c.B) < 1e-4
		end,
		__index = {
			ToHSV = function(c)
				local maxC = math.max(c.R, c.G, c.B)
				local minC = math.min(c.R, c.G, c.B)
				local delta = maxC - minC
				local h = 0
				if delta > 0 then
					if maxC == c.R then
						h = ((c.G - c.B) / delta) % 6
					elseif maxC == c.G then
						h = (c.B - c.R) / delta + 2
					else
						h = (c.R - c.G) / delta + 4
					end
					h /= 6
				end
				local s = if maxC == 0 then 0 else delta / maxC
				return h, s, maxC
			end,
			ToHex = function(c)
				return string.format(
					"%02x%02x%02x",
					math.clamp(math.floor(c.R * 255 + 0.5), 0, 255),
					math.clamp(math.floor(c.G * 255 + 0.5), 0, 255),
					math.clamp(math.floor(c.B * 255 + 0.5), 0, 255)
				)
			end,
			Lerp = function(c, goal, alpha)
				return makeColor3(
					c.R + (goal.R - c.R) * alpha,
					c.G + (goal.G - c.G) * alpha,
					c.B + (goal.B - c.B) * alpha
				)
			end,
		},
	})
end

local Color3 = {
	new = function(r, g, b)
		return makeColor3(r or 0, g or 0, b or 0)
	end,
	fromRGB = function(r, g, b)
		return makeColor3((r or 0) / 255, (g or 0) / 255, (b or 0) / 255)
	end,
	fromHSV = function(h, s, v)
		local i = math.floor(h * 6)
		local f = h * 6 - i
		local p = v * (1 - s)
		local q = v * (1 - f * s)
		local t = v * (1 - (1 - f) * s)
		local m = i % 6
		if m == 0 then
			return makeColor3(v, t, p)
		elseif m == 1 then
			return makeColor3(q, v, p)
		elseif m == 2 then
			return makeColor3(p, v, t)
		elseif m == 3 then
			return makeColor3(p, q, v)
		elseif m == 4 then
			return makeColor3(t, p, v)
		end
		return makeColor3(v, p, q)
	end,
	fromHex = function(hex)
		local clean = string.gsub(hex, "^#", "")
		local r = tonumber(string.sub(clean, 1, 2), 16) or 0
		local g = tonumber(string.sub(clean, 3, 4), 16) or 0
		local b = tonumber(string.sub(clean, 5, 6), 16) or 0
		return makeColor3(r / 255, g / 255, b / 255)
	end,
}

local function makeUDim(scale, offset)
	return setmetatable({ Scale = scale or 0, Offset = offset or 0 }, { __type = "UDim" })
end

local UDim = { new = makeUDim }

local function makeUDim2(xs, xo, ys, yo)
	return setmetatable({
		X = makeUDim(xs, xo),
		Y = makeUDim(ys, yo),
	}, {
		__type = "UDim2",
		__add = function(a, b)
			return makeUDim2(
				a.X.Scale + b.X.Scale,
				a.X.Offset + b.X.Offset,
				a.Y.Scale + b.Y.Scale,
				a.Y.Offset + b.Y.Offset
			)
		end,
		__sub = function(a, b)
			return makeUDim2(
				a.X.Scale - b.X.Scale,
				a.X.Offset - b.X.Offset,
				a.Y.Scale - b.Y.Scale,
				a.Y.Offset - b.Y.Offset
			)
		end,
	})
end

local UDim2 = {
	new = makeUDim2,
	fromOffset = function(x, y)
		return makeUDim2(0, x or 0, 0, y or 0)
	end,
	fromScale = function(x, y)
		return makeUDim2(x or 0, 0, y or 0, 0)
	end,
}

local function makeVector2(x, y)
	local self = { X = x or 0, Y = y or 0 }
	self.Magnitude = math.sqrt(self.X * self.X + self.Y * self.Y)
	return setmetatable(self, {
		__type = "Vector2",
		__add = function(a, b)
			return makeVector2(a.X + b.X, a.Y + b.Y)
		end,
		__sub = function(a, b)
			return makeVector2(a.X - b.X, a.Y - b.Y)
		end,
		__mul = function(a, b)
			if type(b) == "number" then
				return makeVector2(a.X * b, a.Y * b)
			end
			return makeVector2(a.X * b.X, a.Y * b.Y)
		end,
	})
end

local Vector2 = {
	new = makeVector2,
	zero = makeVector2(0, 0),
}

local Enum = setmetatable({}, {
	__index = function(self, enumName)
		local enumType
		enumType = setmetatable({}, {
			__type = "Enum",
			__index = function(t, itemName)
				local item = setmetatable({ Name = itemName, EnumType = enumType, Value = 0 }, { __type = "EnumItem" })
				rawset(t, itemName, item)
				return item
			end,
		})
		rawset(self, enumName, enumType)
		return enumType
	end,
})

function Mock.createEnv()
	local liveConnections = 0
	local guidCounter = 0

	local function makeSignal()
		local listeners = {}
		local signal = {}
		function signal:Connect(callback)
			local connection = { Connected = true }
			listeners[connection] = callback
			liveConnections += 1
			function connection:Disconnect()
				if self.Connected then
					self.Connected = false
					listeners[self] = nil
					liveConnections -= 1
				end
			end
			return connection
		end
		function signal:Once(callback)
			local conn
			conn = self:Connect(function(...)
				conn:Disconnect()
				callback(...)
			end)
			return conn
		end
		function signal:Fire(...)
			local snapshot = {}
			for conn, fn in listeners do
				table.insert(snapshot, { conn = conn, fn = fn })
			end
			for _, entry in snapshot do
				if entry.conn.Connected then
					entry.fn(...)
				end
			end
		end
		function signal:DisconnectAll()
			for conn in listeners do
				conn:Disconnect()
			end
		end
		return signal
	end

	local function createInstance(className, parent)
		local props = {
			ClassName = className,
			Name = className,
			Text = "",
			PlaceholderText = "",
			Visible = true,
			Active = true,
			AbsoluteSize = if className == "ScreenGui" then makeVector2(1280, 720) else makeVector2(200, 40),
			AbsolutePosition = makeVector2(0, 0),
			Scale = 1,
			Value = 0,
			TextBounds = makeVector2(40, 14),
			CanvasSize = makeUDim2(0, 0, 0, 0),
			AbsoluteCanvasSize = makeVector2(200, 200),
		}
		local attributes = {}
		local children = {}
		local signals = {}
		local propSignals = {}
		local attrSignals = {}
		local inst

		local function getSignal(name)
			if not signals[name] then
				signals[name] = makeSignal()
			end
			return signals[name]
		end

		local methods = {}
		function methods:GetChildren()
			return table.clone(children)
		end
		function methods:GetDescendants()
			local out = {}
			for _, child in children do
				table.insert(out, child)
				for _, desc in child:GetDescendants() do
					table.insert(out, desc)
				end
			end
			return out
		end
		function methods:FindFirstChild(name, recursive)
			for _, child in children do
				if child.Name == name then
					return child
				end
				if recursive then
					local found = child:FindFirstChild(name, true)
					if found then
						return found
					end
				end
			end
			return nil
		end
		function methods:FindFirstChildWhichIsA(targetClass)
			for _, child in children do
				if child.ClassName == targetClass then
					return child
				end
			end
			return nil
		end
		function methods:IsDescendantOf(ancestor)
			local cur = props.Parent
			while cur do
				if cur == ancestor then
					return true
				end
				cur = cur.Parent
			end
			return false
		end
		function methods:IsA(targetClass)
			return className == targetClass
				or targetClass == "Instance"
				or (
					targetClass == "GuiObject"
					and (
						className == "Frame"
						or className == "TextLabel"
						or className == "TextButton"
						or className == "TextBox"
						or className == "ImageLabel"
						or className == "ImageButton"
						or className == "ScrollingFrame"
						or className == "CanvasGroup"
					)
				)
		end
		function methods:GetAttribute(name)
			return attributes[name]
		end
		function methods:SetAttribute(name, value)
			attributes[name] = value
			if attrSignals[name] then
				attrSignals[name]:Fire()
			end
		end
		function methods:GetAttributes()
			return table.clone(attributes)
		end
		function methods:GetAttributeChangedSignal(name)
			if not attrSignals[name] then
				attrSignals[name] = makeSignal()
			end
			return attrSignals[name]
		end
		function methods:GetPropertyChangedSignal(name)
			if not propSignals[name] then
				propSignals[name] = makeSignal()
			end
			return propSignals[name]
		end
		function methods:ReleaseFocus() end
		function methods:CaptureFocus() end
		function methods:IsFocused()
			return false
		end
		function methods:ClearAllChildren()
			for _, child in table.clone(children) do
				child:Destroy()
			end
		end
		function methods:Destroy()
			getSignal("Destroying"):Fire()
			for _, sig in signals do
				sig:DisconnectAll()
			end
			for _, sig in propSignals do
				sig:DisconnectAll()
			end
			for _, sig in attrSignals do
				sig:DisconnectAll()
			end
			for _, child in table.clone(children) do
				child:Destroy()
			end
			if props.Parent then
				local parentChildren = rawget(props.Parent, "__children")
				if parentChildren then
					local idx = table.find(parentChildren, inst)
					if idx then
						table.remove(parentChildren, idx)
					end
				end
				props.Parent = nil
			end
		end

		inst = setmetatable({ __children = children }, {
			__type = "Instance",
			__index = function(_, key)
				if methods[key] ~= nil then
					return methods[key]
				end
				if
					key == "Destroying"
					or key == "Activated"
					or key == "MouseButton1Click"
					or key == "MouseButton1Down"
					or key == "InputBegan"
					or key == "InputChanged"
					or key == "InputEnded"
					or key == "FocusLost"
					or key == "Focused"
					or key == "MouseEnter"
					or key == "MouseLeave"
					or key == "ChildAdded"
					or key == "ChildRemoved"
				then
					return getSignal(key)
				end
				if props[key] ~= nil then
					return props[key]
				end
				for _, child in children do
					if child.Name == key then
						return child
					end
				end
				return nil
			end,
			__newindex = function(_, key, value)
				if key == "Parent" then
					local oldParent = props.Parent
					if oldParent then
						local oldChildren = rawget(oldParent, "__children")
						if oldChildren then
							local idx = table.find(oldChildren, inst)
							if idx then
								table.remove(oldChildren, idx)
							end
						end
					end
					props.Parent = value
					if value then
						local newChildren = rawget(value, "__children")
						if newChildren then
							table.insert(newChildren, inst)
						end
					end
				else
					props[key] = value
				end
				if propSignals[key] then
					propSignals[key]:Fire()
				end
			end,
		})

		if parent then
			inst.Parent = parent
		end
		return inst
	end

	local guiRoot = createInstance("Folder")
	guiRoot.Name = "GetHuiRoot"

	local localPlayer = createInstance("Player")
	localPlayer.Name = "TestPlayer"
	localPlayer.DisplayName = "Test Player"
	localPlayer.UserId = 123456

	local services = {
		Players = {
			LocalPlayer = localPlayer,
			GetPlayers = function()
				return { localPlayer }
			end,
			PlayerAdded = makeSignal(),
			PlayerRemoving = makeSignal(),
		},
		UserInputService = {
			TouchEnabled = false,
			MouseEnabled = true,
			InputBegan = makeSignal(),
			InputChanged = makeSignal(),
			InputEnded = makeSignal(),
			WindowFocusReleased = makeSignal(),
			TextBoxFocused = makeSignal(),
			TextBoxFocusReleased = makeSignal(),
			GetPropertyChangedSignal = function()
				return makeSignal()
			end,
			GetFocusedTextBox = function()
				return nil
			end,
			GetMouseLocation = function()
				return makeVector2(100, 100)
			end,
			IsKeyDown = function()
				return false
			end,
		},
		RunService = {
			RenderStepped = makeSignal(),
			Heartbeat = makeSignal(),
			IsClient = function()
				return true
			end,
			IsStudio = function()
				return false
			end,
			BindToRenderStep = function() end,
			UnbindFromRenderStep = function() end,
		},
		TweenService = {
			Create = function(_, instance, _, goals)
				local completed = makeSignal()
				return {
					Completed = completed,
					Play = function()
						if goals then
							for key, value in goals do
								instance[key] = value
							end
						end
						completed:Fire(Enum.PlaybackState.Completed)
					end,
					Cancel = function() end,
					Destroy = function()
						completed:DisconnectAll()
					end,
				}
			end,
		},
		GuiService = {
			ReducedMotionEnabled = false,
			GetGuiInset = function()
				return makeVector2(0, 0), makeVector2(0, 0)
			end,
		},
		TextService = {
			GetTextSize = function(_, text, size)
				return makeVector2(#tostring(text or "") * (size or 12) * 0.55, (size or 12) * 1.2)
			end,
		},
		HttpService = {
			GenerateGUID = function()
				guidCounter += 1
				return "lunar-test-guid-" .. tostring(guidCounter)
			end,
			JSONEncode = function(_, value)
				return serde.encode("json", value)
			end,
			JSONDecode = function(_, text)
				return serde.decode("json", text)
			end,
		},
		LocalizationService = {
			RobloxLocaleId = "en-us",
			GetPropertyChangedSignal = function()
				return makeSignal()
			end,
		},
		Stats = {
			FindFirstChild = function()
				return nil
			end,
		},
	}

	local game = {
		PlaceId = 10001,
		GetService = function(_, name)
			return services[name] or createInstance(name)
		end,
	}

	local taskLib = {
		spawn = function(fn, ...)
			fn(...)
			return {}
		end,
		defer = function(fn, ...)
			fn(...)
			return {}
		end,
		delay = function(_, fn)
			return { fn = fn }
		end,
		cancel = function() end,
		wait = function()
			return 0
		end,
	}

	local customTypeof = function(value)
		if type(value) == "table" then
			local mt = getmetatable(value)
			if mt and mt.__type then
				return mt.__type
			end
		end
		return typeof(value)
	end

	local env = setmetatable({
		Color3 = Color3,
		UDim = UDim,
		UDim2 = UDim2,
		Vector2 = Vector2,
		TweenInfo = {
			new = function(...)
				return { ... }
			end,
		},
		ColorSequence = {
			new = function(...)
				return { Keypoints = { ... } }
			end,
		},
		ColorSequenceKeypoint = {
			new = function(t, c)
				return { Time = t, Value = c }
			end,
		},
		NumberSequence = {
			new = function(...)
				return { Keypoints = { ... } }
			end,
		},
		NumberSequenceKeypoint = {
			new = function(t, v)
				return { Time = t, Value = v }
			end,
		},
		Enum = Enum,
		Instance = { new = createInstance },
		game = game,
		task = taskLib,
		typeof = customTypeof,
		gethui = function()
			return guiRoot
		end,
	}, { __index = _G })

	return {
		env = env,
		Color3 = Color3,
		getLiveConnectionCount = function()
			return liveConnections
		end,
		createMemoryStorage = function()
			local files = {}
			local folders = {}
			return {
				files = files,
				isfile = function(path)
					return files[path] ~= nil
				end,
				readfile = function(path)
					assert(files[path] ~= nil, "Missing file: " .. path)
					return files[path]
				end,
				writefile = function(path, content)
					files[path] = content
				end,
				isfolder = function(path)
					return folders[path] == true
				end,
				makefolder = function(path)
					folders[path] = true
				end,
				delfile = function(path)
					files[path] = nil
				end,
				listfiles = function(folder)
					local out = {}
					local prefix = folder .. "/"
					for filePath in files do
						if string.sub(filePath, 1, #prefix) == prefix then
							table.insert(out, filePath)
						end
					end
					table.sort(out)
					return out
				end,
			}
		end,
	}
end

return Mock
