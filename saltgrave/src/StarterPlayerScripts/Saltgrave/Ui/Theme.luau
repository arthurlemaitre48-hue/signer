--!strict
-- Colours, type, and small typed builders. Everything on screen is made through these.
local TweenService = game:GetService("TweenService")

local Theme = {}

Theme.Color = {
	Night = Color3.fromRGB(8, 10, 12),
	Pitch = Color3.fromRGB(17, 13, 10), -- the bottom of a cut
	WoodDeep = Color3.fromRGB(28, 21, 16),
	Wood = Color3.fromRGB(47, 35, 26),
	WoodLit = Color3.fromRGB(92, 71, 52),
	IronDeep = Color3.fromRGB(24, 26, 28),
	Iron = Color3.fromRGB(62, 65, 67),
	IronLit = Color3.fromRGB(146, 150, 149),
	Bone = Color3.fromRGB(230, 219, 198),
	BoneDim = Color3.fromRGB(172, 160, 140),
	BoneFaint = Color3.fromRGB(121, 111, 96),
	Ember = Color3.fromRGB(230, 122, 58),
	EmberDeep = Color3.fromRGB(132, 50, 22),
	Blood = Color3.fromRGB(142, 45, 33),
	BloodLit = Color3.fromRGB(190, 78, 56),
	Ghost = Color3.fromRGB(214, 176, 132),
	Frost = Color3.fromRGB(94, 121, 126),
	FrostLit = Color3.fromRGB(150, 176, 177),
}

local function face(font: Enum.Font, weight: Enum.FontWeight, style: Enum.FontStyle?): Font
	return Font.new(Font.fromEnum(font).Family, weight, style or Enum.FontStyle.Normal)
end

Theme.Face = {
	Display = face(Enum.Font.GrenzeGotisch, Enum.FontWeight.Medium),
	DisplayHeavy = face(Enum.Font.GrenzeGotisch, Enum.FontWeight.Bold),
	Body = face(Enum.Font.Merriweather, Enum.FontWeight.Regular),
	BodyBold = face(Enum.Font.Merriweather, Enum.FontWeight.Bold),
	BodyItalic = face(Enum.Font.Merriweather, Enum.FontWeight.Regular, Enum.FontStyle.Italic),
}

-- What every screen is laid out against. Units are design units, not pixels.
export type View = {
	w: number,
	h: number,
	scale: number,
	compact: boolean, -- phones and small windows
	touch: boolean,
	left: number, -- safe margins
	top: number,
	right: number,
	bottom: number,
	barLeft: number, -- free strip beside Roblox's own top bar
	barHeight: number,
}

export type FrameProps = {
	name: string?,
	size: UDim2?,
	pos: UDim2?,
	anchor: Vector2?,
	color: Color3?,
	alpha: number?, -- 0 solid, 1 clear. Without colour it is clear.
	z: number?,
	rot: number?,
	clip: boolean?,
	visible: boolean?,
}

export type TextProps = {
	name: string?,
	text: string?,
	size: UDim2?,
	pos: UDim2?,
	anchor: Vector2?,
	color: Color3?,
	alpha: number?,
	z: number?,
	face: Font?,
	px: number?,
	x: Enum.TextXAlignment?,
	y: Enum.TextYAlignment?,
	wrap: boolean?,
	line: number?,
	rich: boolean?,
}

local ZERO = Vector2.new(0, 0)

local function place(o: GuiObject, parent: Instance?, p: FrameProps)
	o.Name = p.name or o.ClassName
	o.Size = p.size or UDim2.fromScale(1, 1)
	o.Position = p.pos or UDim2.new()
	o.AnchorPoint = p.anchor or ZERO
	o.BorderSizePixel = 0
	o.BackgroundColor3 = p.color or Theme.Color.Night
	o.BackgroundTransparency = p.alpha or (if p.color then 0 else 1)
	o.ZIndex = p.z or 1
	o.Rotation = p.rot or 0
	o.ClipsDescendants = p.clip == true
	o.Visible = p.visible ~= false
	o.Parent = parent
end

function Theme.frame(parent: Instance?, p: FrameProps): Frame
	local f = Instance.new("Frame")
	place(f, parent, p)
	return f
end

