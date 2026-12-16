-- RIVALS KIT :: control deck
-- Version 1.2.3
-- Menu: RightShift  |  ESP boxes, aim assist, silent aim, click scanner
-- Pure ScreenGui overlay + render kit boxes. No Drawing required.

local VERSION = "v1.2.3"

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local VirtualUser = game:GetService("VirtualUser")

local LocalPlayer = Players.LocalPlayer
local mouse = LocalPlayer:GetMouse()

local typeof = typeof or type
if not math.round then
	math.round = function(x)
		return math.floor(x + 0.5)
	end
end

----------------------------------------------------------------------
-- Terminal: in-game log ring buffer
----------------------------------------------------------------------
local LOG_MAX = 140
local logLines = {}

local function log(kind, message)
	local stamp = os.date("%H:%M:%S")
	logLines[#logLines + 1] = {
		time = stamp,
		kind = kind or "info",
		text = tostring(message),
	}
	while #logLines > LOG_MAX do
		table.remove(logLines, 1)
	end
	print(string.format("[RivalsKit %s] %s", stamp, message))
end

log("ok", "boot " .. VERSION)

----------------------------------------------------------------------
-- Config
----------------------------------------------------------------------
local DEFAULTS = {
	-- Visuals
	esp = true,
	boxes = true,
	names = true,
	distance = true,
	health = true,
	chams = false,
	fullbright = false,
	fovcircle = true,
	tracer = true,
	watermark = true,
	stats = true,
	max_dist = 500,
	bots = true,

	-- Aim assist (best out-of-the-box setup: always-on hard lock)
	aim = true,
	aim_key = "always",
	aim_mode = "hold",
	aim_fov = 180,
	aim_smooth = 30,
	aim_maxspeed = 1200,
	aim_prediction = 0.04,

	-- Silent aim
	silent = true,
	silent_mode = "auto",
	silent_fov = 250,
	silent_wallcheck = false,
	hitbox = false,
	teamcheck = true,
	wallcheck = true,
	bulletcatch = true,

	-- Input assist
	triggerbot = false,
	cursor_aim = false,
	trig_radius = 18,

	-- UI scan clicker
	auto_click = false,
	click_label = "",
	click_interval = 0.5,
}

local cfg = {}
for key, value in pairs(DEFAULTS) do
	cfg[key] = value
end

local function truthy(value)
	return value == 1 or value == true or value == "1" or value == "true"
end

----------------------------------------------------------------------
-- Fullbright
----------------------------------------------------------------------
local lightingDefaults = {
	Ambient = Lighting.Ambient,
	OutdoorAmbient = Lighting.OutdoorAmbient,
	Brightness = Lighting.Brightness,
	ClockTime = Lighting.ClockTime,
	FogEnd = Lighting.FogEnd,
}

local fullbrightActive = false

local function setFullbright(enabled)
	if enabled == fullbrightActive then
		return
	end
	fullbrightActive = enabled
	if enabled then
		Lighting.Ambient = Color3.fromRGB(178, 178, 178)
		Lighting.OutdoorAmbient = Color3.fromRGB(178, 178, 178)
		Lighting.Brightness = 2
		Lighting.ClockTime = 14
		Lighting.FogEnd = 100000
	else
		for key, value in pairs(lightingDefaults) do
			Lighting[key] = value
		end
	end
end

----------------------------------------------------------------------
-- Chams (Highlight layer)
----------------------------------------------------------------------
local chamFolder = Instance.new("Folder")
chamFolder.Name = "RivalsKitChams"
chamFolder.Parent = Workspace

local chams = {}

local function updateChams(player)
	if player == LocalPlayer then
		return
	end
	local highlight = chams[player]
	local character = player.Character
	local wanted = truthy(cfg.chams) and character ~= nil

	if wanted then
		if highlight == nil or highlight.Adornee ~= character then
			if highlight then
				highlight:Destroy()
			end
			highlight = Instance.new("Highlight")
			highlight.Name = "KitCham"
			highlight.Adornee = character
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.FillColor = Color3.fromRGB(125, 211, 252)
			highlight.FillTransparency = 0.5
			highlight.OutlineColor = Color3.fromRGB(224, 242, 254)
			highlight.OutlineTransparency = 0.1
			highlight.Parent = chamFolder
			chams[player] = highlight
		end
		highlight.Enabled = true
	elseif highlight then
		highlight.Enabled = false
	end
end

----------------------------------------------------------------------
-- Kit helpers
----------------------------------------------------------------------
local TweenService = nil
pcall(function()
	TweenService = game:GetService("TweenService")
end)

local function createInstance(className, props, parent)
	local inst = Instance.new(className)
	for k, v in pairs(props) do
		inst[k] = v
	end
	if parent then
		inst.Parent = parent
	end
	return inst
end

local function addCorner(parent, radius)
	return createInstance("UICorner", { CornerRadius = UDim.new(0, radius) }, parent)
end

local function addStroke(parent, color, thickness, transparency)
	return createInstance("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function addPadding(parent, top, right, bottom, left)
	return createInstance("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right),
		PaddingBottom = UDim.new(0, bottom),
		PaddingLeft = UDim.new(0, left),
	}, parent)
end

local function roundToStep(value, min, max, step)
	local clamped = math.clamp(value, min, max)
	if step <= 0 then
		return clamped
	end
	local steps = math.round((clamped - min) / step)
	local result = math.clamp(min + steps * step, min, max)
	return math.round(result * 10000) / 10000
end

----------------------------------------------------------------------
-- UiKit (Framer-style obsidian control deck, pure Instance.new)
----------------------------------------------------------------------
local UiKit = {}

UiKit.THEME = {
	-- Obsidian layered surfaces
	Bg = Color3.fromRGB(11, 11, 15),
	Panel = Color3.fromRGB(11, 11, 15),
	Sidebar = Color3.fromRGB(14, 15, 21),
	Header = Color3.fromRGB(14, 15, 22),
	Card = Color3.fromRGB(18, 19, 27),
	CardHover = Color3.fromRGB(24, 26, 37),
	CardPress = Color3.fromRGB(29, 32, 46),
	TabActive = Color3.fromRGB(24, 26, 38),
	TabHover = Color3.fromRGB(20, 22, 32),
	Input = Color3.fromRGB(12, 13, 19),
	InputHover = Color3.fromRGB(16, 18, 26),

	-- Borders & translucent hairlines
	Border = Color3.fromRGB(38, 41, 58),
	Hairline = Color3.fromRGB(255, 255, 255),
	HairlineAlpha = 0.91,
	HairlineHoverAlpha = 0.82,
	HairlineActiveAlpha = 0.72,

	-- Electric Indigo -> Cyan accent palette
	Primary = Color3.fromRGB(110, 123, 255),
	PrimaryDark = Color3.fromRGB(78, 90, 214),
	Secondary = Color3.fromRGB(68, 224, 255),
	AccentTint = Color3.fromRGB(30, 34, 58),

	-- Typography & semantic states
	Text = Color3.fromRGB(244, 245, 250),
	TextSoft = Color3.fromRGB(194, 199, 218),
	Muted = Color3.fromRGB(130, 136, 160),
	Subtle = Color3.fromRGB(98, 104, 128),
	Success = Color3.fromRGB(74, 222, 128),
	Danger = Color3.fromRGB(255, 107, 107),
	DangerBg = Color3.fromRGB(46, 22, 28),

	-- Fonts
	FontRegular = Enum.Font.Gotham,
	Font = Enum.Font.GothamMedium,
	FontBold = Enum.Font.GothamBold,
	FontMono = Enum.Font.Code,
}

