--!strict
-- Touch controls: a stick that appears under the thumb and rune-cut wooden buttons.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local TouchPad = {}

local WOOD, WOOD_LIGHT = Color3.fromHex("2a211b"), Color3.fromHex("3b2e25")
local IRON, BONE, EMBER = Color3.fromHex("6f7478"), Color3.fromHex("d8cdb8"), Color3.fromHex("c9793a")
local STICK_RADIUS = 62

type Line = { number } -- x1, y1, x2, y2 in 0..1
type Button = { name: string, word: string, x: number, y: number, size: number, rune: { Line } }

-- x and y count in pixels from the lower right corner. Runes are cut from straight strokes, like real ones.
local BUTTONS: { Button } = {
	{ name = "Light", word = "Axe", x = 92, y = 92, size = 88, rune = { { 0.5, 0.1, 0.5, 0.9 }, { 0.5, 0.1, 0.85, 0.4 }, { 0.5, 0.1, 0.15, 0.4 } } },
	{ name = "Heavy", word = "Heavy", x = 192, y = 64, size = 66, rune = { { 0.3, 0.1, 0.3, 0.9 }, { 0.3, 0.25, 0.75, 0.5 }, { 0.75, 0.5, 0.3, 0.75 } } },
	{ name = "Dodge", word = "Dodge", x = 178, y = 142, size = 66, rune = { { 0.7, 0.1, 0.3, 0.45 }, { 0.3, 0.45, 0.7, 0.6 }, { 0.7, 0.6, 0.3, 0.9 } } },
	{ name = "Block", word = "Guard", x = 64, y = 188, size = 66, rune = { { 0.25, 0.1, 0.25, 0.9 }, { 0.75, 0.1, 0.75, 0.9 }, { 0.25, 0.3, 0.75, 0.6 } } },
	{ name = "Parry", word = "Parry", x = 142, y = 222, size = 60, rune = { { 0.2, 0.2, 0.8, 0.8 }, { 0.8, 0.2, 0.2, 0.8 } } },
	{ name = "Drink", word = "Drink", x = 272, y = 58, size = 56, rune = { { 0.35, 0.1, 0.35, 0.9 }, { 0.35, 0.1, 0.75, 0.35 } } },
	{ name = "Lock", word = "Watch", x = 60, y = 268, size = 54, rune = { { 0.5, 0.1, 0.15, 0.5 }, { 0.15, 0.5, 0.5, 0.9 }, { 0.5, 0.9, 0.85, 0.5 }, { 0.85, 0.5, 0.5, 0.1 } } },
	{ name = "Interact", word = "Use", x = 226, y = 212, size = 56, rune = { { 0.5, 0.1, 0.5, 0.9 }, { 0.25, 0.4, 0.75, 0.6 } } },
}

local gui: ScreenGui? = nil
local base: Frame? = nil
local knob: Frame? = nil
local pressed: (string) -> () = function() end
local wanted = false
local lastTouch = false
local stickTouch: InputObject? = nil
local stickFrom = Vector2.zero
local stickValue = Vector2.zero
local lookTouch: InputObject? = nil
local lookLast = Vector2.zero
local drag = Vector2.zero
local holds: { [string]: InputObject } = {}
local faces: { [string]: Frame } = {}

local function round(parent: Instance, size: number, color: Color3, stroke: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = UDim2.fromOffset(size, size)
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0.25
	f.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = f
	local s = Instance.new("UIStroke")
	s.Color = IRON
	s.Thickness = stroke
	s.Transparency = 0.15
	s.Parent = f
	local grain = Instance.new("UIGradient")
	grain.Rotation = 72
	grain.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(196, 190, 184)),
		ColorSequenceKeypoint.new(0.55, Color3.fromRGB(232, 226, 220)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(140, 132, 126)),
	})
	grain.Parent = f
	f.Parent = parent
	return f
end

local function carve(face: Frame, size: number, rune: { Line })
	local box = size * 0.4
	for _, l in rune do
		local a, b = Vector2.new(l[1], l[2]) * box, Vector2.new(l[3], l[4]) * box
		local mid, along = (a + b) / 2, b - a
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = BONE
		bar.Size = UDim2.fromOffset(along.Magnitude + 2, math.max(2, size * 0.045))
		bar.Position = UDim2.new(0.5, mid.X - box / 2, 0.42, mid.Y - box / 2)
		bar.Rotation = math.deg(math.atan2(along.Y, along.X))
		bar.Parent = face
	end
end

local function light(name: string, on: boolean)
	local face = faces[name]
	local stroke = face and face:FindFirstChildOfClass("UIStroke")
	if face and stroke then
		stroke.Color = if on then EMBER else IRON
		face.BackgroundColor3 = if on then WOOD_LIGHT else WOOD
	end