-- A frame that can fade as one thing.
function Theme.group(parent: Instance?, p: FrameProps): CanvasGroup
	local g = Instance.new("CanvasGroup")
	place(g, parent, p)
	return g
end

function Theme.text(parent: Instance?, p: TextProps): TextLabel
	local t = Instance.new("TextLabel")
	place(t, parent, { name = p.name, size = p.size, pos = p.pos, anchor = p.anchor, z = p.z })
	t.Text = p.text or ""
	t.FontFace = p.face or Theme.Face.Body
	t.TextSize = p.px or 22
	t.TextColor3 = p.color or Theme.Color.Bone
	t.TextTransparency = p.alpha or 0
	t.TextXAlignment = p.x or Enum.TextXAlignment.Left
	t.TextYAlignment = p.y or Enum.TextYAlignment.Center
	t.TextWrapped = p.wrap == true
	t.LineHeight = p.line or 1
	t.RichText = p.rich == true
	return t
end

function Theme.gradient(parent: GuiObject, color: ColorSequence?, alpha: NumberSequence?, rotation: number?): UIGradient
	local g = Instance.new("UIGradient")
	if color then
		g.Color = color
	end
	if alpha then
		g.Transparency = alpha
	end
	g.Rotation = rotation or 0
	g.Parent = parent
	return g
end

-- { time, colour, time, colour, ... }
function Theme.colors(first: Color3, second: Color3, third: Color3?): ColorSequence
	if third then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, first),
			ColorSequenceKeypoint.new(0.5, second),
			ColorSequenceKeypoint.new(1, third),
		})
	end
	return ColorSequence.new(first, second)
end

-- { time, transparency } pairs, times rising from 0 to 1.
function Theme.alphas(pairs: { { number } }): NumberSequence
	local keys = {}
	for _, p in pairs do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(keys)
end

function Theme.corner(parent: GuiObject, radius: UDim): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
	return c
end

function Theme.stroke(parent: GuiObject, color: Color3, thickness: number, alpha: number?, forText: boolean?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness
	s.Transparency = alpha or 0
	s.LineJoinMode = Enum.LineJoinMode.Miter
	s.ApplyStrokeMode = if forText then Enum.ApplyStrokeMode.Contextual else Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- UIShadow is new. An older client simply goes without.
function Theme.shadow(parent: GuiObject, blur: number, alpha: number, offsetY: number?)
	pcall(function()
		local s = Instance.new("UIShadow")
		s.Color = Color3.new(0, 0, 0)
		s.BlurRadius = UDim.new(0, blur)
		s.Transparency = alpha
		s.Offset = UDim2.fromOffset(0, offsetY or 0)
		s.Parent = parent
	end)
end

function Theme.scaler(parent: GuiObject, scale: number): UIScale
	local s = Instance.new("UIScale")
	s.Scale = scale
	s.Parent = parent
	return s
end

function Theme.tween(target: Instance, seconds: number, goal: { [string]: unknown }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?, delay: number?): Tween
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out, 0, false, delay or 0)
	local tween = TweenService:Create(target, info, goal :: any)
	tween:Play()
	return tween
end

-- Fades a CanvasGroup and takes it out of rendering when it is gone.
local tokens: { [CanvasGroup]: number } = setmetatable({}, { __mode = "k" }) :: any
function Theme.show(group: CanvasGroup, on: boolean, seconds: number?)
	local token = (tokens[group] or 0) + 1
	tokens[group] = token
	local s = seconds or 0.45
	if on then
		if not group.Visible then
			group.GroupTransparency = 1
			group.Visible = true
		end
		Theme.tween(group, s, { GroupTransparency = 0 })
	elseif group.Visible then
		Theme.tween(group, s, { GroupTransparency = 1 })
		task.delay(s + 0.03, function()
			if tokens[group] == token then
				group.Visible = false
			end
		end)
	end
end

function Theme.whole(n: number): string
	local s = tostring(math.floor(n + 0.5))
	local out = s
	while true do
		local next, hits = string.gsub(out, "^(-?%d+)(%d%d%d)", "%1 %2")
		out = next
		if hits == 0 then
			return out
		end
	end
end

-- "One line of settings, read safely."
function Theme.setting(settings: { [string]: number }?, key: string, fallback: number): number
	local v = settings and settings[key]
	return if type(v) == "number" and v == v then v else fallback
end

return Theme