UiKit._TWEEN = {
	Fast = TweenInfo.new(0.10, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Hover = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
	Smooth = TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
	Spring = TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
	Open = TweenInfo.new(0.20, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
}

UiKit.cfg = {}
UiKit._buttons = {}
UiKit._syncListeners = {}
UiKit._widgetUpdaters = {}
UiKit._tabs = {}
UiKit._pages = {}
UiKit._connections = {}
UiKit._activeTab = nil
UiKit._gui = nil
UiKit._window = nil
UiKit._windowScale = nil
UiKit._header = nil
UiKit._statusLabel = nil
UiKit._statusDot = nil
UiKit._pagesContainer = nil
UiKit._sidebarList = nil
UiKit._onCloseCallback = nil

function UiKit._tween(inst, info, props)
	if inst == nil then
		return nil
	end
	if TweenService ~= nil then
		local ok, tw = pcall(function()
			local created = TweenService:Create(inst, info, props)
			created:Play()
			return created
		end)
		if ok then
			return tw
		end
	end
	for k, v in pairs(props) do
		pcall(function()
			inst[k] = v
		end)
	end
	return nil
end

function UiKit._trackConn(conn)
	if conn ~= nil then
		table.insert(UiKit._connections, conn)
	end
	return conn
end

function UiKit._clearConns()
	for i = #UiKit._connections, 1, -1 do
		local conn = UiKit._connections[i]
		if conn ~= nil and conn.Connected then
			pcall(function()
				conn:Disconnect()
			end)
		end
		UiKit._connections[i] = nil
	end
end

function UiKit._letterSpace(text)
	local upper = string.upper(tostring(text or ""))
	local out = {}
	local len = #upper
	for i = 1, len do
		local ch = string.sub(upper, i, i)
		if ch == " " then
			out[#out + 1] = "  "
		else
			out[#out + 1] = ch
			if i < len and string.sub(upper, i + 1, i + 1) ~= " " then
				out[#out + 1] = " "
			end
		end
	end
	return table.concat(out)
end

function UiKit._formatSlider(val, step)
	if step ~= nil and step > 0 and step < 1 then
		local decimals = 1
		if step < 0.099 then
			decimals = 2
		end
		if step < 0.0099 then
			decimals = 3
		end
		return string.format("%." .. tostring(decimals) .. "f", val)
	end
	return tostring(math.round(val))
end

function UiKit._makeAccentGradient(parent, rotation)
	local THEME = UiKit.THEME
	return createInstance("UIGradient", {
		Color = ColorSequence.new(THEME.Primary, THEME.Secondary),
		Rotation = rotation or 0,
	}, parent)
end

function UiKit.registerSync(key, fn)
	if not UiKit._syncListeners[key] then
		UiKit._syncListeners[key] = {}
	end
	table.insert(UiKit._syncListeners[key], fn)
	return function()
		local list = UiKit._syncListeners[key]
		if not list then
			return
		end
		for i = #list, 1, -1 do
			if list[i] == fn then
				table.remove(list, i)
				break
			end
		end
	end
end

function UiKit.setConfig(key, value, quiet)
	UiKit.cfg[key] = value
	local updater = UiKit._widgetUpdaters[key]
	if updater then
		updater(value)
	end
	if not quiet then
		local listeners = UiKit._syncListeners[key]
		if listeners then
			for _, fn in ipairs(listeners) do
				fn(value, key)
			end
		end
	end
end

function UiKit.switchTab(key)
	local target = UiKit._tabs[key]
	if not target then
		return
	end
	local THEME = UiKit.THEME
	local TWEEN = UiKit._TWEEN
	UiKit._activeTab = key

	for tabKey, tabData in pairs(UiKit._tabs) do
		local isActive = (tabKey == key)
		tabData.page.Visible = isActive
		tabData.active = isActive

		if isActive then
			UiKit._tween(tabData.button, TWEEN.Smooth, {
				BackgroundColor3 = THEME.TabActive,
				BackgroundTransparency = 0,
			})
			UiKit._tween(tabData.label, TWEEN.Smooth, {
				TextColor3 = THEME.Text,
				Position = UDim2.fromOffset(26, 0),
			})
			UiKit._tween(tabData.stroke, TWEEN.Smooth, {
				Transparency = 0.84,
			})
			tabData.indicator.Visible = true
			tabData.indicator.Size = UDim2.fromOffset(2, 2)
			UiKit._tween(tabData.indicator, TWEEN.Spring, {
				Size = UDim2.fromOffset(6, 6),
				BackgroundTransparency = 0,
			})
			if tabData.underline then
				tabData.underline.Visible = true
				tabData.underline.Size = UDim2.new(0, 0, 0, 2)
				UiKit._tween(tabData.underline, TWEEN.Smooth, {
					Size = UDim2.new(1, -24, 0, 2),
					BackgroundTransparency = 0.15,
				})
			end
		else
			UiKit._tween(tabData.button, TWEEN.Hover, {
				BackgroundColor3 = THEME.TabHover,
				BackgroundTransparency = 1,
			})
			UiKit._tween(tabData.label, TWEEN.Hover, {
				TextColor3 = THEME.Muted,
				Position = UDim2.fromOffset(14, 0),
			})
			UiKit._tween(tabData.stroke, TWEEN.Hover, {
				Transparency = 1,
			})
			tabData.indicator.Visible = false
			if tabData.underline then
				tabData.underline.Visible = false
			end
		end
	end
end

function UiKit.createBuilder(page)
	local THEME = UiKit.THEME
	local TWEEN = UiKit._TWEEN
	local order = 0
	local sectionCount = 0
	local finished = false

	local function nextOrder()
		order = order + 1
		return order
	end

	local function bindCardMotion(card, stroke, interactiveTarget)
		local hovered = false
		local pressed = false

		local function applySurface()
			if pressed then
				UiKit._tween(card, TWEEN.Fast, { BackgroundColor3 = THEME.CardPress })
				UiKit._tween(stroke, TWEEN.Fast, { Transparency = THEME.HairlineActiveAlpha })
			elseif hovered then
				UiKit._tween(card, TWEEN.Hover, { BackgroundColor3 = THEME.CardHover })
				UiKit._tween(stroke, TWEEN.Hover, { Transparency = THEME.HairlineHoverAlpha })
			else
				UiKit._tween(card, TWEEN.Hover, { BackgroundColor3 = THEME.Card })
				UiKit._tween(stroke, TWEEN.Hover, { Transparency = THEME.HairlineAlpha })
			end
		end

		local target = interactiveTarget or card
		target.MouseEnter:Connect(function()
			hovered = true
			applySurface()
		end)
		target.MouseLeave:Connect(function()
			hovered = false
			pressed = false
			applySurface()
		end)
		if target:IsA("GuiButton") then
			target.MouseButton1Down:Connect(function()
				pressed = true
				applySurface()
			end)
			target.MouseButton1Up:Connect(function()
				pressed = false
				applySurface()
			end)
		end

		return applySurface
	end

	local function makeCard(height, customName)
		local idx = order + 1
		local card = createInstance("Frame", {
			Name = customName or ("Card_" .. tostring(idx)),
			Size = UDim2.new(1, 0, 0, height),
			BackgroundColor3 = THEME.Card,
			BorderSizePixel = 0,
			LayoutOrder = nextOrder(),
		}, page)
		addCorner(card, 12)
		local stroke = addStroke(card, THEME.Hairline, 1, THEME.HairlineAlpha)
		return card, stroke
	end

	local function makeTitleAndDesc(parent, labelText, descText, rightReserve)
		local hasDesc = (descText ~= nil and descText ~= "")
		createInstance("TextLabel", {
			Name = "Title",
			Size = UDim2.new(1, -(rightReserve + 16), 0, 18),
			Position = UDim2.fromOffset(16, hasDesc and 11 or 15),
			BackgroundTransparency = 1,
			Font = THEME.Font,
			Text = labelText,
			TextColor3 = THEME.Text,
			TextSize = 13,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 2,
		}, parent)

		if hasDesc then
			createInstance("TextLabel", {
				Name = "Description",
				Size = UDim2.new(1, -(rightReserve + 16), 0, 15),
				Position = UDim2.fromOffset(16, 31),
				BackgroundTransparency = 1,
				Font = THEME.FontRegular,
				Text = descText,
				TextColor3 = THEME.Muted,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 2,
			}, parent)
		end
	end

	local builder = {}

	function builder.section(title)
		if finished then
			return builder
		end
		sectionCount = sectionCount + 1
		local isFirst = (sectionCount == 1)
		local holderHeight = isFirst and 24 or 34
		local topOffset = isFirst and 4 or 14

		local holder = createInstance("Frame", {
			Name = "Section_" .. title,
			Size = UDim2.new(1, 0, 0, holderHeight),
			BackgroundTransparency = 1,
			LayoutOrder = nextOrder(),
		}, page)

		local accentDot = createInstance("Frame", {
			Name = "SectionDot",
			Size = UDim2.fromOffset(4, 4),
			Position = UDim2.fromOffset(2, topOffset + 6),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
		}, holder)
		addCorner(accentDot, 99)
		UiKit._makeAccentGradient(accentDot, 45)

		createInstance("TextLabel", {
			Name = "SectionLabel",
			Size = UDim2.new(1, -14, 0, 16),
			Position = UDim2.fromOffset(12, topOffset),
			BackgroundTransparency = 1,
			Font = THEME.FontBold,
			Text = UiKit._letterSpace(title),
			TextColor3 = THEME.Subtle,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
		}, holder)

		return builder
	end

	function builder.toggle(key, label, desc)
		if finished then
			return builder
		end
		local hasDesc = (desc ~= nil and desc ~= "")
		local card, cardStroke = makeCard(hasDesc and 58 or 48, "Toggle_" .. key)
		makeTitleAndDesc(card, label, desc, 74)

		local track = createInstance("Frame", {
			Name = "Track",
			Size = UDim2.fromOffset(44, 24),
			Position = UDim2.new(1, -60, 0.5, -12),
			BackgroundColor3 = THEME.Input,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, card)
		addCorner(track, 12)
		local trackStroke = addStroke(track, THEME.Hairline, 1, 0.88)

		local trackFill = createInstance("Frame", {
			Name = "TrackFill",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, track)
		addCorner(trackFill, 12)
		UiKit._makeAccentGradient(trackFill, 0)

		local knob = createInstance("Frame", {
			Name = "Knob",
			Size = UDim2.fromOffset(18, 18),
			Position = UDim2.fromOffset(3, 3),
			BackgroundColor3 = THEME.Muted,
			BorderSizePixel = 0,
			ZIndex = 3,
		}, track)
		addCorner(knob, 9)
		addStroke(knob, Color3.fromRGB(0, 0, 0), 1, 0.82)

		local hitBtn = createInstance("TextButton", {
			Name = "ToggleBtn_" .. key,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 5,
		}, card)

		bindCardMotion(card, cardStroke, hitBtn)

		local currentOn = false
		local initialized = false

		local function renderState(val)
			local on = (val == true)
			currentOn = on
			local targetPos = on and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
			local targetKnobColor = on and Color3.fromRGB(255, 255, 255) or THEME.Muted
			local targetFillAlpha = on and 0 or 1
			local targetStrokeColor = on and THEME.Primary or THEME.Hairline
			local targetStrokeAlpha = on and 0.45 or 0.88

			if not initialized then
				initialized = true
				knob.Position = targetPos
				knob.Size = UDim2.fromOffset(18, 18)
				knob.BackgroundColor3 = targetKnobColor
				trackFill.BackgroundTransparency = targetFillAlpha
				trackStroke.Color = targetStrokeColor
				trackStroke.Transparency = targetStrokeAlpha
				return
			end

			UiKit._tween(knob, TWEEN.Spring, {
				Position = targetPos,
				Size = UDim2.fromOffset(18, 18),
				BackgroundColor3 = targetKnobColor,
			})
			UiKit._tween(trackFill, TWEEN.Smooth, {
				BackgroundTransparency = targetFillAlpha,
			})
			UiKit._tween(trackStroke, TWEEN.Smooth, {
				Color = targetStrokeColor,
				Transparency = targetStrokeAlpha,
			})
		end

		hitBtn.MouseButton1Down:Connect(function()
			local pressPos = currentOn and UDim2.fromOffset(20, 3) or UDim2.fromOffset(3, 3)
			UiKit._tween(knob, TWEEN.Fast, {
				Size = UDim2.fromOffset(21, 18),
				Position = pressPos,
			})
		end)

		hitBtn.MouseButton1Up:Connect(function()
			local restPos = currentOn and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
			UiKit._tween(knob, TWEEN.Hover, {
				Size = UDim2.fromOffset(18, 18),
				Position = restPos,
			})
		end)

		hitBtn.MouseLeave:Connect(function()
			local restPos = currentOn and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3)
			UiKit._tween(knob, TWEEN.Hover, {
				Size = UDim2.fromOffset(18, 18),
				Position = restPos,
			})
		end)

		UiKit._buttons[key] = hitBtn
		UiKit._widgetUpdaters[key] = renderState
		renderState(UiKit.cfg[key] == true)

		hitBtn.MouseButton1Click:Connect(function()
			UiKit.setConfig(key, not (UiKit.cfg[key] == true), false)
		end)

		return builder
	end

	function builder.slider(key, label, min, max, step, desc)
		if finished then
			return builder
		end
		local hasDesc = (desc ~= nil and desc ~= "")
		local card, cardStroke = makeCard(hasDesc and 76 or 66, "Slider_" .. key)
		makeTitleAndDesc(card, label, desc, 84)

		local valuePill = createInstance("Frame", {
			Name = "ValuePill",
			Size = UDim2.fromOffset(62, 22),
			Position = UDim2.new(1, -78, 0, hasDesc and 11 or 12),
			BackgroundColor3 = THEME.Input,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, card)
		addCorner(valuePill, 6)
		local pillStroke = addStroke(valuePill, THEME.Hairline, 1, 0.90)

		local valueLabel = createInstance("TextLabel", {
			Name = "ValueLabel",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Font = THEME.FontMono,
			Text = UiKit._formatSlider(tonumber(UiKit.cfg[key]) or min, step),
			TextColor3 = THEME.Secondary,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 3,
		}, valuePill)

		local barBg = createInstance("Frame", {
			Name = "BarBg",
			Size = UDim2.new(1, -32, 0, 6),
			Position = UDim2.new(0, 16, 1, -17),
			BackgroundColor3 = THEME.Input,
			BorderSizePixel = 0,
			ZIndex = 2,
		}, card)
		addCorner(barBg, 99)
		addStroke(barBg, THEME.Hairline, 1, 0.91)

		local fill = createInstance("Frame", {
			Name = "Fill",
			Size = UDim2.fromScale(0, 1),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 3,
		}, barBg)
		addCorner(fill, 99)
		UiKit._makeAccentGradient(fill, 0)

		local thumb = createInstance("Frame", {
			Name = "Thumb",
			Size = UDim2.fromOffset(14, 14),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			BackgroundColor3 = Color3.fromRGB(246, 248, 255),
			BorderSizePixel = 0,
			ZIndex = 4,
		}, barBg)
		addCorner(thumb, 99)
		local thumbStroke = addStroke(thumb, THEME.Primary, 2, 0.15)

		local hitBtn = createInstance("TextButton", {
			Name = "SliderBtn_" .. key,
			Size = UDim2.new(1, 8, 0, 26),
			Position = UDim2.new(0, -4, 0.5, -13),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 5,
		}, barBg)

		bindCardMotion(card, cardStroke, card)

		local dragging = false
		local barHovered = false
		local initialized = false

		local function updateVisualFocus()
			if dragging then
				UiKit._tween(thumb, TWEEN.Fast, { Size = UDim2.fromOffset(16, 16) })
				UiKit._tween(thumbStroke, TWEEN.Fast, { Color = THEME.Secondary, Transparency = 0 })
				UiKit._tween(pillStroke, TWEEN.Fast, { Color = THEME.Secondary, Transparency = 0.45 })
			elseif barHovered then
				UiKit._tween(thumb, TWEEN.Hover, { Size = UDim2.fromOffset(15, 15) })
				UiKit._tween(thumbStroke, TWEEN.Hover, { Color = THEME.Secondary, Transparency = 0.1 })
				UiKit._tween(pillStroke, TWEEN.Hover, { Color = THEME.Hairline, Transparency = 0.82 })
			else
				UiKit._tween(thumb, TWEEN.Hover, { Size = UDim2.fromOffset(14, 14) })
				UiKit._tween(thumbStroke, TWEEN.Hover, { Color = THEME.Primary, Transparency = 0.15 })
				UiKit._tween(pillStroke, TWEEN.Hover, { Color = THEME.Hairline, Transparency = 0.90 })
			end
		end

		hitBtn.MouseEnter:Connect(function()
			barHovered = true
			updateVisualFocus()
		end)
		hitBtn.MouseLeave:Connect(function()
			barHovered = false
			updateVisualFocus()
		end)

		local function renderState(val)
			local num = tonumber(val) or min
			local clamped = roundToStep(num, min, max, step)
			local span = math.max(max - min, 1e-6)
			local alpha = math.clamp((clamped - min) / span, 0, 1)
			valueLabel.Text = UiKit._formatSlider(clamped, step)

			if dragging or not initialized then
				initialized = true
				fill.Size = UDim2.fromScale(alpha, 1)
				thumb.Position = UDim2.fromScale(alpha, 0.5)
			else
				UiKit._tween(fill, TWEEN.Fast, { Size = UDim2.fromScale(alpha, 1) })
				UiKit._tween(thumb, TWEEN.Fast, { Position = UDim2.fromScale(alpha, 0.5) })
			end
		end

		UiKit._buttons[key] = hitBtn
		UiKit._widgetUpdaters[key] = renderState
		renderState(UiKit.cfg[key] ~= nil and UiKit.cfg[key] or min)

		local function updateFromX(inputX)
			local width = math.max(barBg.AbsoluteSize.X, 1)
			local alpha = math.clamp((inputX - barBg.AbsolutePosition.X) / width, 0, 1)
			local raw = min + (max - min) * alpha
			local snapped = roundToStep(raw, min, max, step)
			UiKit.setConfig(key, snapped, false)
		end

		hitBtn.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				updateVisualFocus()
				if input.Position ~= nil then
					updateFromX(input.Position.X)
				end
			end
		end)

		UiKit._trackConn(UserInputService.InputChanged:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				if input.Position ~= nil then
					updateFromX(input.Position.X)
				end
			end
		end))

		UiKit._trackConn(UserInputService.InputEnded:Connect(function(input)
			if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
				dragging = false
				updateVisualFocus()
			end
		end))

		return builder
	end

	function builder.dropdown(key, label, options, desc)
		if finished then
			return builder
		end
		local hasDesc = (desc ~= nil and desc ~= "")
		local baseHeight = hasDesc and 58 or 48
		local optionHeight = 30
		local optionGap = 2
		local listPad = 4
		local optCount = #options
		local listHeight = (optCount * optionHeight) + (math.max(optCount - 1, 0) * optionGap) + (listPad * 2)

		local holder = createInstance("Frame", {
			Name = "Dropdown_" .. key,
			Size = UDim2.new(1, 0, 0, baseHeight),
			BackgroundColor3 = THEME.Card,
			BorderSizePixel = 0,
			ClipsDescendants = true,
			LayoutOrder = nextOrder(),
		}, page)
		addCorner(holder, 12)
		local holderStroke = addStroke(holder, THEME.Hairline, 1, THEME.HairlineAlpha)

		bindCardMotion(holder, holderStroke, holder)
		makeTitleAndDesc(holder, label, desc, 174)

		local selectBtn = createInstance("TextButton", {
			Name = "DropdownBtn_" .. key,
			Size = UDim2.fromOffset(146, 30),
			Position = UDim2.new(1, -162, 0, math.floor((baseHeight - 30) / 2)),
			BackgroundColor3 = THEME.Input,
			BorderSizePixel = 0,
			Font = THEME.Font,
			Text = tostring(UiKit.cfg[key] or options[1] or ""),
			TextColor3 = THEME.Text,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			AutoButtonColor = false,
			ZIndex = 3,
		}, holder)
		addCorner(selectBtn, 8)
		addPadding(selectBtn, 0, 26, 0, 11)
		local selectStroke = addStroke(selectBtn, THEME.Hairline, 1, 0.89)

		local chevron = createInstance("TextLabel", {
			Name = "Chevron",
			Size = UDim2.fromOffset(16, 16),
			Position = UDim2.new(1, 6, 0.5, -8),
			BackgroundTransparency = 1,
			Font = THEME.FontBold,
			Text = "v",
			TextColor3 = THEME.Muted,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 4,
		}, selectBtn)

		local expanded = false
		local expandToken = 0
		local optionRows = {}

		selectBtn.MouseEnter:Connect(function()
			UiKit._tween(selectBtn, TWEEN.Hover, { BackgroundColor3 = THEME.InputHover })
			if not expanded then
				UiKit._tween(selectStroke, TWEEN.Hover, { Transparency = 0.78 })
			end
		end)
		selectBtn.MouseLeave:Connect(function()
			UiKit._tween(selectBtn, TWEEN.Hover, { BackgroundColor3 = THEME.Input })
			if not expanded then
				UiKit._tween(selectStroke, TWEEN.Hover, { Transparency = 0.89 })
			end
		end)

		local listFrame = createInstance("Frame", {
			Name = "Options",
			Size = UDim2.new(1, -32, 0, listHeight),
			Position = UDim2.fromOffset(16, baseHeight + 2),
			BackgroundColor3 = THEME.Input,
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 3,
		}, holder)
		addCorner(listFrame, 10)
		addStroke(listFrame, THEME.Hairline, 1, 0.90)
		addPadding(listFrame, listPad, listPad, listPad, listPad)

		createInstance("UIListLayout", {
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, optionGap),
		}, listFrame)

		local function setExpanded(state)
			expanded = state
			expandToken = expandToken + 1
			local token = expandToken

			if expanded then
				listFrame.Visible = true
				local targetHeight = baseHeight + listHeight + 14
				UiKit._tween(holder, TWEEN.Smooth, {
					Size = UDim2.new(1, 0, 0, targetHeight),
				})
				UiKit._tween(chevron, TWEEN.Smooth, {
					Rotation = 180,
					TextColor3 = THEME.Secondary,
				})
				UiKit._tween(selectStroke, TWEEN.Hover, {
					Color = THEME.Primary,
					Transparency = 0.45,
				})
			else
				local tw = UiKit._tween(holder, TWEEN.Smooth, {
					Size = UDim2.new(1, 0, 0, baseHeight),
				})
				UiKit._tween(chevron, TWEEN.Smooth, {
					Rotation = 0,
					TextColor3 = THEME.Muted,
				})
				UiKit._tween(selectStroke, TWEEN.Hover, {
					Color = THEME.Hairline,
					Transparency = 0.89,
				})
				if tw ~= nil then
					tw.Completed:Connect(function()
						if expandToken == token and not expanded then
							listFrame.Visible = false
						end
					end)
				else
					listFrame.Visible = false
				end
			end
		end

		local function renderState(val)
			local strVal = tostring(val or "")
			selectBtn.Text = strVal
			for _, row in ipairs(optionRows) do
				local isSelected = (tostring(row.value) == strVal)
				row.selected = isSelected
				row.dot.Visible = isSelected
				if isSelected then
					row.btn.BackgroundColor3 = THEME.AccentTint
					row.btn.BackgroundTransparency = 0.2
					row.btn.TextColor3 = THEME.Text
				else
					row.btn.BackgroundColor3 = THEME.CardHover
					row.btn.BackgroundTransparency = 1
					row.btn.TextColor3 = THEME.TextSoft
				end
			end
		end

		for idx, opt in ipairs(options) do
			local optBtn = createInstance("TextButton", {
				Name = "Option_" .. tostring(idx),
				Size = UDim2.new(1, 0, 0, optionHeight),
				BackgroundColor3 = THEME.CardHover,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Font = THEME.Font,
				Text = tostring(opt),
				TextColor3 = THEME.TextSoft,
				TextSize = 12,
				TextXAlignment = Enum.TextXAlignment.Left,
				LayoutOrder = idx,
				AutoButtonColor = false,
				ZIndex = 4,
			}, listFrame)
			addCorner(optBtn, 7)
			addPadding(optBtn, 0, 24, 0, 10)

			local dot = createInstance("Frame", {
				Name = "SelectedDot",
				Size = UDim2.fromOffset(6, 6),
				Position = UDim2.new(1, 8, 0.5, -3),
				BackgroundColor3 = Color3.new(1, 1, 1),
				BorderSizePixel = 0,
				Visible = false,
				ZIndex = 5,
			}, optBtn)
			addCorner(dot, 99)
			UiKit._makeAccentGradient(dot, 45)

			local row = {
				btn = optBtn,
				dot = dot,
				value = opt,
				selected = false,
			}
			optionRows[#optionRows + 1] = row

			optBtn.MouseEnter:Connect(function()
				if not row.selected then
					UiKit._tween(optBtn, TWEEN.Fast, {
						BackgroundColor3 = THEME.CardHover,
						BackgroundTransparency = 0.25,
						TextColor3 = THEME.Text,
					})
				end
			end)
			optBtn.MouseLeave:Connect(function()
				if not row.selected then
					UiKit._tween(optBtn, TWEEN.Fast, {
						BackgroundTransparency = 1,
						TextColor3 = THEME.TextSoft,
					})
				end
			end)

			optBtn.MouseButton1Click:Connect(function()
				setExpanded(false)
				UiKit.setConfig(key, opt, false)
				renderState(opt)
			end)
		end

		UiKit._buttons[key] = selectBtn
		UiKit._widgetUpdaters[key] = renderState
		renderState(UiKit.cfg[key] ~= nil and UiKit.cfg[key] or (options[1] or ""))

		selectBtn.MouseButton1Click:Connect(function()
			setExpanded(not expanded)
		end)

		return builder
	end

	function builder.textbox(key, label, placeholder, desc)
		if finished then
			return builder
		end
		local hasDesc = (desc ~= nil and desc ~= "")
		local card, cardStroke = makeCard(hasDesc and 58 or 48, "Textbox_" .. key)
		makeTitleAndDesc(card, label, desc, 188)

		local box = createInstance("TextBox", {
			Name = "TextBox_" .. key,
			Size = UDim2.fromOffset(162, 30),
			Position = UDim2.new(1, -178, 0.5, -15),
			BackgroundColor3 = THEME.Input,
			BorderSizePixel = 0,
			Font = THEME.Font,
			Text = tostring(UiKit.cfg[key] or ""),
			PlaceholderText = placeholder or "",
			PlaceholderColor3 = THEME.Subtle,
			TextColor3 = THEME.Text,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			ClearTextOnFocus = false,
			ClipsDescendants = true,
			ZIndex = 3,
		}, card)
		addCorner(box, 8)
		addPadding(box, 0, 10, 0, 10)
		local boxStroke = addStroke(box, THEME.Hairline, 1, 0.89)

		local proxyBtn = createInstance("TextButton", {
			Name = "TextboxBtn_" .. key,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "",
			AutoButtonColor = false,
			ZIndex = 1,
		}, card)

		bindCardMotion(card, cardStroke, proxyBtn)

		local isFocused = false
		box.MouseEnter:Connect(function()
			if not isFocused then
				UiKit._tween(box, TWEEN.Hover, { BackgroundColor3 = THEME.InputHover })
				UiKit._tween(boxStroke, TWEEN.Hover, { Transparency = 0.78 })
			end
		end)
		box.MouseLeave:Connect(function()
			if not isFocused then
				UiKit._tween(box, TWEEN.Hover, { BackgroundColor3 = THEME.Input })
				UiKit._tween(boxStroke, TWEEN.Hover, { Transparency = 0.89 })
			end
		end)

		box.Focused:Connect(function()
			isFocused = true
			UiKit._tween(box, TWEEN.Hover, { BackgroundColor3 = THEME.InputHover })
			UiKit._tween(boxStroke, TWEEN.Hover, {
				Color = THEME.Primary,
				Transparency = 0.2,
			})
		end)

		proxyBtn.MouseButton1Click:Connect(function()
			pcall(function()
				box:CaptureFocus()
			end)
		end)

		local function renderState(val)
			local focused = false
			pcall(function()
				focused = box:IsFocused()
			end)
			if not focused then
				box.Text = tostring(val or "")
			end
		end

		UiKit._buttons[key] = proxyBtn
		UiKit._widgetUpdaters[key] = renderState

		box:GetPropertyChangedSignal("Text"):Connect(function()
			UiKit.setConfig(key, box.Text, false)
		end)
		box.FocusLost:Connect(function()
			isFocused = false
			UiKit._tween(box, TWEEN.Hover, { BackgroundColor3 = THEME.Input })
			UiKit._tween(boxStroke, TWEEN.Hover, {
				Color = THEME.Hairline,
				Transparency = 0.89,
			})
			UiKit.setConfig(key, box.Text, false)
		end)

		return builder
	end

	function builder.button(label, desc, callback)
		if finished then
			return builder
		end
		local hasDesc = (desc ~= nil and desc ~= "")
		local card, cardStroke = makeCard(hasDesc and 58 or 48, "Button_" .. label)
		makeTitleAndDesc(card, label, desc, 118)

		local actionBtn = createInstance("TextButton", {
			Name = "ActionBtn_" .. label,
			Size = UDim2.fromOffset(92, 30),
			Position = UDim2.new(1, -108, 0.5, -15),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Font = THEME.FontBold,
			Text = "Run",
			TextColor3 = Color3.fromRGB(255, 255, 255),
			TextStrokeColor3 = Color3.fromRGB(16, 20, 42),
			TextStrokeTransparency = 0.78,
			TextSize = 12,
			AutoButtonColor = false,
			ZIndex = 3,
		}, card)
		addCorner(actionBtn, 8)
		UiKit._makeAccentGradient(actionBtn, 20)
		local btnStroke = addStroke(actionBtn, THEME.Hairline, 1, 0.76)

		local btnScale = createInstance("UIScale", {
			Scale = 1,
		}, actionBtn)

		bindCardMotion(card, cardStroke, card)

		actionBtn.MouseEnter:Connect(function()
			UiKit._tween(btnScale, TWEEN.Hover, { Scale = 1.03 })
			UiKit._tween(btnStroke, TWEEN.Hover, { Transparency = 0.52 })
		end)
		actionBtn.MouseLeave:Connect(function()
			UiKit._tween(btnScale, TWEEN.Hover, { Scale = 1 })
			UiKit._tween(btnStroke, TWEEN.Hover, { Transparency = 0.76 })
		end)
		actionBtn.MouseButton1Down:Connect(function()
			UiKit._tween(btnScale, TWEEN.Fast, { Scale = 0.95 })
		end)
		actionBtn.MouseButton1Up:Connect(function()
			UiKit._tween(btnScale, TWEEN.Spring, { Scale = 1.02 })
		end)

		UiKit._buttons[label] = actionBtn

		actionBtn.MouseButton1Click:Connect(function()
			if callback then
				callback()
			end
		end)

		return builder
	end

	function builder.finish()
		finished = true
		return page
	end

	return builder
end

function UiKit._createTabPage(key, label, layoutOrder)
	local THEME = UiKit.THEME
	local TWEEN = UiKit._TWEEN

	local tabBtn = createInstance("TextButton", {
		Name = "Tab_" .. key,
		Size = UDim2.new(1, 0, 0, 38),
		BackgroundColor3 = THEME.TabHover,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = "",
		LayoutOrder = layoutOrder,
		AutoButtonColor = false,
		ClipsDescendants = true,
	}, UiKit._sidebarList)
	addCorner(tabBtn, 10)
	local tabStroke = addStroke(tabBtn, THEME.Hairline, 1, 1)

	local indicator = createInstance("Frame", {
		Name = "Indicator",
		Size = UDim2.fromOffset(6, 6),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 15, 0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 3,
	}, tabBtn)
	addCorner(indicator, 99)
	UiKit._makeAccentGradient(indicator, 45)

	local underline = createInstance("Frame", {
		Name = "Underline",
		Size = UDim2.new(1, -24, 0, 2),
		Position = UDim2.new(0, 12, 1, -2),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 3,
	}, tabBtn)
	addCorner(underline, 99)
	UiKit._makeAccentGradient(underline, 0)

	local tabLabel = createInstance("TextLabel", {
		Name = "TabLabel",
		Size = UDim2.new(1, -32, 1, 0),
		Position = UDim2.fromOffset(14, 0),
		BackgroundTransparency = 1,
		Font = THEME.Font,
		Text = label,
		TextColor3 = THEME.Muted,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
	}, tabBtn)

	local page = createInstance("ScrollingFrame", {
		Name = "Page_" .. key,
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = THEME.Primary,
		ScrollBarImageTransparency = 0.45,
		CanvasSize = UDim2.fromOffset(0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Visible = false,
	}, UiKit._pagesContainer)
	addPadding(page, 18, 20, 20, 20)

	createInstance("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, page)

	local tabData = {
		button = tabBtn,
		label = tabLabel,
		stroke = tabStroke,
		indicator = indicator,
		underline = underline,
		page = page,
		active = false,
	}

	tabBtn.MouseEnter:Connect(function()
		if not tabData.active then
			UiKit._tween(tabBtn, TWEEN.Hover, {
				BackgroundColor3 = THEME.TabHover,
				BackgroundTransparency = 0.25,
			})
			UiKit._tween(tabLabel, TWEEN.Hover, {
				TextColor3 = THEME.TextSoft,
			})
		end
	end)
	tabBtn.MouseLeave:Connect(function()
		if not tabData.active then
			UiKit._tween(tabBtn, TWEEN.Hover, {
				BackgroundTransparency = 1,
			})
			UiKit._tween(tabLabel, TWEEN.Hover, {
				TextColor3 = THEME.Muted,
			})
		end
	end)

	UiKit._tabs[key] = tabData
	UiKit._pages[key] = page

	tabBtn.MouseButton1Click:Connect(function()
		UiKit.switchTab(key)
	end)

	return page
end

function UiKit._playOpenAnimation()
	if UiKit._windowScale == nil then
		return
	end
	UiKit._windowScale.Scale = 0.965
	UiKit._tween(UiKit._windowScale, UiKit._TWEEN.Open, {
		Scale = 1,
	})
end

function UiKit.init(parent, tabDefs)
	local THEME = UiKit.THEME
	local TWEEN = UiKit._TWEEN

	UiKit._clearConns()
	if UiKit._gui then
		UiKit._gui:Destroy()
	end
	UiKit._buttons = {}
	UiKit._tabs = {}
	UiKit._pages = {}
	UiKit._widgetUpdaters = {}
	UiKit._onCloseCallback = nil

	local targetParent = parent
	if not targetParent and Players and Players.LocalPlayer then
		targetParent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	end

	local gui = createInstance("ScreenGui", {
		Name = "RivalsKitDeck",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		IgnoreGuiInset = true,
		DisplayOrder = 10,
	}, targetParent)

	local window = createInstance("Frame", {
		Name = "Window",
		Size = UDim2.fromOffset(720, 500),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = THEME.Bg,
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, gui)
	addCorner(window, 14)

	local windowStroke = addStroke(window, THEME.Hairline, 1, 0.86)
	createInstance("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, THEME.Primary),
			ColorSequenceKeypoint.new(0.35, THEME.Secondary),
			ColorSequenceKeypoint.new(0.65, THEME.Hairline),
			ColorSequenceKeypoint.new(1, THEME.Hairline),
		}),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.45, 0.88),
			NumberSequenceKeypoint.new(1, 0.92),
		}),
		Rotation = 90,
	}, windowStroke)

	local windowScale = createInstance("UIScale", {
		Scale = 1,
	}, window)

	-- Soft radial accent glow behind the header (layered translucent ellipses, pure Instance.new)
	local glowLayer = createInstance("Frame", {
		Name = "HeaderGlowLayer",
		Size = UDim2.new(1, 0, 0, 120),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 1,
	}, window)

	local glowOuter = createInstance("Frame", {
		Name = "GlowOuter",
		Size = UDim2.fromOffset(440, 144),
		Position = UDim2.new(0.24, -220, 0, -96),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.93,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, glowLayer)
	addCorner(glowOuter, 999)
	UiKit._makeAccentGradient(glowOuter, 12)

	local glowMid = createInstance("Frame", {
		Name = "GlowMid",
		Size = UDim2.fromOffset(280, 100),
		Position = UDim2.new(0.28, -140, 0, -68),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, glowLayer)
	addCorner(glowMid, 999)
	UiKit._makeAccentGradient(glowMid, 18)

	local glowCore = createInstance("Frame", {
		Name = "GlowCore",
		Size = UDim2.fromOffset(170, 64),
		Position = UDim2.new(0.32, -85, 0, -44),
		BackgroundColor3 = THEME.Secondary,
		BackgroundTransparency = 0.94,
		BorderSizePixel = 0,
		ZIndex = 1,
	}, glowLayer)
	addCorner(glowCore, 999)

	-- Subtle 1px top accent shimmer
	local topLine = createInstance("Frame", {
		Name = "TopGradientLine",
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 6,
	}, window)
	createInstance("UIGradient", {
		Color = ColorSequence.new(THEME.Primary, THEME.Secondary),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.85),
			NumberSequenceKeypoint.new(0.25, 0.15),
			NumberSequenceKeypoint.new(0.65, 0.15),
			NumberSequenceKeypoint.new(1, 0.85),
		}),
	}, topLine)

	-- Header bar
	local header = createInstance("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 54),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = THEME.Header,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, window)

	createInstance("Frame", {
		Name = "HeaderDivider",
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.new(0, 0, 1, -1),
		BackgroundColor3 = THEME.Hairline,
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, header)

	-- Brand emblem
	local brandMark = createInstance("Frame", {
		Name = "BrandMark",
		Size = UDim2.fromOffset(24, 24),
		Position = UDim2.new(0, 20, 0.5, -12),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BorderSizePixel = 0,
		ZIndex = 4,
	}, header)
	addCorner(brandMark, 7)
	UiKit._makeAccentGradient(brandMark, 45)
	addStroke(brandMark, THEME.Hairline, 1, 0.72)

	local brandInner = createInstance("Frame", {
		Name = "BrandGlyph",
		Size = UDim2.fromOffset(8, 8),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = THEME.Bg,
		BorderSizePixel = 0,
		Rotation = 45,
		ZIndex = 5,
	}, brandMark)
	addCorner(brandInner, 2)

	local verStr = tostring(VERSION or "")
	local titleText = "RIVALS KIT"
	if verStr ~= "" and verStr ~= "1.2.3" then
		titleText = "RIVALS KIT  " .. verStr
	end

	createInstance("TextLabel", {
		Name = "Title",
		Size = UDim2.fromOffset(240, 22),
		Position = UDim2.new(0, 54, 0.5, -11),
		BackgroundTransparency = 1,
		Font = THEME.FontBold,
		Text = titleText,
		TextColor3 = THEME.Text,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 4,
	}, header)

	-- Live status pill (StatusLabel-compatible)
	local statusPill = createInstance("Frame", {
		Name = "StatusPill",
		Size = UDim2.fromOffset(78, 24),
		Position = UDim2.new(1, -214, 0.5, -12),
		BackgroundColor3 = THEME.Card,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		ZIndex = 4,
	}, header)
	addCorner(statusPill, 99)
	addStroke(statusPill, THEME.Hairline, 1, 0.90)

	local statusDot = createInstance("Frame", {
		Name = "StatusDot",
		Size = UDim2.fromOffset(6, 6),
		Position = UDim2.new(0, 10, 0.5, -3),
		BackgroundColor3 = THEME.Success,
		BorderSizePixel = 0,
		ZIndex = 5,
	}, statusPill)
	addCorner(statusDot, 99)

	local statusLabel = createInstance("TextLabel", {
		Name = "StatusLabel",
		Size = UDim2.new(1, -24, 1, 0),
		Position = UDim2.fromOffset(20, 0),
		BackgroundTransparency = 1,
		Font = THEME.Font,
		Text = "Ready",
		TextColor3 = THEME.TextSoft,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
	}, statusPill)

	-- Keybind keycap chip
	local hintLabel = createInstance("TextLabel", {
		Name = "Hint",
		Size = UDim2.fromOffset(68, 24),
		Position = UDim2.new(1, -126, 0.5, -12),
		BackgroundColor3 = THEME.Input,
		BackgroundTransparency = 0.15,
		BorderSizePixel = 0,
		Font = THEME.FontMono,
		Text = "RShift",
		TextColor3 = THEME.Muted,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
	}, header)
	addCorner(hintLabel, 7)
	addStroke(hintLabel, THEME.Hairline, 1, 0.90)

	-- Close button with geometric crisp X
	local closeBtn = createInstance("TextButton", {
		Name = "CloseButton",
		Size = UDim2.fromOffset(28, 28),
		Position = UDim2.new(1, -48, 0.5, -14),
		BackgroundColor3 = THEME.Card,
		BackgroundTransparency = 0.25,
		BorderSizePixel = 0,
		Font = THEME.FontBold,
		Text = "",
		TextColor3 = THEME.Muted,
		TextSize = 12,
		AutoButtonColor = false,
		ZIndex = 5,
	}, header)
	addCorner(closeBtn, 8)
	local closeStroke = addStroke(closeBtn, THEME.Hairline, 1, 0.90)

	local closeBarA = createInstance("Frame", {
		Name = "BarA",
		Size = UDim2.fromOffset(11, 2),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = THEME.Muted,
		BorderSizePixel = 0,
		Rotation = 45,
		ZIndex = 6,
	}, closeBtn)
	addCorner(closeBarA, 2)

	local closeBarB = createInstance("Frame", {
		Name = "BarB",
		Size = UDim2.fromOffset(11, 2),
		Position = UDim2.fromScale(0.5, 0.5),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = THEME.Muted,
		BorderSizePixel = 0,
		Rotation = -45,
		ZIndex = 6,
	}, closeBtn)
	addCorner(closeBarB, 2)

	closeBtn.MouseEnter:Connect(function()
		UiKit._tween(closeBtn, TWEEN.Hover, {
			BackgroundColor3 = THEME.DangerBg,
			BackgroundTransparency = 0,
		})
		UiKit._tween(closeStroke, TWEEN.Hover, {
			Color = THEME.Danger,
			Transparency = 0.45,
		})
		UiKit._tween(closeBarA, TWEEN.Hover, { BackgroundColor3 = THEME.Danger })
		UiKit._tween(closeBarB, TWEEN.Hover, { BackgroundColor3 = THEME.Danger })
	end)
	closeBtn.MouseLeave:Connect(function()
		UiKit._tween(closeBtn, TWEEN.Hover, {
			BackgroundColor3 = THEME.Card,
			BackgroundTransparency = 0.25,
		})
		UiKit._tween(closeStroke, TWEEN.Hover, {
			Color = THEME.Hairline,
			Transparency = 0.90,
		})
		UiKit._tween(closeBarA, TWEEN.Hover, { BackgroundColor3 = THEME.Muted })
		UiKit._tween(closeBarB, TWEEN.Hover, { BackgroundColor3 = THEME.Muted })
	end)
	closeBtn.MouseButton1Click:Connect(function()
		gui.Enabled = false
		if UiKit._onCloseCallback then
			UiKit._onCloseCallback(false)
		end
	end)

	-- Body split: Sidebar + Pages
	local body = createInstance("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 1, -54),
		Position = UDim2.fromOffset(0, 54),
		BackgroundColor3 = THEME.Panel,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, window)

	local sidebar = createInstance("Frame", {
		Name = "Sidebar",
		Size = UDim2.new(0, 176, 1, 0),
		BackgroundColor3 = THEME.Sidebar,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, body)

	createInstance("Frame", {
		Name = "SidebarDivider",
		Size = UDim2.new(0, 1, 1, 0),
		Position = UDim2.new(1, -1, 0, 0),
		BackgroundColor3 = THEME.Hairline,
		BackgroundTransparency = 0.92,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, sidebar)

	local navHeader = createInstance("TextLabel", {
		Name = "NavHeader",
		Size = UDim2.new(1, -32, 0, 14),
		Position = UDim2.fromOffset(18, 18),
		BackgroundTransparency = 1,
		Font = THEME.FontBold,
		Text = UiKit._letterSpace("Control"),
		TextColor3 = THEME.Subtle,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 3,
	}, sidebar)
	navHeader.Visible = true

	local sidebarList = createInstance("Frame", {
		Name = "SidebarList",
		Size = UDim2.new(1, 0, 1, -86),
		Position = UDim2.fromOffset(0, 38),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, sidebar)
	addPadding(sidebarList, 4, 12, 12, 12)
	createInstance("UIListLayout", {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 6),
	}, sidebarList)

	-- Sidebar footer micro-hint
	local sidebarFooter = createInstance("Frame", {
		Name = "SidebarFooter",
		Size = UDim2.new(1, -24, 0, 36),
		Position = UDim2.new(0, 12, 1, -46),
		BackgroundColor3 = THEME.Card,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		ZIndex = 3,
	}, sidebar)
	addCorner(sidebarFooter, 9)
	addStroke(sidebarFooter, THEME.Hairline, 1, 0.92)

	createInstance("TextLabel", {
		Name = "FooterHint",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Font = THEME.FontMono,
		Text = "ESC hide  |  Drag top",
		TextColor3 = THEME.Subtle,
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
	}, sidebarFooter)

	local pagesContainer = createInstance("Frame", {
		Name = "Pages",
		Size = UDim2.new(1, -176, 1, 0),
		Position = UDim2.fromOffset(176, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 2,
	}, body)

	UiKit._gui = gui
	UiKit._window = window
	UiKit._windowScale = windowScale
	UiKit._header = header
	UiKit._statusLabel = statusLabel
	UiKit._statusDot = statusDot
	UiKit._sidebarList = sidebarList
	UiKit._pagesContainer = pagesContainer

	gui.Destroying:Connect(function()
		UiKit._clearConns()
	end)

	for i, def in ipairs(tabDefs) do
		UiKit._pages[def.key] = UiKit._createTabPage(def.key, def.label, i)
	end

	if tabDefs[1] then
		UiKit.switchTab(tabDefs[1].key)
	end

	return gui, window, header, UiKit
end

----------------------------------------------------------------------
-- InputKit (toggle, drag, viewport clamp)
----------------------------------------------------------------------
local InputKit = {}

InputKit.cfg = {
	toggleKey = Enum.KeyCode.RightShift,
	closeKey = Enum.KeyCode.Escape,
	clampToViewport = false,
}

function InputKit.init(gui, window, header, onToggle)
	local connections = {}
	local dragging = false
	local dragStartMouse = Vector2.new(0, 0)
	local dragStartWindowPos = Vector2.new(0, 0)

	local function setGuiVisible(visible)
		gui.Enabled = visible
		if visible and UiKit._window == window then
			UiKit._playOpenAnimation()
		end
		if onToggle then
			onToggle(visible)
		end
	end

	if UiKit._gui == gui then
		UiKit._onCloseCallback = onToggle
	end

	local function updateWindowPosition(pointerPos)
		local deltaX = pointerPos.X - dragStartMouse.X
		local deltaY = pointerPos.Y - dragStartMouse.Y
		local targetX = dragStartWindowPos.X + deltaX
		local targetY = dragStartWindowPos.Y + deltaY

		if InputKit.cfg.clampToViewport and window.Parent ~= nil then
			local ok, viewSize = pcall(function()
				return window.Parent.AbsoluteSize
			end)
			if ok and viewSize ~= nil then
				local winSize = window.AbsoluteSize
				local maxX = math.max(0, viewSize.X - winSize.X)
				local maxY = math.max(0, viewSize.Y - winSize.Y)
				targetX = math.clamp(targetX, 0, maxX)
				targetY = math.clamp(targetY, 0, maxY)
			end
		end

		local anchorOffsetX = window.AnchorPoint.X * window.AbsoluteSize.X
		local anchorOffsetY = window.AnchorPoint.Y * window.AbsoluteSize.Y
		window.Position = UDim2.fromOffset(targetX + anchorOffsetX, targetY + anchorOffsetY)
	end

	table.insert(connections, header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			if input.Position ~= nil then
				dragStartMouse = Vector2.new(input.Position.X, input.Position.Y)
			end
			local ok, pos = pcall(function()
				return window.AbsolutePosition
			end)
			if ok and pos ~= nil then
				dragStartWindowPos = Vector2.new(pos.X, pos.Y)
			end
		end
	end))

	table.insert(connections, UserInputService.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			if input.Position ~= nil then
				updateWindowPosition(input.Position)
			end
		end
	end))

	table.insert(connections, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end))

	table.insert(connections, UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end
		if input.KeyCode == InputKit.cfg.toggleKey then
			setGuiVisible(not gui.Enabled)
		elseif input.KeyCode == InputKit.cfg.closeKey and gui.Enabled then
			setGuiVisible(false)
		end
	end))

	return {
		connections = connections,
		disconnect = function(self)
			dragging = false
			for _, conn in ipairs(self.connections) do
				if conn.Connected then
					conn:Disconnect()
				end
			end
			self.connections = {}
		end,
	}
end

----------------------------------------------------------------------
-- RenderKit (2D projection + marker boxes)
----------------------------------------------------------------------
local RenderKit = {}

RenderKit.THEME = {
	OutlineColor = Color3.fromRGB(139, 92, 246),
	HealthHigh = Color3.fromRGB(52, 211, 153),
	HealthMid = Color3.fromRGB(250, 204, 21),
	HealthLow = Color3.fromRGB(248, 113, 113),
	HealthBg = Color3.fromRGB(14, 15, 28),
	Text = Color3.fromRGB(238, 240, 255),
	Muted = Color3.fromRGB(148, 154, 192),
	Font = Enum.Font.GothamBold,
	FontMono = Enum.Font.Code,
}

RenderKit.cfg = {
	minBoxHeight = 14,
	aspectRatio = 0.58,
	healthBarWidth = 3,
	healthBarGap = 4,
	strokeThickness = 1.5,
	showDistance = true,
	showHealth = true,
	showName = true,
}

function RenderKit.project(camera, position)
	local vec, onScreen = camera:WorldToViewportPoint(position)
	return {
		x = vec.X,
		y = vec.Y,
		depth = vec.Z,
		onScreen = onScreen and vec.Z > 0,
	}
end

function RenderKit.makeBox(parent)
	local THEME = RenderKit.THEME

	local root = Instance.new("Frame")
	root.Name = "RenderMarkerBox"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Visible = false
	root.Parent = parent

	local outline = Instance.new("Frame")
	outline.Name = "Outline"
	outline.Size = UDim2.fromScale(1, 1)
	outline.BackgroundTransparency = 1
	outline.BorderSizePixel = 0
	outline.Parent = root

	local stroke = Instance.new("UIStroke")
	stroke.Color = THEME.OutlineColor
	stroke.Thickness = RenderKit.cfg.strokeThickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = outline

	local healthBg = Instance.new("Frame")
	healthBg.Name = "HealthBg"
	healthBg.Size = UDim2.new(0, RenderKit.cfg.healthBarWidth, 1, 0)
	healthBg.Position = UDim2.fromOffset(-(RenderKit.cfg.healthBarWidth + RenderKit.cfg.healthBarGap), 0)
	healthBg.BackgroundColor3 = THEME.HealthBg
	healthBg.BorderSizePixel = 0
	healthBg.Parent = root

	local healthFill = Instance.new("Frame")
	healthFill.Name = "HealthFill"
	healthFill.AnchorPoint = Vector2.new(0, 1)
	healthFill.Position = UDim2.fromScale(0, 1)
	healthFill.Size = UDim2.fromScale(1, 1)
	healthFill.BackgroundColor3 = THEME.HealthHigh
	healthFill.BorderSizePixel = 0
	healthFill.Parent = healthBg

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, 80, 0, 16)
	nameLabel.Position = UDim2.new(0.5, 0, 0, -18)
	nameLabel.AnchorPoint = Vector2.new(0.5, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = THEME.Font
	nameLabel.Text = ""
	nameLabel.TextColor3 = THEME.Text
	nameLabel.TextStrokeTransparency = 0.35
	nameLabel.TextSize = 12
	nameLabel.Parent = root

	local distLabel = Instance.new("TextLabel")
	distLabel.Name = "DistLabel"
	distLabel.Size = UDim2.new(1, 60, 0, 14)
	distLabel.Position = UDim2.new(0.5, 0, 1, 2)
	distLabel.AnchorPoint = Vector2.new(0.5, 0)
	distLabel.BackgroundTransparency = 1
	distLabel.Font = THEME.FontMono
	distLabel.Text = ""
	distLabel.TextColor3 = THEME.Muted
	distLabel.TextStrokeTransparency = 0.35
	distLabel.TextSize = 11
	distLabel.Parent = root

	return {
		root = root,
		outline = outline,
		stroke = stroke,
		healthBg = healthBg,
		healthFill = healthFill,
		nameLabel = nameLabel,
		distLabel = distLabel,
	}
end

function RenderKit.updateBox(marker, topScreen, bottomScreen, color, name, dist, healthFraction)
	if not topScreen.onScreen and not bottomScreen.onScreen then
		marker.root.Visible = false
		return
	end

	local rawHeight = math.abs(bottomScreen.y - topScreen.y) * 1.35
	local boxHeight = math.max(rawHeight, RenderKit.cfg.minBoxHeight)
	local boxWidth = math.max(boxHeight * RenderKit.cfg.aspectRatio, 8)
	local centerX = (topScreen.x + bottomScreen.x) * 0.5
	local topY = math.min(topScreen.y, bottomScreen.y) - boxHeight * 0.12

	marker.root.Visible = true
	marker.root.Position = UDim2.fromOffset(math.round(centerX - boxWidth * 0.5), math.round(topY))
	marker.root.Size = UDim2.fromOffset(math.round(boxWidth), math.round(boxHeight))

	marker.stroke.Color = color or RenderKit.THEME.OutlineColor

	local clampedHealth = math.clamp(healthFraction ~= nil and healthFraction or 1, 0, 1)
	marker.healthBg.Visible = RenderKit.cfg.showHealth and truthy(cfg.health) == true
	marker.healthFill.Size = UDim2.fromScale(1, clampedHealth)
	if clampedHealth > 0.6 then
		marker.healthFill.BackgroundColor3 = RenderKit.THEME.HealthHigh
	elseif clampedHealth > 0.3 then
		marker.healthFill.BackgroundColor3 = RenderKit.THEME.HealthMid
	else
		marker.healthFill.BackgroundColor3 = RenderKit.THEME.HealthLow
	end

	marker.nameLabel.Visible = RenderKit.cfg.showName and truthy(cfg.names) == true
	marker.nameLabel.Text = name or ""

	marker.distLabel.Visible = RenderKit.cfg.showDistance and truthy(cfg.distance) == true
	if dist ~= nil then
		marker.distLabel.Text = string.format("%.0fm", dist)
	else
		marker.distLabel.Text = ""
	end
end

----------------------------------------------------------------------
-- LineKit (rotated frame vector line with gradient fade)
----------------------------------------------------------------------
local LineKit = {}

LineKit.THEME = {
	LineColor = Color3.fromRGB(34, 211, 238),
	Thickness = 2,
	FadeStartTransparency = 0.65,
	FadeEndTransparency = 0.0,
}

LineKit.cfg = {
	thickness = 2,
	minLength = 1,
	useGradientFade = true,
}

local function ensureLineGradient(frame)
	local existing = frame:FindFirstChildOfClass("UIGradient")
	if existing then
		return existing
	end
	local grad = Instance.new("UIGradient")
	grad.Name = "LineFade"
	grad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, LineKit.THEME.FadeStartTransparency),
		NumberSequenceKeypoint.new(1, LineKit.THEME.FadeEndTransparency),
	})
	grad.Parent = frame
	return grad