end

local function letGo()
	stickTouch, lookTouch = nil, nil
	stickValue, drag = Vector2.zero, Vector2.zero
	for name in holds do
		light(name, false)
	end
	table.clear(holds)
	if base then
		base.Visible = false
	end
end

local function refresh()
	local g = gui
	if g then
		local on = wanted and UserInputService.TouchEnabled and (lastTouch or not UserInputService.KeyboardEnabled)
		if g.Enabled ~= on then
			g.Enabled = on
			letGo()
		end
	end
end

function TouchPad.setVisible(on: boolean)
	wanted = on
	refresh()
end

function TouchPad.stick(): Vector2
	return stickValue
end

-- Pushing the stick all the way out runs.
function TouchPad.running(): boolean
	return stickValue.Magnitude > 0.97
end

function TouchPad.held(name: string): boolean
	return holds[name] ~= nil
end

function TouchPad.consumeDrag(): Vector2
	local d = drag
	drag = Vector2.zero
	return d
end

local function xy(io: InputObject): Vector2
	return Vector2.new(io.Position.X, io.Position.Y)
end

local function moveStick(at: Vector2)
	local d = at - stickFrom
	-- A little past the rim still counts, so running is easy to hold.
	local over = d.Magnitude / STICK_RADIUS
	stickValue = if over < 0.14 then Vector2.zero else Vector2.new(d.X, -d.Y).Unit * math.min(over, 1)
	if knob then
		local shown = if over > 1 then d.Unit * STICK_RADIUS else d
		knob.Position = UDim2.new(0.5, shown.X, 0.5, shown.Y)
	end
end

function TouchPad.start(onPress: (string) -> ())
	pressed = onPress
	if not UserInputService.TouchEnabled then
		return
	end
	local g = Instance.new("ScreenGui")
	g.Name = "SaltgraveTouch"
	g.ResetOnSpawn = false
	g.IgnoreGuiInset = true
	g.DisplayOrder = 2
	g.Enabled = false
	gui = g

	local b = round(g, STICK_RADIUS * 2, WOOD, 3)
	b.Visible = false
	base = b
	knob = round(b, 54, WOOD_LIGHT, 3)

	for _, def in BUTTONS do
		local face = round(g, def.size, WOOD, 3)
		face.Name = def.name
		face.Position = UDim2.new(1, -def.x, 1, -def.y)
		face.Active = true
		carve(face, def.size, def.rune)
		local word = Instance.new("TextLabel")
		word.BackgroundTransparency = 1
		word.Size = UDim2.new(1, 0, 0, 12)
		word.Position = UDim2.new(0, 0, 0.72, 0)
		word.Font = Enum.Font.Fondamento
		word.TextSize = 12
		word.TextColor3 = BONE
		word.Text = def.word
		word.Parent = face
		faces[def.name] = face
		face.InputBegan:Connect(function(io)
			if io.UserInputType == Enum.UserInputType.Touch and io.UserInputState == Enum.UserInputState.Begin then
				holds[def.name] = io
				light(def.name, true)
				if def.name ~= "Block" then
					pressed(def.name)
				end
			end
		end)
	end

	UserInputService.InputBegan:Connect(function(io, processed)
		if io.UserInputType ~= Enum.UserInputType.Touch or processed or not g.Enabled then
			return
		end
		local at = xy(io)
		for _, held in holds do
			if held == io then
				return
			end
		end
		if at.X < g.AbsoluteSize.X * 0.42 then
			if not stickTouch then
				stickTouch, stickFrom = io, at
				b.Position = UDim2.fromOffset(at.X, at.Y)
				b.Visible = true
				moveStick(at)
			end
		elseif not lookTouch then
			lookTouch, lookLast = io, at
		end
	end)
	UserInputService.InputChanged:Connect(function(io)
		if io == stickTouch then
			moveStick(xy(io))
		elseif io == lookTouch then
			local at = xy(io)
			drag += at - lookLast
			lookLast = at
		end
	end)
	UserInputService.InputEnded:Connect(function(io)
		if io == stickTouch then
			stickTouch, stickValue = nil, Vector2.zero
			b.Visible = false
		elseif io == lookTouch then
			lookTouch = nil
		end
		for name, held in holds do
			if held == io then
				holds[name] = nil
				light(name, false)
			end
		end
	end)
	UserInputService.LastInputTypeChanged:Connect(function(kind)
		lastTouch = kind == Enum.UserInputType.Touch
		refresh()
	end)
	g.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	refresh()
end

return TouchPad