end

function LineKit.drawLine(frame, fromVec2, toVec2, color)
	local delta = toVec2 - fromVec2
	local length = delta.Magnitude

	if length < LineKit.cfg.minLength then
		frame.Visible = false
		return
	end

	local mid = (fromVec2 + toVec2) * 0.5
	local angleDeg = math.deg(math.atan2(delta.Y, delta.X))

	frame.Visible = true
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromOffset(mid.X, mid.Y)
	frame.Size = UDim2.fromOffset(length, LineKit.cfg.thickness)
	frame.Rotation = angleDeg
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color or LineKit.THEME.LineColor

	local grad = ensureLineGradient(frame)
	grad.Enabled = LineKit.cfg.useGradientFade
end

function LineKit.init(parent)
	local lineFrame = Instance.new("Frame")
	lineFrame.Name = "VectorLine"
	lineFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	lineFrame.BorderSizePixel = 0
	lineFrame.BackgroundColor3 = LineKit.THEME.LineColor
	lineFrame.Visible = false
	ensureLineGradient(lineFrame)
	if parent then
		lineFrame.Parent = parent
	end
	return lineFrame
end

----------------------------------------------------------------------
-- ScanKit (PlayerGui button scanner with cache + own-GUI skip)
----------------------------------------------------------------------
local ScanKit = {}

ScanKit.THEME = {
	Highlight = Color3.fromRGB(34, 211, 238),
}

ScanKit.cfg = {
	cacheDuration = 0.15,
	minWidth = 1,
	minHeight = 1,
	ignoreNames = {
		RivalsKitDeck = true,
		RivalsKitOverlay = true,
		RivalsKitChams = true,
	},
}

local _scanCache = nil
local _scanTime = 0
local _scanRoot = nil

local function scanRoot()
	if _scanRoot then
		return _scanRoot
	end
	local player = Players.LocalPlayer
	if player then
		return player:FindFirstChildOfClass("PlayerGui")
	end
	return nil
end

local function isNodeVisible(node)
	if node.ClassName == "ScreenGui" then
		return node.Enabled ~= false
	end
	if node:IsA("GuiObject") then
		if not node.Visible then
			return false
		end
		local size = node.AbsoluteSize
		if size == nil then
			return true
		end
		if size.X < ScanKit.cfg.minWidth or size.Y < ScanKit.cfg.minHeight then
			return false
		end
	end
	return true
end

local function extractText(button)
	if button:IsA("TextButton") then
		return button.Text or ""
	end
	local childLabel = button:FindFirstChildOfClass("TextLabel")
	if childLabel then
		return childLabel.Text or ""
	end
	return button.Name or ""
end

local function walkTree(node, out)
	if not isNodeVisible(node) then
		return
	end

	if node:IsA("TextButton") or node:IsA("ImageButton") then
		local absPos = node.AbsolutePosition
		local absSize = node.AbsoluteSize
		if absPos ~= nil and absSize ~= nil then
			table.insert(out, {
				instance = node,
				text = extractText(node),
				center = absPos + absSize * 0.5,
			})
		end
	end

	for _, child in ipairs(node:GetChildren()) do
		walkTree(child, out)
	end
end

function ScanKit.scan(forceRefresh)
	local now = os.clock()
	if not forceRefresh and _scanCache ~= nil and (now - _scanTime) < ScanKit.cfg.cacheDuration then
		return _scanCache
	end

	local results = {}
	local root = scanRoot()
	if root then
		for _, child in ipairs(root:GetChildren()) do
			if not ScanKit.cfg.ignoreNames[child.Name] then
				walkTree(child, results)
			end
		end
	end

	_scanCache = results
	_scanTime = now
	return results
end

function ScanKit.invalidate()
	_scanCache = nil
	_scanTime = 0
end

function ScanKit.find(text, exact)
	local entries = ScanKit.scan(false)
	if exact then
		for _, entry in ipairs(entries) do
			if entry.text == text then
				return entry
			end
		end
		return nil
	end

	local needle = string.lower(tostring(text))
	if needle == "" then
		return nil
	end
	for _, entry in ipairs(entries) do
		if string.find(string.lower(entry.text), needle, 1, true) ~= nil then
			return entry
		end
	end
	return nil
end

function ScanKit.init(root)
	_scanRoot = root
	ScanKit.invalidate()
	return ScanKit
end

----------------------------------------------------------------------
-- ClickKit (firesignal first, VirtualUser fallback)
----------------------------------------------------------------------
local ClickKit = {}

ClickKit.cfg = {
	preferSignal = true,
	invalidateAfterClick = true,
}

local function tryFireSignal(button)
	local fireFn = nil
	local ok = pcall(function()
		fireFn = firesignal
	end)
	if not ok or typeof(fireFn) ~= "function" then
		return false
	end
	local fired = pcall(fireFn, button.MouseButton1Click)
	return fired
end

local function tryVirtualClick(center)
	local ok = pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton1(center)
	end)
	return ok
end

function ClickKit.click(entry)
	if not entry or not entry.instance then
		return false, "invalid_entry"
	end

	local button = entry.instance
	local center = entry.center or (button.AbsolutePosition + button.AbsoluteSize * 0.5)
	local success = false
	local method = "none"

	if ClickKit.cfg.preferSignal and tryFireSignal(button) then
		success = true
		method = "MouseButton1Click"
	elseif tryVirtualClick(center) then
		success = true
		method = "VirtualUser"
	else
		method = "failed"
	end

	if ClickKit.cfg.invalidateAfterClick then
		ScanKit.invalidate()
	end

	return success, method
end

----------------------------------------------------------------------
-- RedirectKit (Antigravity luau-vec-kit port, plain Lua)
----------------------------------------------------------------------
local RedirectKit = {}

local MIN_TARGET_DIST = 0.05
local MIN_SHOT_LEN = 0.5
local MAX_SHOT_LEN = 600
local SHORT_VEC_MAX = 1.5
local STRICT_DOT = 0.55
local LOOSE_DOT = 0.30
local RK_EPSILON = 1e-6

local function rkIsFinite(n)
	return n == n and n ~= math.huge and n ~= -math.huge
end

local function rkIsFiniteVec(v)
	return v ~= nil and rkIsFinite(v.X) and rkIsFinite(v.Y) and rkIsFinite(v.Z)
end

local function rkSlerpUnit(fromDir, toDir, alpha)
	local dot = math.clamp(fromDir:Dot(toDir), -1, 1)
	if dot > 0.9999 then
		return fromDir:Lerp(toDir, alpha).Unit
	end
	if dot < -0.9999 then
		local axis
		if math.abs(fromDir.Y) < 0.9 then
			axis = Vector3.new(0, 1, 0)
		else
			axis = Vector3.new(1, 0, 0)
		end
		local ortho = fromDir:Cross(axis).Unit
		local angle = math.pi * alpha
		return (fromDir * math.cos(angle) + ortho * math.sin(angle)).Unit
	end
	local theta = math.acos(dot)
	local sinTheta = math.sin(theta)
	return (fromDir * (math.sin((1 - alpha) * theta) / sinTheta) + toDir * (math.sin(alpha * theta) / sinTheta)).Unit
end

-- unit direction from origin toward target, or nil when closer than 0.05 studs
function RedirectKit.unitToward(origin, target)
	if not (rkIsFiniteVec(origin) and rkIsFiniteVec(target)) then
		return nil
	end
	local delta = target - origin
	local dist = delta.Magnitude
	if dist < MIN_TARGET_DIST then
		return nil
	end
	return delta / dist
end

-- true when vec is a unit/short direction or longer displacement vector in
-- [0.5, 600] studs pointing near lookDir (0.55 strict, 0.30 loose)
function RedirectKit.looksLikeShot(vec, lookDir, loose)
	if not (rkIsFiniteVec(vec) and rkIsFiniteVec(lookDir)) then
		return false
	end
	local lookMag = lookDir.Magnitude
	local vecMag = vec.Magnitude
	if lookMag < RK_EPSILON or vecMag < MIN_SHOT_LEN or vecMag > MAX_SHOT_LEN then
		return false
	end
	local threshold = loose and LOOSE_DOT or STRICT_DOT
	local dot = (vec / vecMag):Dot(lookDir / lookMag)
	if vecMag <= SHORT_VEC_MAX then
		return dot >= threshold
	end
	return dot >= threshold
end

-- blends originalDir toward targetPos only when the angular gap from actorLook
-- is under maxAngleDeg; otherwise returns nil
function RedirectKit.remapFraction(actorOrigin, actorLook, originalDir, targetPos, maxAngleDeg, blendWeight)
	if not (
		rkIsFiniteVec(actorOrigin)
		and rkIsFiniteVec(actorLook)
		and rkIsFiniteVec(originalDir)
		and rkIsFiniteVec(targetPos)
		and rkIsFinite(maxAngleDeg)
		and maxAngleDeg > 0
	) then
		return nil
	end
	local lookMag = actorLook.Magnitude
	local origMag = originalDir.Magnitude
	local targetDir = RedirectKit.unitToward(actorOrigin, targetPos)
	if lookMag < RK_EPSILON or origMag < RK_EPSILON or targetDir == nil then
		return nil
	end
	local cosGap = math.clamp((actorLook / lookMag):Dot(targetDir), -1, 1)
	local angleDeg = math.deg(math.acos(cosGap))
	if angleDeg >= maxAngleDeg then
		return nil
	end
	local alpha
	if blendWeight ~= nil and rkIsFinite(blendWeight) then
		alpha = math.clamp(blendWeight, 0, 1)
	else
		alpha = math.clamp(1 - (angleDeg / maxAngleDeg), 0, 1)
	end
	return rkSlerpUnit(originalDir / origMag, targetDir, alpha)
end

-- intersects ray (origin, dir) with horizontal plane y = planeY -> x, z, distance
function RedirectKit.planeIntersect(origin, dir, planeY)
	if not (rkIsFiniteVec(origin) and rkIsFiniteVec(dir) and rkIsFinite(planeY)) then
		return nil, nil, nil
	end
	local mag = dir.Magnitude
	if mag < RK_EPSILON then
		return nil, nil, nil
	end
	local unitDir = dir / mag
	if math.abs(unitDir.Y) < RK_EPSILON then
		return nil, nil, nil
	end
	local dist = (planeY - origin.Y) / unitDir.Y
	if dist < 0 or not rkIsFinite(dist) then
		return nil, nil, nil
	end
	return origin.X + unitDir.X * dist, origin.Z + unitDir.Z * dist, dist
end

----------------------------------------------------------------------
-- CamGuard (Antigravity luau-vec-kit port, plain Lua)
----------------------------------------------------------------------
local CamGuard = {}
local CAM_EPS = 1e-4
local camSnapshots = setmetatable({}, { __mode = "k" })

function CamGuard.compare(a, b, epsilon)
	local eps = CAM_EPS
	if epsilon ~= nil then
		eps = epsilon
	end
	if not rkIsFinite(eps) or eps < 0 then
		return false
	end
	local posA, posB = a.Position, b.Position
	local lookA, lookB = a.LookVector, b.LookVector
	if not (rkIsFiniteVec(posA) and rkIsFiniteVec(posB) and rkIsFiniteVec(lookA) and rkIsFiniteVec(lookB)) then
		return false
	end
	local posDelta = (posA - posB).Magnitude
	local lookDelta = (lookA - lookB).Magnitude
	return rkIsFinite(posDelta) and rkIsFinite(lookDelta) and posDelta <= eps and lookDelta <= eps
end

function CamGuard.snapshot(camera)
	local cf = camera.CFrame
	camSnapshots[camera] = cf
	return cf
end

function CamGuard.getSnapshot(camera)
	return camSnapshots[camera]
end

function CamGuard.unchanged(camera, epsilon)
	local saved = camSnapshots[camera]
	if saved == nil then
		return false
	end
	return CamGuard.compare(camera.CFrame, saved, epsilon)
end
----------------------------------------------------------------------
-- Hitbox expander
----------------------------------------------------------------------
local hitboxes = {}

-- Set while our own script thread talks to hooked APIs (namecall wrapper pass-through).
local scriptBypass = false

local function clearHitbox(model)
	local part = hitboxes[model]
	if part ~= nil then
		pcall(function()
			part:Destroy()
		end)
		hitboxes[model] = nil
	end
end

local function applyHitbox(head)
	if not truthy(cfg.hitbox) or head == nil then
		return
	end
	local model = head.Parent
	if model == nil or not model:IsA("Model") then
		return
	end
	local existing = hitboxes[model]
	if existing ~= nil and existing.Parent ~= nil then
		return
	end
	pcall(function()
		local box = Instance.new("Part")
		box.Name = "hb"
		box.Size = Vector3.new(4.2, 5.6, 4.2)
		box.Transparency = 1
		box.CanCollide = false
		box.CanQuery = true
		box.CanTouch = false
		box.Anchored = false
		box.Massless = true
		box.CFrame = head.CFrame
		box.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = box
		weld.Part1 = head
		weld.Parent = box
		hitboxes[model] = box
	end)
end

----------------------------------------------------------------------
-- Shared targeting helpers
----------------------------------------------------------------------
local AIM_KEYS = {
	always = true,
	rmb = Enum.UserInputType.MouseButton2,
	lmb = Enum.UserInputType.MouseButton1,
	e = Enum.KeyCode.E,
	q = Enum.KeyCode.Q,
	shift = Enum.KeyCode.LeftShift,
	caps = Enum.KeyCode.CapsLock,
}

local aimToggle = false

local function aimInputDown()
	if cfg.aim_key == "always" then
		return true
	end
	local key = AIM_KEYS[cfg.aim_key] or AIM_KEYS.rmb
	local ok, down = pcall(function()
		if key.EnumType == Enum.UserInputType then
			return UserInputService:IsMouseButtonPressed(key)
		end
		return UserInputService:IsKeyDown(key)
	end)
	return ok and down == true
end

local function isTeammate(player)
	if not truthy(cfg.teamcheck) then
		return false
	end
	if player.Team == nil or LocalPlayer.Team == nil then
		return false
	end
	return player.Team == LocalPlayer.Team
end

local function canSee(targetPart)
	local camera = Workspace.CurrentCamera
	if camera == nil or targetPart == nil then
		return false
	end
	local origin = camera.CFrame.Position
	local delta = targetPart.Position - origin
	if delta.Magnitude < 1 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	local ignore = { camera }
	if LocalPlayer.Character then
		table.insert(ignore, LocalPlayer.Character)
	end
	if targetPart.Parent then
		table.insert(ignore, targetPart.Parent)
	end
	params.FilterDescendantsInstances = ignore
	local result = nil
	scriptBypass = true
	local ok = pcall(function()
		result = Workspace:Raycast(origin, delta, params)
	end)
	scriptBypass = false
	if not ok then
		return false
	end
	if result == nil then
		return true
	end
	-- thin cover / edge grazes count as visible, same tolerance as public kits
	return (result.Position - targetPart.Position).Magnitude < 4
end

local function targetPartOf(character)
	if character == nil then
		return nil
	end
	for _, name in ipairs({ "Head", "UpperTorso", "Torso", "HumanoidRootPart" }) do
		local part = character:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	return nil
end

local npcCache = {}
local npcClock = 0

local function findRigHead(model)
	local head = model:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		return head
	end
	for _, name in ipairs({ "UpperTorso", "Torso", "HumanoidRootPart" }) do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			return part
		end
	end
	for _, child in ipairs(model:GetChildren()) do
		if child:IsA("Model") then
			local nested = findRigHead(child)
			if nested then
				return nested
			end
		end
	end
	return nil
end

local function refreshNpcs()
	if not truthy(cfg.bots) then
		npcCache = {}
		return
	end
	local now = os.clock()
	if now - npcClock < 2.0 then
		return
	end
	npcClock = now

	local list = {}
	local localCharacter = LocalPlayer.Character
	-- bounded breadth-first walk: shallow parts of the tree only, so big maps stay cheap
	local queue = { Workspace }
	local index = 1
	local scanned = 0
	while index <= #queue and scanned < 1200 and #list < 64 do
		local node = queue[index]
		index = index + 1
		for _, child in ipairs(node:GetChildren()) do
			scanned = scanned + 1
			if scanned > 1200 then
				break
			end
			queue[#queue + 1] = child
			if child:IsA("Model") and child ~= localCharacter then
				if Players:GetPlayerFromCharacter(child) == nil then
					local part = findRigHead(child)
					if part then
						list[#list + 1] = {
							model = child,
							part = part,
							humanoid = child:FindFirstChildOfClass("Humanoid"),
						}
					end
				end
			end
		end
	end
	npcCache = list
end

local function pickTarget(camera, center)
	local fov = tonumber(cfg.aim_fov) or 140
	local best = nil
	local bestScore = math.huge

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer and not isTeammate(player) then
			local character = player.Character
			local head = targetPartOf(character)
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if head and humanoid and humanoid.Health > 0 then
				local point, onScreen = camera:WorldToViewportPoint(head.Position)
				if point.Z > 0 and onScreen then
					local delta = (Vector2.new(point.X, point.Y) - center).Magnitude
					if delta <= fov and delta < bestScore then
						if not truthy(cfg.wallcheck) or canSee(head) then
							best = head
							bestScore = delta
						end
					end
				end
			end
		end
	end

	refreshNpcs()
	for _, npc in ipairs(npcCache) do
		local head = npc.part
		if head.Parent ~= nil and (npc.humanoid == nil or npc.humanoid.Health > 0) then
			local point, onScreen = camera:WorldToViewportPoint(head.Position)
			if point.Z > 0 and onScreen then
				local delta = (Vector2.new(point.X, point.Y) - center).Magnitude
				if delta <= fov and delta < bestScore then
					best = head
					bestScore = delta
				end
			end
		end
	end

	return best
end

local function pickSilent(camera, center)
	local fov = tonumber(cfg.silent_fov) or 200
	local best = nil
	local bestScore = math.huge

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer and not isTeammate(player) then
			local character = player.Character
			local part = targetPartOf(character)
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if part and humanoid and humanoid.Health > 0 then
				local point, onScreen = camera:WorldToViewportPoint(part.Position)
				if point.Z > 0 and onScreen then
					local delta = (Vector2.new(point.X, point.Y) - center).Magnitude
					if delta <= fov and delta < bestScore then
						best = part
						bestScore = delta
					end
				end
			end
		end
	end

	refreshNpcs()
	for _, npc in ipairs(npcCache) do
		local part = npc.part
		if part.Parent ~= nil and (npc.humanoid == nil or npc.humanoid.Health > 0) then
			local point, onScreen = camera:WorldToViewportPoint(part.Position)
			if point.Z > 0 and onScreen then
				local delta = (Vector2.new(point.X, point.Y) - center).Magnitude
				if delta <= fov and delta < bestScore then
					best = part
					bestScore = delta
				end
			end
		end
	end

	-- one visibility test, on the winner only
	if best ~= nil and truthy(cfg.silent_wallcheck) and not canSee(best) then
		return nil
	end

	return best
end

local function targetStillValid(part, camera, center)
	if part == nil or part.Parent == nil then
		return false
	end
	local humanoid = part.Parent:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return false
	end
	local point, onScreen = camera:WorldToViewportPoint(part.Position)
	if point.Z <= 0 or not onScreen then
		return false
	end
	local delta = (Vector2.new(point.X, point.Y) - center).Magnitude
	-- 1.3x the acquire radius: once locked the target survives fast strafes
	-- and recoil kick instead of being dropped in the middle of a burst.
	if delta > (tonumber(cfg.aim_fov) or 140) * 1.3 then
		return false
	end
	if truthy(cfg.wallcheck) and not canSee(part) then
		return false
	end
	return true
end

----------------------------------------------------------------------
-- Silent aim (mouse + namecall hooks)
----------------------------------------------------------------------
-- Fields marked (cache) are refreshed once per frame on the script thread.
-- Hooks only read these plain values, so no Roblox API runs inside __index/__namecall.
local silentState = {
	ready = false,
	namecallOk = false,
	active = false,
	hits = 0,
	targetPos = nil,
	targetPart = nil,
	targetCFrame = nil, -- (cache) CFrame.new(targetPos)
	camPos = nil, -- (cache) camera position
	look = nil, -- (cache) camera LookVector
	unit = nil, -- (cache) unit vector camPos -> targetPos
	mouseHitPos = nil, -- (cache) real mouse.Hit position
	mouseTarget = nil, -- (cache) real mouse.Target
	lmbDown = false, -- (cache) MouseButton1 held
	lastEvent = "",
	events = {},
}

local oldIndexRef = nil
local oldNamecallRef = nil
local loggedRemotes = {}
local tracerUntil = 0
local lastTargetName = ""
local lastLoggedHits = 0
local lastTracerHits = 0
local mouseBypass = false
local pendingRemoteName = nil

local function pushEvent(tag)
	if tag == nil then
		return
	end
	silentState.lastEvent = tag
	local events = silentState.events
	events[#events + 1] = tag
	while #events > 5 do
		table.remove(events, 1)
	end
end

-- Hook-safe: counters only. Logging, LMB polling and tracer timing run on the
-- script thread in flushSilentEvents(), never inside a metamethod.
local function noteRedirect(tag)
	silentState.hits = silentState.hits + 1
	pushEvent(tag)
end

-- Called from updateSilent on the script thread after hooks may have bumped hits.
local function flushSilentEvents()
	local hits = silentState.hits
	if hits == lastLoggedHits then
		return
	end
	if pendingRemoteName ~= nil then
		log("hit", "shot remote: " .. pendingRemoteName)
		pendingRemoteName = nil
	end
	lastLoggedHits = hits
	if hits <= 3 or hits % 10 == 0 then
		log("hit", string.format("%s  redirect #%d", silentState.lastEvent, hits))
	end
	if hits ~= lastTracerHits and silentState.lmbDown then
		lastTracerHits = hits
		tracerUntil = os.clock() + 0.12
	end
end

-- Script-thread read of the real Mouse fields with the index hook bypassed.
local function refreshMouseCache()
	mouseBypass = true
	local ok = pcall(function()
		local hit = mouse.Hit
		silentState.mouseHitPos = hit ~= nil and hit.Position or nil
		silentState.mouseTarget = mouse.Target
	end)
	mouseBypass = false
	if not ok then
		silentState.mouseHitPos = nil
		silentState.mouseTarget = nil
	end
end

local function aimedUnit(origin, tag)
	local pos = silentState.targetPos
	if pos == nil then
		return nil
	end
	local unit = RedirectKit.unitToward(origin, pos)
	if unit == nil then
		return nil
	end
	noteRedirect(tag)
	return unit
end

local SHOT_REMOTES = {
	UseItem = true,
	SnowballThrow = true,
	Shoot = true,
	Fire = true,
	FireWeapon = true,
	Gun = true,
	Bullet = true,
	Attack = true,
	Swing = true,
	Cast = true,
	Hit = true,
	Melee = true,
}

local SHOOT_WORDS = { "shoot", "fire", "bullet", "gun", "shot", "damage", "attack", "swing", "throw", "melee", "cast" }

local function isShootRemoteName(name)
	if type(name) ~= "string" then
		return false
	end
	if SHOT_REMOTES[name] == true then
		return true
	end
	local lower = string.lower(name)
	for _, word in ipairs(SHOOT_WORDS) do
		if string.find(lower, word, 1, true) ~= nil then
			return true
		end
	end
	return false
end

-- Blunt remote rewrite: every Vector3 becomes the target position, every
-- CFrame points at it, every Ray starts on it. Same approach as the public
-- Rivals silent-aim scripts; only called for shoot-named remotes.
local function rewriteShotArgsBlunt(...)
	local args = table.pack(...)
	local target = silentState.targetPos
	if target == nil then
		return nil
	end
	local changedAny = false
	for index = 1, args.n do
		local value = args[index]
		local kind = typeof(value)
		if kind == "Vector3" then
			args[index] = target
			changedAny = true
		elseif kind == "CFrame" then
			args[index] = CFrame.new(target)
			changedAny = true
		elseif kind == "Ray" then
			args[index] = Ray.new(target, value.Direction)
			changedAny = true
		elseif kind == "table" then
			local ok, copy = pcall(function()
				local changed = false
				local result = {}
				for k, v in pairs(value) do
					local vk = typeof(v)
					if vk == "Vector3" then
						result[k] = target
						changed = true
					elseif vk == "CFrame" then
						result[k] = CFrame.new(target)
						changed = true
					else
						result[k] = v
					end
				end
				if not changed then
					return nil
				end
				return result
			end)
			if ok and copy ~= nil then
				args[index] = copy
				changedAny = true
			end
		end
	end
	if not changedAny then
		return nil
	end
	noteRedirect("remote-shot")
	return args
end

-- rewrite shot arguments fired at the server (origin/direction/ray/mouse target)
local function rewriteValue(value, ctx, depth)
	local kind = typeof(value)
	if kind == "Vector3" then
		local magnitude = value.Magnitude
		local hitRadius = ctx.loose and 30 or 15
		if ctx.mouseHit ~= nil and (value - ctx.mouseHit).Magnitude < hitRadius then
			return silentState.targetPos, true
		elseif magnitude > 0.5 and magnitude <= 600 then
			if RedirectKit.looksLikeShot(value, ctx.look, ctx.loose) then
				return ctx.unit * magnitude, true
			end
			local remapped = nil
			-- never remap a vector that sits on the camera position (origin arg)
			if (value - ctx.origin).Magnitude >= 0.5 then
				remapped = RedirectKit.remapFraction(ctx.origin, ctx.look, value, silentState.targetPos, ctx.loose and 110 or 84, 1)
			end
			if remapped ~= nil then
				return remapped * magnitude, true
			end
		end
	elseif kind == "Ray" then
		return Ray.new(value.Origin, ctx.unit * value.Direction.Magnitude), true
	elseif kind == "CFrame" then
		return CFrame.lookAt(value.Position, silentState.targetPos), true
	elseif kind == "Instance" then
		local targetPart = silentState.targetPart
		if targetPart ~= nil then
			if value == ctx.mouseTarget then
				return targetPart, true
			end
			if ctx.loose then
				local targetModel = targetPart.Parent
				-- dot-calls only: indexing is safe in a hook, a nested :namecall is not
				if value.IsA(value, "Humanoid") then
					local aimedHumanoid = targetModel and targetModel.FindFirstChildOfClass(targetModel, "Humanoid")
					if aimedHumanoid ~= nil and value ~= aimedHumanoid then
						return aimedHumanoid, true
					end
				elseif value.IsA(value, "Model") then
					if targetModel ~= nil and value ~= targetModel then
						return targetModel, true
					end
				elseif value.IsA(value, "Player") then
					local aimedPlayer = targetModel and Players.GetPlayerFromCharacter(Players, targetModel)
					if aimedPlayer ~= nil and value ~= aimedPlayer then
						return aimedPlayer, true
					end
				elseif value.IsA(value, "BasePart") then
					local owner = value.Parent
					if owner ~= nil and owner ~= targetModel and value ~= targetPart then
						return targetPart, true
					end
				end
			end
		end
	elseif kind == "table" and depth < 3 then
		local copy = nil
		for key, inner in pairs(value) do
			local replaced, changed = rewriteValue(inner, ctx, depth + 1)
			if changed then
				if copy == nil then
					copy = {}
					for k, v in pairs(value) do
						copy[k] = v
					end
				end
				copy[key] = replaced
			end
		end
		if copy ~= nil then
			return copy, true
		end
	end
	return value, false
end

local function rewriteShotArgs(tag, loose, ...)
	local args = table.pack(...)
	-- cached on the script thread; no Mouse / camera reads inside the hook
	local origin = silentState.camPos
	local look = silentState.look
	if origin == nil or look == nil or silentState.targetPos == nil then
		return nil
	end

	local unit = aimedUnit(origin, tag)
	if unit == nil then
		return nil
	end

	local ctx = {
		unit = unit,
		look = look,
		origin = origin,
		mouseHit = silentState.mouseHitPos,
		mouseTarget = silentState.mouseTarget,
		loose = loose == true,
	}
	local changedAny = false
	for index = 1, args.n do
		local replaced, changed = rewriteValue(args[index], ctx, 0)
		if changed then
			args[index] = replaced
			changedAny = true
		end
	end

	if not changedAny then
		return nil
	end
	return args
end

-- Resolve executor primitives from the global env or getgenv(), so executors
-- that only publish them on the shared table still get picked up.
local function execGlobal(name)
	local direct = nil
	if name == "hookmetamethod" then
		direct = hookmetamethod
	elseif name == "getrawmetatable" then
		direct = getrawmetatable
	elseif name == "setreadonly" then
		direct = setreadonly
	elseif name == "getnamecallmethod" then
		direct = getnamecallmethod
	elseif name == "newcclosure" then
		direct = newcclosure
	elseif name == "checkcaller" then
		direct = checkcaller
	elseif name == "mousemoverel" then
		direct = mousemoverel
	elseif name == "mouse1click" then
		direct = mouse1click
	elseif name == "identifyexecutor" then
		direct = identifyexecutor
	elseif name == "hookfunction" then
		direct = hookfunction
	end
	if type(direct) == "function" then
		return direct
	end
	local ok, genv = pcall(function()
		return getgenv()
	end)
	if ok and type(genv) == "table" and type(genv[name]) == "function" then
		return genv[name]
	end
	return nil
end

local hookMM = execGlobal("hookmetamethod")
local getRaw = execGlobal("getrawmetatable")
local setRO = execGlobal("setreadonly")
local getNC = execGlobal("getnamecallmethod")
local makeCClosure = execGlobal("newcclosure")
local checkCallerFn = execGlobal("checkcaller")

-- Only rewrite calls that originate inside the game. Without this guard our
-- own reads come back through the hook and feed on themselves.
local hasCheckCaller = checkCallerFn ~= nil

local function callerIsScript()
	if not hasCheckCaller then
		return false
	end
	local ok, result = pcall(checkCallerFn)
	return ok and result == true
end

local function closure(fn)
	if makeCClosure ~= nil then
		local ok, wrapped = pcall(makeCClosure, fn)
		if ok and type(wrapped) == "function" then
			return wrapped
		end
	end
	return fn
end

-- Hook body: reads cached values only, returns handled, result.
local function indexHook(self, key)
	if not silentState.active then
		return false
	end
	if key == "Hit" then
		if silentState.targetCFrame ~= nil then
			noteRedirect("mouse.Hit")
			return true, silentState.targetCFrame
		end
	elseif key == "Target" then
		noteRedirect("mouse.Target")
		return true, silentState.targetPart
	elseif key == "UnitRay" then
		if silentState.camPos ~= nil and silentState.unit ~= nil then
			noteRedirect("mouse.UnitRay")
			return true, Ray.new(silentState.camPos, silentState.unit)
		end
	elseif key == "Origin" then
		if silentState.camPos ~= nil then
			return true, silentState.camPos
		end
	end
	return false
end

-- Returns handled, result. "handled" must be explicit because the original
-- method often returns nil (FireServer does): a nil result is still final,
-- otherwise the wrapper would fall through and fire the original args too.
local function namecallHook(self, ...)
	if not silentState.active then
		return false
	end
	local method = nil
	if getNC ~= nil then
		method = getNC()
	end
	if method == nil then
		return false
	end
	local camPos = silentState.camPos
	local look = silentState.look

	if method == "ScreenPointToRay" or method == "ViewportPointToRay" then
		if camPos ~= nil and silentState.unit ~= nil then
			noteRedirect(method)
			return true, Ray.new(camPos, silentState.unit)
		end
	elseif method == "Raycast" then
		local origin, direction, params = ...
		if typeof(origin) == "Vector3" and typeof(direction) == "Vector3" and camPos ~= nil and look ~= nil then
			local len = direction.Magnitude
			if len > 0.1 then
				-- Rivals casts from the gun muzzle, so "starts near the camera" gets
				-- a generous radius; otherwise accept anything aimed near our look.
				local fromCam = (origin - camPos).Magnitude < 60
				if fromCam or (direction / len):Dot(look) > 0 then
					local unit = aimedUnit(origin, "Raycast")
					if unit ~= nil then
						return true, oldNamecallRef(self, origin, unit * len, params)
					end
				end
			end
		end
	elseif method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist" then
		local ray = ...
		if typeof(ray) == "Ray" and camPos ~= nil and look ~= nil then
			local len = ray.Direction.Magnitude
			if len > 0.1 and (ray.Origin - camPos).Magnitude < 60 and (ray.Direction / len):Dot(look) > 0 then
				local unit = aimedUnit(ray.Origin, method)
				if unit ~= nil then
					return true, oldNamecallRef(self, Ray.new(ray.Origin, unit * len), select(2, ...))
				end
			end
		end
	elseif method == "FireServer" or method == "InvokeServer" then
		-- Shoot remotes get every shot vector replaced with the target head
		-- position, the pattern known to land hits in Rivals. No trigger gate.
		if silentState.targetPos ~= nil then
			local okName, remoteName = pcall(function()
				return self.Name
			end)
			if okName and isShootRemoteName(remoteName) then
				local rewritten = rewriteShotArgsBlunt(...)
				if rewritten ~= nil then
					if not loggedRemotes[self] then
						loggedRemotes[self] = true
						pendingRemoteName = tostring(remoteName)
					end
					return true, oldNamecallRef(self, table.unpack(rewritten, 1, rewritten.n))
				end
			end
		end
	end

	return false
end

-- Lean wrappers: everything that is not a live mouse read (index) or a live
-- redirect (namecall) passes straight through to the executor's original.
local function indexWrapper(self, key)
	if self == mouse and not mouseBypass and silentState.active and silentState.targetPos ~= nil
		and not callerIsScript() and oldIndexRef ~= nil then
		local ok, handled, result = pcall(indexHook, self, key)
		if ok and handled then
			return result
		end
	end
	if oldIndexRef == nil then
		return nil
	end
	return oldIndexRef(self, key)
end

local function namecallWrapper(self, ...)
	if silentState.active and not scriptBypass and oldNamecallRef ~= nil and not callerIsScript() then
		local ok, handled, result = pcall(namecallHook, self, ...)
		if ok and handled then
			return result
		end
	end
	if oldNamecallRef == nil then
		return nil
	end
	return oldNamecallRef(self, ...)
end

local function installOne(mm, method, wrapper)
	local ok, old = pcall(mm, game, method, closure(wrapper))
	if ok and old ~= nil then
		return old, true
	end
	return nil, ok
end

local function installSilentHooks()
	if hookMM ~= nil then
		local idxOld, idxOk = installOne(hookMM, "__index", indexWrapper)
		if idxOk then
			oldIndexRef = idxOld
		end
		local ncOld, ncOk = installOne(hookMM, "__namecall", namecallWrapper)
		if ncOk then
			oldNamecallRef = ncOld
		end
		if idxOk or ncOk then
			-- a hook that lost its original would break every game call, so only
			-- report ready when both originals came back callable
			silentState.ready = idxOk and ncOk and oldIndexRef ~= nil and oldNamecallRef ~= nil
			silentState.namecallOk = ncOk and oldNamecallRef ~= nil and getNC ~= nil
			if silentState.ready then
				log("ok", "hooks installed via hookmetamethod")
			else
				log("warn", "hookmetamethod returned no original; hooks left idle")
			end
			return silentState.ready
		end
	end

	local mt = nil
	if getRaw ~= nil then
		local ok, result = pcall(getRaw, game)
		if ok then
			mt = result
		end
	end

	if mt and setRO ~= nil and getNC ~= nil then
		local oldIndex = mt.__index
		local oldNamecall = mt.__namecall
		if oldIndex == nil and oldNamecall == nil then
			log("warn", "game metatable has no __index/__namecall to wrap")
			return false
		end
		oldIndexRef = function(_, ...)
			return oldIndex(...)
		end
		oldNamecallRef = function(_, ...)
			return oldNamecall(...)
		end
		local ok = pcall(function()
			setRO(mt, false)
			mt.__index = closure(indexWrapper)
			mt.__namecall = closure(namecallWrapper)
			setRO(mt, true)
		end)
		if ok then
			silentState.ready = true
			silentState.namecallOk = true
			log("ok", "hooks installed via getrawmetatable")
			return true
		end
		log("warn", "getrawmetatable present but the metatable is locked")
	end

	return false
end

pcall(installSilentHooks)

-- executor primitives that work without metamethod hooks
local moveMouseFn = execGlobal("mousemoverel")
local clickMouseFn = execGlobal("mouse1click")
local canMoveMouse = moveMouseFn ~= nil
local canClick = clickMouseFn ~= nil

do
	local executor = "unknown"
	local identifyFn = execGlobal("identifyexecutor")
	pcall(function()
		if identifyFn ~= nil then
			executor = identifyFn()
		end
	end)
	log("info", string.format("executor %s  mouse-move %s  click %s",
		executor,
		canMoveMouse and "yes" or "no",
		canClick and "yes" or "no"))
end

-- one short on-screen line only when a hook is missing, auto-clears
local function hookToast(text)
	local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "RivalsKitHookNotice"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 90
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromOffset(520, 22)
	label.Position = UDim2.fromOffset(16, 16)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = Color3.fromRGB(255, 196, 120)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = text
	label.Parent = gui
	gui.Parent = playerGui
	task.delay(7, function()
		if gui.Parent then
			gui:Destroy()
		end
	end)
end

if not silentState.ready then
	pcall(hookToast, "silent aim off - executor blocks hooks")
	log("warn", "index hook BLOCKED - this executor will not let a script bend shots")
else
	log("ok", "index hook READY")
end
if not silentState.namecallOk then
	log("warn", "namecall hook BLOCKED - remote arguments cannot be rewritten")
else
	log("ok", "namecall hook READY")
end

if not silentState.ready then
	log("warn", "no hooks - silent aim idle, camera stays untouched")
	log("warn", "swap to an executor with metamethod hooks for silent aim")
end

local function updateSilent(camera, center)
	silentState.active = false
	silentState.targetPos = nil
	silentState.targetPart = nil
	silentState.targetCFrame = nil
	silentState.unit = nil

	local okBtn, down = pcall(function()
		return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
	end)
	silentState.lmbDown = okBtn and down == true

	if not truthy(cfg.hitbox) and next(hitboxes) ~= nil then
		for model in pairs(hitboxes) do
			clearHitbox(model)
		end
	end

	if not truthy(cfg.silent) then
		flushSilentEvents()
		return
	end

	local localHumanoid = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if localHumanoid and localHumanoid.Health <= 0 then
		flushSilentEvents()
		return
	end

	local active = true
	if cfg.silent_mode == "hold" then
		active = aimInputDown()
	end
	if not active then
		flushSilentEvents()
		return
	end

	local head = pickSilent(camera, center)
	if head == nil then
		lastTargetName = ""
		flushSilentEvents()
		return
	end

	local targetName = (head.Parent and head.Parent.Name) or "?"
	if targetName ~= lastTargetName then
		lastTargetName = targetName
		log("info", string.format("target -> %s", targetName))
	end

	local target = head.Position
	-- shot lead is independent of the camera assist lead: the shot needs more
	-- hang time than the view does, so it always uses its own value.
	local prediction = 0.12
	if prediction > 0 then
		local velocity = head.AssemblyLinearVelocity or Vector3.new()
		target = target + velocity * prediction
	end

	-- everything the hook layer needs is cached here, on the script thread
	local camPos = camera.CFrame.Position
	local unit = RedirectKit.unitToward(camPos, target)
	if unit == nil then
		flushSilentEvents()
		return
	end
	silentState.camPos = camPos
	silentState.look = camera.CFrame.LookVector
	silentState.unit = unit
	silentState.targetPos = target
	silentState.targetPart = head
	silentState.targetCFrame = CFrame.new(target)
	silentState.active = true

	refreshMouseCache()
	flushSilentEvents()
	applyHitbox(head)
end

----------------------------------------------------------------------
-- Aim assist (sticky target, angular smoothing, speed clamp)
----------------------------------------------------------------------
local aimLock = { part = nil, untilTime = 0, since = 0 }
local aimPrevDown = false
local aimDebug = { active = false, target = "-", mode = "-", moving = false }

local function isFirstPerson(camera)
	-- Only trust the camera actually sitting on the head, or an explicit
	-- first-person camera mode. MouseBehavior.LockCenter alone is NOT first
	-- person: Rivals locks the cursor during shooting / ADS in third person
	-- too, and switching to mouse-move there swings the camera off target.
	local localCharacter = LocalPlayer.Character
	local localHead = localCharacter and localCharacter:FindFirstChild("Head")
	if localHead ~= nil and (camera.CFrame.Position - localHead.Position).Magnitude < 2.5 then
		return true
	end
	local okMode, mode = pcall(function()
		return LocalPlayer.CameraMode
	end)
	return okMode and mode == Enum.CameraMode.LockFirstPerson
end

local function updateAim(camera, center, dt)
	aimDebug.active = false
	aimDebug.target = "-"
	aimDebug.mode = "-"
	aimDebug.moving = false

	-- The silent path never writes the camera. Only the opt-in aim-assist
	-- block below eases it, and only while the aim key is held/toggled.
	local localHumanoid = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
	if not truthy(cfg.aim) or (localHumanoid and localHumanoid.Health <= 0) then
		aimToggle = false
		aimLock.part = nil
		return
	end

	-- Runs on its own key regardless of silent aim. Silent aim only bends shots
	-- and never writes the camera, so the two do not step on each other.
	local active
	if cfg.aim_mode == "toggle" then
		local down = aimInputDown()
		if down and not aimPrevDown then
			aimToggle = not aimToggle
		end
		aimPrevDown = down
		active = aimToggle
	else
		active = aimInputDown()
		aimToggle = false
		aimPrevDown = active
	end
	if not active then
		aimLock.part = nil
		return
	end

	local targetPart
	if aimLock.part and os.clock() < aimLock.untilTime
		and targetStillValid(aimLock.part, camera, center) then
		targetPart = aimLock.part
	else
		targetPart = pickTarget(camera, center)
		if targetPart ~= aimLock.part then
			aimLock.since = os.clock()
		end
		aimLock.part = targetPart
		aimLock.untilTime = os.clock() + 0.6
	end
	if targetPart == nil then
		return
	end
	aimDebug.active = true
	aimDebug.target = (targetPart.Parent and targetPart.Parent.Name) or "?"

	local target = targetPart.Position
	local prediction = tonumber(cfg.aim_prediction) or 0
	if prediction > 0 then
		local velocity = targetPart.AssemblyLinearVelocity or targetPart.Velocity or Vector3.new()
		target = target + velocity * prediction
	end

	local origin = camera.CFrame.Position
	local offset = target - origin
	if offset.Magnitude < 0.5 then
		return
	end

	local smooth = math.max(tonumber(cfg.aim_smooth) or 30, 0.5)
	local firstPerson = isFirstPerson(camera)
	aimDebug.mode = firstPerson and "fp" or "tp"

	-- First person: the game owns the camera and overwrites CFrame writes, so
	-- move the real mouse. Error is measured from the viewport crosshair, not
	-- the cursor, so GUI inset can never bias where the camera settles.
	if firstPerson and canMoveMouse then
		local point, onScreen = camera:WorldToViewportPoint(target)
		if point.Z <= 0 or not onScreen then
			return
		end
		local dx = point.X - center.X
		local dy = point.Y - center.Y
		if math.abs(dx) <= 0.75 and math.abs(dy) <= 0.75 then
			return
		end
		-- capped below 1 so a single frame never slams the mouse past the
		-- target; the game's own turn-rate then cannot overshoot either.
		local gain = math.clamp(smooth / 45, 0.08, 0.85)
		local cap = 240
		local stepX = math.clamp(dx * gain, -cap, cap)
		local stepY = math.clamp(dy * gain, -cap, cap)
		aimDebug.moving = true
		pcall(function()
			moveMouseFn(stepX, stepY)
		end)
		return
	end

	local currentDir = camera.CFrame.LookVector
	local desiredDir = offset.Unit
	local dot = math.clamp(currentDir:Dot(desiredDir), -1, 1)
	local angle = math.acos(dot)

	if angle <= 0.003 then
		return
	end

	local ease = 1 - math.exp(-smooth * dt)

	-- The hand driving the mouse always wins. More than a few pixels of real
	-- movement in one frame means the player is aiming, so hold off completely
	-- instead of stacking our step on top of theirs and yanking the view.
	local okDelta, mouseDelta = pcall(function()
		return UserInputService:GetMouseDelta()
	end)
	if okDelta and mouseDelta ~= nil and mouseDelta.Magnitude > 3.5 then
		aimLock.since = os.clock()
		return
	end

	-- Ramp in per acquire: the frames right after a fresh lock are the slowest,
	-- so a new target slides into the crosshair instead of snapping to it.
	local held = os.clock() - (aimLock.since or 0)
	local ramp = math.clamp(held / 0.22, 0.15, 1)

	-- Hard ceiling per frame keeps the view under ~4.5 degrees of travel a
	-- frame no matter what the config says, which is what stops the jump.
	local rateCap = math.rad(math.clamp(tonumber(cfg.aim_maxspeed) or 600, 30, 1200)) * dt
	local frameCap = math.rad(4.5)
	local t = math.min(ease * ramp, rateCap / math.max(angle, 0.0001), frameCap / math.max(angle, 0.0001))

	local newDir = currentDir:Lerp(desiredDir, t)
	if newDir.Magnitude < 0.001 then
		return
	end
	newDir = newDir.Unit
	if firstPerson then
		aimDebug.mode = "fp-cam"
	end
	aimDebug.moving = true
	camera.CFrame = CFrame.lookAt(origin, origin + newDir)
end

----------------------------------------------------------------------
-- Executor-level assist: real mouse movement and real clicks.
----------------------------------------------------------------------
local lastClick = 0

local function runInputAssist(camera, center)
	if not truthy(cfg.silent) then
		return
	end

	local pos = silentState.targetPos
	if pos == nil then
		return
	end

	local point, onScreen = camera:WorldToViewportPoint(pos)
	if point.Z <= 0 or not onScreen then
		return
	end

	local dx = point.X - center.X
	local dy = point.Y - center.Y
	local distance = math.sqrt(dx * dx + dy * dy)

	-- cursor aim: nudge the real cursor toward the target with a speed clamp
	if truthy(cfg.cursor_aim) and canMoveMouse and distance > 2 then
		local ease = math.clamp(math.sqrt(distance) * 0.08, 0.02, 0.35)
		local stepX = dx * ease
		local stepY = dy * ease
		pcall(function()
			moveMouseFn(math.floor(stepX), math.floor(stepY))
		end)
	end

	-- trigger bot: click only when the crosshair is already on the target
	if truthy(cfg.triggerbot) and canClick then
		local radius = tonumber(cfg.trig_radius) or 18
		local now = os.clock()
		if distance <= radius
			and now - lastClick > 0.08
			and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
			lastClick = now
			pcall(function()
				clickMouseFn()
			end)
			log("hit", string.format("triggerbot click (%.0f px)", distance))
		end
	end
end

----------------------------------------------------------------------
-- Overlay ScreenGui: render-kit ESP boxes, line-kit tracer, FOV ring,
-- target dot, HUD labels
----------------------------------------------------------------------
local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")

local overlayGui = createInstance("ScreenGui", {
	Name = "RivalsKitOverlay",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 5,
}, playerGui)

local overlayLayer = createInstance("Frame", {
	Name = "Layer",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
}, overlayGui)

local markers = {}

local function getMarker(key)
	local marker = markers[key]
	if marker == nil then
		marker = RenderKit.makeBox(overlayLayer)
		markers[key] = marker
	end
	return marker
end

local tracerLayer = createInstance("Frame", {
	Name = "LineLayer",
	Size = UDim2.fromScale(1, 1),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ClipsDescendants = false,
}, overlayLayer)

local tracerFrame = LineKit.init(tracerLayer)

local fovRing = createInstance("Frame", {
	Name = "FovRing",
	Size = UDim2.fromOffset(280, 280),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
}, overlayLayer)
addCorner(fovRing, 999)
local fovStroke = addStroke(fovRing, Color3.fromRGB(220, 238, 255), 1)
fovStroke.Transparency = 0.7

local targetDot = createInstance("Frame", {
	Name = "TargetDot",
	Size = UDim2.fromOffset(12, 12),
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromOffset(0, 0),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Visible = false,
}, overlayLayer)
addCorner(targetDot, 6)
local targetDotStroke = addStroke(targetDot, Color3.fromRGB(120, 255, 170), 1.5)

local watermarkLabel = createInstance("TextLabel", {
	Name = "Watermark",
	Size = UDim2.fromOffset(560, 18),
	Position = UDim2.fromOffset(16, 28),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	Text = "",
	TextColor3 = Color3.fromRGB(150, 205, 255),
	TextStrokeTransparency = 0.4,
	TextSize = 12,
	TextXAlignment = Enum.TextXAlignment.Left,
	Visible = false,
}, overlayLayer)

local statusLabel = createInstance("TextLabel", {
	Name = "Status",
	Size = UDim2.fromOffset(900, 46),
	Position = UDim2.fromOffset(16, 46),
	BackgroundTransparency = 1,
	Font = Enum.Font.Code,
	Text = "",
	TextColor3 = Color3.fromRGB(150, 165, 185),
	TextStrokeTransparency = 0.4,
	TextSize = 11,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	Visible = false,
}, overlayLayer)

----------------------------------------------------------------------
-- ESP update (render kit boxes + health bars + name + distance)
----------------------------------------------------------------------
local seenThisFrame = {}

local function drawEntityMarker(key, camera, headPos, footPos, color, displayName, humanoid)
	local inRange = true
	local distance = (camera.CFrame.Position - headPos).Magnitude
	local maxDist = tonumber(cfg.max_dist) or 500
	if distance > maxDist then
		inRange = false
	end

	local marker = markers[key]
	if not inRange then
		if marker ~= nil then
			marker.root.Visible = false
		end
		return
	end

	if not truthy(cfg.boxes) then
		if marker ~= nil then
			marker.root.Visible = false
		end
		return
	end

	local topScreen = RenderKit.project(camera, headPos)
	local bottomScreen = RenderKit.project(camera, footPos)
	if not topScreen.onScreen or not bottomScreen.onScreen then
		if marker ~= nil then
			marker.root.Visible = false
		end
		return
	end

	marker = getMarker(key)
	local ratio = 1
	if humanoid ~= nil then
		ratio = math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1)
	end
	RenderKit.updateBox(marker, topScreen, bottomScreen, color, displayName, distance, ratio)
	seenThisFrame[key] = true
end

local ESP_PLAYER_COLOR = Color3.fromRGB(139, 92, 246)
local ESP_NPC_COLOR = Color3.fromRGB(34, 211, 238)
local ESP_ALLY_COLOR = Color3.fromRGB(52, 211, 153)

local function updateEsp(camera)
	if not truthy(cfg.esp) then
		for _, marker in pairs(markers) do
			marker.root.Visible = false
		end
		return
	end

	for key in pairs(seenThisFrame) do
		seenThisFrame[key] = nil
	end

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			local character = player.Character
			local head = character and character:FindFirstChild("Head")
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if head and root and humanoid and humanoid.Health > 0 then
				local ally = isTeammate(player)
				if not ally or truthy(cfg.teamcheck) == false then
					local color = ally and ESP_ALLY_COLOR or ESP_PLAYER_COLOR
					drawEntityMarker(player, camera, head.Position + Vector3.new(0, 0.5, 0), root.Position - Vector3.new(0, 2.8, 0), color, player.Name, humanoid)
				elseif markers[player] ~= nil then
					markers[player].root.Visible = false
				end
			elseif markers[player] ~= nil then
				markers[player].root.Visible = false
			end
		end
	end

	if truthy(cfg.bots) then
		refreshNpcs()
		for _, npc in ipairs(npcCache) do
			local part = npc.part
			if part.Parent ~= nil and (npc.humanoid == nil or npc.humanoid.Health > 0) then
				drawEntityMarker(npc.model, camera, part.Position + Vector3.new(0, 0.8, 0), part.Position - Vector3.new(0, 2.6, 0), ESP_NPC_COLOR, npc.model.Name, npc.humanoid)
			elseif markers[npc.model] ~= nil then
				markers[npc.model].root.Visible = false
			end
		end
	end

	for key, marker in pairs(markers) do
		if not seenThisFrame[key] then
			marker.root.Visible = false
		end
	end
end

----------------------------------------------------------------------
-- Click scanner helpers (ScanKit + ClickKit)
----------------------------------------------------------------------
local clickAccum = 0
local clickCount = 0

local function describeScan()
	local entries = ScanKit.scan(true)
	local parts = {}
	for i = 1, math.min(#entries, 6) do
		parts[#parts + 1] = string.format("%q", entries[i].text)
	end
	log("info", string.format("scan: %d buttons  %s", #entries, table.concat(parts, ", ")))
	return entries
end

local function clickLabelOnce(label)
	if type(label) ~= "string" or label == "" then
		log("warn", "clicker: no label set")
		return false
	end
	local entry = ScanKit.find(label, false)
	if entry == nil then
		log("warn", string.format("clicker: no button matching %q", label))
		return false
	end
	local ok, method = ClickKit.click(entry)
	clickCount = clickCount + 1
	if clickCount <= 3 or clickCount % 20 == 0 then
		log("hit", string.format("clicked %q via %s (#%d)", entry.text, tostring(method), clickCount))
	end
	return ok
end

----------------------------------------------------------------------
-- Menu (UiKit builder, three game tabs)
----------------------------------------------------------------------
local TAB_DEFS = {
	{ key = "visuals", label = "Visuals" },
	{ key = "aim", label = "Aim" },
	{ key = "extras", label = "Extras" },
}

for key, value in pairs(cfg) do
	UiKit.cfg[key] = value
end

local menuGui, menuWindow, menuHeader = UiKit.init(playerGui, TAB_DEFS)
menuGui.Enabled = true

local function bind(key, after)
	UiKit.registerSync(key, function(value)
		cfg[key] = value
		if after then
			after(value)
		end
	end)
end

for key in pairs(DEFAULTS) do
	bind(key)
end
bind("fullbright", function(value)
	setFullbright(truthy(value))
end)

local pages = UiKit._pages

UiKit.createBuilder(pages.visuals)
	.section("ESP")
	.toggle("esp", "ESP master", "Draw target boxes for players and rigs")
	.toggle("boxes", "Boxes", "Render-kit marker boxes with health bars")
	.toggle("names", "Names", "Show player or rig name above the box")
	.toggle("distance", "Distance", "Show stud distance under the box")
	.toggle("health", "Health bar", "Color-coded fill from the humanoid")
	.toggle("fovcircle", "FOV ring", "Circle showing the active aim FOV")
	.toggle("tracer", "Tracer", "Line-kit line drawn on shot redirect")
	.toggle("bots", "Rigs / NPCs", "Include non-player models in scan + ESP")
	.slider("max_dist", "ESP range", 50, 1500, 25, "Stud distance cutoff for markers")
	.section("World")
	.toggle("chams", "Chams", "Highlight fill on other players")
	.toggle("fullbright", "Fullbright", "Lift ambient light and fog")
	.toggle("watermark", "Watermark", "Top-left version + state line")
	.toggle("stats", "Stats", "Hook state, redirects, target count")
	.finish()

UiKit.createBuilder(pages.aim)
	.section("Aim assist")
	.toggle("aim", "Aim assist", "Ease the camera onto the nearest target")
	.dropdown("aim_key", "Aim key", { "rmb", "lmb", "e", "q", "shift", "caps", "always" }, "Hold or toggle button, or always on")
	.dropdown("aim_mode", "Aim mode", { "hold", "toggle" }, "How the aim key engages")
	.slider("aim_fov", "Aim FOV", 20, 400, 5, "Pixel radius for aim target search")
	.slider("aim_smooth", "Smoothing", 1, 30, 1, "Higher eases faster")
	.slider("aim_maxspeed", "Max speed", 60, 1200, 20, "Angular speed cap in deg/s")
	.slider("aim_prediction", "Velocity lead", 0, 0.3, 0.01, "Seconds of target velocity added")
	.section("Silent aim")
	.toggle("silent", "Silent aim", "Redirect mouse + shot remotes to target")
	.toggle("silent_wallcheck", "Silent wall check", "Only lock targets with clear line of sight")
	.toggle("hitbox", "Hitbox expander", "Weld a larger query box on the target head")
	.toggle("bulletcatch", "Projectile catch", "Steer nearby live projectiles at the target")
	.dropdown("silent_mode", "Silent trigger", { "auto", "hold" }, "Auto locks whenever a target is in FOV")
	.slider("silent_fov", "Silent FOV", 20, 600, 10, "Pixel radius for silent target search")
	.section("Checks")
	.toggle("teamcheck", "Team check", "Skip teammates in ESP and targeting")
	.toggle("wallcheck", "Aim wall check", "Raycast visibility test for aim assist")
	.finish()

UiKit.createBuilder(pages.extras)
	.section("Input assist")
	.toggle("triggerbot", "Trigger bot", "Click when crosshair sits on the silent target")
	.toggle("cursor_aim", "Cursor aim", "Nudge the real cursor toward the target")
	.slider("trig_radius", "Trigger radius", 4, 80, 2, "Pixels from crosshair to target")
	.section("UI scan clicker")
	.textbox("click_label", "Button label", "e.g. Play", "Text or substring on a PlayerGui button")
	.toggle("auto_click", "Auto click", "Click the matching button on an interval")
	.slider("click_interval", "Click interval", 0.1, 5, 0.1, "Seconds between clicks")
	.button("Scan buttons", "Log a sample of PlayerGui button labels", function()
		describeScan()
	end)
	.button("Click once", "Find the label and dispatch one click", function()
		clickLabelOnce(cfg.click_label)
	end)
	.finish()

local inputHandle = InputKit.init(menuGui, menuWindow, menuHeader, function(visible)
	log("info", visible and "menu opened" or "menu closed")
end)

log("info", string.format("ui built: %d widgets, tabs visuals/aim/extras", (function()
	local count = 0
	for _ in pairs(UiKit._widgetUpdaters) do
		count = count + 1
	end
	return count
end)()))

----------------------------------------------------------------------
-- Terminate
----------------------------------------------------------------------
local renderConn = nil
local terminated = false

local function terminate()
	if terminated then
		return
	end
	terminated = true

	silentState.active = false
	silentState.targetPos = nil
	silentState.targetPart = nil
	aimLock.part = nil

	pcall(function()
		RunService:UnbindFromRenderStep("RivalsKitCamera")
	end)
	if renderConn then
		pcall(function()
			renderConn:Disconnect()
		end)
	end
	if inputHandle then
		pcall(function()
			inputHandle:disconnect()
		end)
	end

	pcall(function()
		setFullbright(false)
	end)

	for model in pairs(hitboxes) do
		clearHitbox(model)
	end
	hitboxes = {}

	for _, highlight in pairs(chams) do
		pcall(function()
			highlight:Destroy()
		end)
	end
	chams = {}
	pcall(function()
		chamFolder:Destroy()
	end)

	markers = {}
	pcall(function()
		overlayGui:Destroy()
	end)
	pcall(function()
		menuGui:Destroy()
	end)

	log("danger", "terminated - menu, ESP and hooks are off")
end

pcall(function()
	if type(getgenv) == "function" then
		getgenv().RIVALS_KIT_UNLOAD = terminate
	end
end)

----------------------------------------------------------------------
-- Frame loops
----------------------------------------------------------------------
local caughtParts = setmetatable({}, { __mode = "k" })

-- redirect live projectiles toward the target on the fire frame
local function catchProjectiles(camera)
	if not truthy(cfg.bulletcatch) or not truthy(cfg.silent) then
		return
	end
	if silentState.targetPos == nil then
		return
	end
	if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
		return
	end

	local origin = camera.CFrame.Position
	local delta = silentState.targetPos - origin
	if delta.Magnitude < 0.05 then
		return
	end
	local unit = delta.Unit

	local localCharacter = LocalPlayer.Character
	local scanned = 0
	local function consider(part)
		scanned = scanned + 1
		if scanned > 260 then
			return
		end
		if caughtParts[part] or not part:IsA("BasePart") or part.Anchored then
			return
		end
		local velocity = part.AssemblyLinearVelocity
		if velocity == nil then
			return
		end
		local speed = velocity.Magnitude
		if speed <= 15 then
			return
		end
		if part.Parent == localCharacter then
			return
		end
		if part.Parent ~= nil and Players:GetPlayerFromCharacter(part.Parent) == LocalPlayer then
			return
		end
		if (part.Position - origin).Magnitude > 140 then
			return
		end
		caughtParts[part] = true
		part.AssemblyLinearVelocity = unit * speed
		part.AssemblyAngularVelocity = Vector3.new()
		noteRedirect("projectile")
	end

	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("BasePart") then
			consider(child)
		elseif child:IsA("Model") or child:IsA("Folder") then
			for _, inner in ipairs(child:GetChildren()) do
				if scanned > 260 then
					break
				end
				if inner:IsA("BasePart") then
					consider(inner)
				end
			end
		end
	end
end

local camState = { fixed = true, changedFrames = 0 }
local frameErrors = 0

-- Aim assist is bound past Enum.RenderPriority.Camera so its write land after
-- the game has already placed the camera for the frame. In RenderStepped the
-- recoil write landed last and the view snapped off the target mid-burst.
local function aimStep(dt)
	if terminated then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local viewport = camera.ViewportSize
	local center = Vector2.new(viewport.X / 2, viewport.Y / 2)
	local okAim, aimErr = pcall(updateAim, camera, center, tonumber(dt) or (1 / 60))
	if not okAim and frameErrors < 5 then
		frameErrors = frameErrors + 1
		log("warn", "aim step: " .. tostring(aimErr))
	end
end

pcall(function()
	RunService:BindToRenderStep("RivalsKitCamera", Enum.RenderPriority.Camera.Value + 1, aimStep)
end)

renderConn = RunService.RenderStepped:Connect(function(dt)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local stepDt = tonumber(dt) or (1 / 60)
	local viewport = camera.ViewportSize
	local center = Vector2.new(viewport.X / 2, viewport.Y / 2)

	-- Shot bending and bookkeeping stay on RenderStepped; only the camera
	-- write moved to the bound step above.
	-- Guarded per frame so one bad call can never freeze targeting.
	local okStep, stepErr = pcall(function()
		CamGuard.snapshot(camera)
		updateSilent(camera, center)
		-- silent path must leave the camera untouched; checked before aim assist runs
		camState.fixed = CamGuard.unchanged(camera, 1e-4)
		if not camState.fixed then
			camState.changedFrames = camState.changedFrames + 1
		end
		pcall(runInputAssist, camera, center)
		pcall(catchProjectiles, camera)
	end)
	if not okStep and frameErrors < 5 then
		frameErrors = frameErrors + 1
		log("warn", "frame step: " .. tostring(stepErr))
	end

	updateEsp(camera)

	-- FOV ring
	if truthy(cfg.fovcircle) and (truthy(cfg.silent) or truthy(cfg.aim)) then
		local ringFov = truthy(cfg.silent) and (tonumber(cfg.silent_fov) or 160) or (tonumber(cfg.aim_fov) or 140)
		local diameter = math.max(ringFov * 2, 8)
		fovRing.Size = UDim2.fromOffset(diameter, diameter)
		fovRing.Position = UDim2.fromOffset(center.X, center.Y)
		fovRing.Visible = true
	else
		fovRing.Visible = false
	end

	-- tracer line
	local showTracer = truthy(cfg.tracer) and os.clock() < tracerUntil and silentState.targetPos ~= nil
	if showTracer then
		local point, on = camera:WorldToViewportPoint(silentState.targetPos)
		if point.Z > 0 and on then
			LineKit.drawLine(tracerFrame, Vector2.new(viewport.X * 0.7, viewport.Y * 0.9), Vector2.new(point.X, point.Y), Color3.fromRGB(255, 236, 170))
		else
			tracerFrame.Visible = false
		end
	else
		tracerFrame.Visible = false
	end

	-- target dot
	local showDot = truthy(cfg.silent) and silentState.targetPos ~= nil
	if showDot then
		local point, on = camera:WorldToViewportPoint(silentState.targetPos)
		if point.Z > 0 and on then
			targetDot.Position = UDim2.fromOffset(point.X, point.Y)
			targetDot.Visible = true
		else
			targetDot.Visible = false
		end
	else
		targetDot.Visible = false
	end

	-- HUD labels
	if truthy(cfg.watermark) then
		watermarkLabel.Text = string.format(
			"RIVALS KIT %s  |  esp:%s  aim:%s  silent:%s  hooks:%s  cam:%s",
			VERSION,
			truthy(cfg.esp) and "on" or "off",
			truthy(cfg.aim) and "on" or "off",
			truthy(cfg.silent) and "on" or "off",
			silentState.ready and "READY" or "BLOCKED",
			camState.fixed and "fixed" or "moved"
		)
		watermarkLabel.Visible = true
	else
		watermarkLabel.Visible = false
	end

	if truthy(cfg.stats) then
		local targetText = silentState.active and "LOCKED" or "none"
		local aimText = truthy(cfg.aim) and (aimDebug.active and "LOCKED" or "on") or "off"
		statusLabel.Text = string.format(
			"index:%s  namecall:%s  silent:%s  target:%s  cam:%s  aim:%s\nredirects:%d  last:%s  aim-target:%s  aim-mode:%s  rigs:%d  clicks:%d  cam-moves:%d  mouse-move:%s",
			silentState.ready and "READY" or "BLOCKED",
			silentState.namecallOk and "READY" or "BLOCKED",
			truthy(cfg.silent) and "on" or "off",
			targetText,
			camState.fixed and "fixed" or "moved",
			aimText,
			silentState.hits,
			silentState.lastEvent ~= "" and silentState.lastEvent or "-",
			aimDebug.target,
			aimDebug.mode,
			#npcCache,
			clickCount,
			camState.changedFrames,
			canMoveMouse and "yes" or "no"
		)
		statusLabel.Color = silentState.ready and Color3.fromRGB(150, 200, 175) or Color3.fromRGB(255, 140, 120)
		statusLabel.Visible = true
	else
		statusLabel.Visible = false
	end

	-- auto clicker driven by scan kit + click kit
	clickAccum = clickAccum + stepDt
	if truthy(cfg.auto_click) and clickAccum >= (tonumber(cfg.click_interval) or 0.5) then
		clickAccum = 0
		pcall(clickLabelOnce, cfg.click_label)
	end
end)

setFullbright(truthy(cfg.fullbright))
log("ok", "suite armed - press RShift for the deck")
