--!strict
-- Two kinds of button. An option is a bare line of text; a plate is a small dark board with an iron edge.
local Theme = require(script.Parent.Theme)
local Carve = require(script.Parent.Carve)
local Runes = require(script.Parent.Runes)

local C = Theme.Color
local Button = {}

Button.sound = function(_name: string) end -- set by UiRoot

export type Button = {
	root: TextButton,
	setText: (string) -> (),
	setSub: (string) -> (),
	setEnabled: (boolean) -> (),
	enabled: () -> boolean,
	setLit: (boolean) -> (), -- the open tab
	resize: (width: number, height: number, px: number) -> (),
	onFocus: (() -> ())?,
}

local function bare(parent: Instance, name: string): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.Text = ""
	b.AutoButtonColor = false
	b.BackgroundTransparency = 1
	b.BorderSizePixel = 0
	b.Selectable = true
	-- The focus look is drawn by the button itself, so the engine's marker is an empty frame.
	local none = Instance.new("Frame")
	none.Name = "NoSelectionBox"
	none.BackgroundTransparency = 1
	none.Size = UDim2.new()
	none.Parent = b
	b.SelectionImageObject = none
	b.Parent = parent
	return b
end
Button.bare = bare

-- Turns raw events into three states and one press.
local function wire(b: TextButton, isOn: () -> boolean, paint: (focus: boolean, down: boolean) -> (), focused: () -> (), press: () -> (), quiet: boolean?)
	local over, chosen, down = false, false, false
	local function update()
		paint(over or chosen, down)
	end
	local function came()
		if isOn() then
			Button.sound("ui_hover")
		end
		focused()
		update()
	end
	b.MouseEnter:Connect(function()
		over = true
		came()
	end)
	b.MouseLeave:Connect(function()
		over, down = false, false
		update()
	end)
	b.SelectionGained:Connect(function()
		chosen = true
		came()
	end)
	b.SelectionLost:Connect(function()
		chosen, down = false, false
		update()
	end)
	b.MouseButton1Down:Connect(function()
		down = true
		update()
	end)
	b.MouseButton1Up:Connect(function()
		down = false
		update()
	end)
	b.Activated:Connect(function()
		if isOn() then
			if not quiet then
				Button.sound("ui_press")
			end
			press()
		else
			Button.sound("ui_back")
			focused()
		end
	end)
end
Button.wire = wire

export type OptionStyle = { left: boolean?, rune: string?, heavy: boolean? }

-- A line of text with nothing round it. Chosen, it gets a worn blade of light on either side.
function Button.option(parent: Instance, name: string, text: string, press: () -> (), style: OptionStyle?): Button
	local st: OptionStyle = style or {}
	local b = bare(parent, name)
	local on, lit, focus, down = true, false, false, false
	local left = st.left == true
	local glow = Theme.frame(b, { name = "Glow", color = C.Ember, alpha = 1 })
	Theme.gradient(glow, Theme.colors(C.EmberDeep, C.Ember, C.EmberDeep), Theme.alphas(if left then { { 0, 0.7 }, { 0.4, 0.86 }, { 1, 1 } } else { { 0, 1 }, { 0.5, 0.72 }, { 1, 1 } }), 0)
	local blades: { Frame } = {}
	for i = 1, 2 do
		local blade = Theme.frame(b, {
			name = "Blade",
			color = C.IronLit,
			alpha = 1,
			size = UDim2.new(1, 0, 0, 1),
			pos = UDim2.new(0, 0, if i == 1 then 0 else 1, 0),
			z = 3,
		})
		Theme.gradient(blade, Theme.colors(C.Bone, C.Ember, C.Bone), Theme.alphas(if left then { { 0, 0 }, { 0.5, 0.4 }, { 1, 1 } } else { { 0, 1 }, { 0.5, 0 }, { 1, 1 } }), 0)
		blades[i] = blade
	end
	local label = Theme.text(b, {
		name = "Label",
		text = text,
		face = if st.heavy then Theme.Face.DisplayHeavy else Theme.Face.Display,
		px = 40,
		pos = UDim2.fromOffset(if left then 26 else 0, 0),
		size = UDim2.new(1, if left then -26 else 0, 1, 0),
		x = if left then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
		z = 4,
		color = C.BoneDim,
	})
	Theme.stroke(label, C.Night, 1, 0.35, true)
	local sub = Theme.text(b, { name = "Sub", px = 17, pos = UDim2.new(1, -14, 0, 0), anchor = Vector2.new(1, 0), size = UDim2.new(0.5, 0, 1, 0), x = Enum.TextXAlignment.Right, z = 4, color = C.BoneFaint, face = Theme.Face.BodyItalic })
	-- A mode wears its rune on both sides, so the line stays centred.
	local runes: { Runes.Line } = {}
	local mark = st.rune
	if mark then
		for _, side in { -1, 1 } do
			local r = Runes.line(b, mark, { height = 30, thickness = 4, runes = true, color = C.BoneFaint, shade = C.Iron, z = 4 })
			r.root.AnchorPoint = Vector2.new(0.5, 0.5)
			r.root.Position = UDim2.new(0.5, side * 150, 0.5, 0)
			table.insert(runes, r)
		end
	end

	local self: Button
	local function paint(f: boolean, d: boolean)
		focus, down = f, d
		local shownFocus = focus or lit
		local s = if shownFocus then 0.14 else 0.35
		Theme.tween(glow, s, { BackgroundTransparency = if not shownFocus then 1 elseif not on then 0.75 elseif down then 0 else 0.25 })
		for _, blade in blades do
			Theme.tween(blade, s, { BackgroundTransparency = if not shownFocus then 1 elseif on then 0 else 0.6 })
		end
		Theme.tween(label, 0.16, { TextColor3 = if not on then (if focus then C.BoneDim else C.BoneFaint) elseif down then C.Ember elseif shownFocus then C.Bone else C.BoneDim })
		for _, r in runes do
			Runes.recolor(r, if shownFocus and on then Color3.fromRGB(255, 184, 118) elseif shownFocus then C.FrostLit else C.BoneFaint, if shownFocus and on then C.Ember elseif shownFocus then C.Frost else C.Iron)
		end
	end
	wire(b, function()
		return on
	end, paint, function()
		local fn = self.onFocus
		if fn then
			fn()
		end
	end, press)
	self = {
		root = b,
		setText = function(s: string)
			label.Text = s
		end,
		onFocus = nil :: (() -> ())?,
		setSub = function(s: string)
			sub.Text = s
		end,
		setEnabled = function(v: boolean)
			on = v
			paint(focus, false)
		end,
		enabled = function()
			return on
		end,
		setLit = function(v: boolean)
			lit = v
			paint(focus, false)
		end,
		resize = function(width: number, height: number, px: number)
			b.Size = UDim2.fromOffset(width, height)
			label.TextSize = px * 1.25 -- the display face is small for its size
			sub.TextSize = math.max(18, px * 0.5)
			for i, r in runes do
				r.root.Position = UDim2.new(0.5, (if i == 1 then -1 else 1) * width * 0.33, 0.5, 0)
			end
		end,
	}
	paint(false, false)
	return self
end

-- A small dark plate with an iron edge, for things that cost or commit.
function Button.plate(parent: Instance, name: string, text: string, press: () -> (), quiet: boolean?): Button
	local b = bare(parent, name)
	local on, focus, down, lit = true, false, false, false
	local face = Theme.frame(b, { name = "Face", color = Color3.fromRGB(20, 16, 13) })
	Theme.gradient(face, Theme.colors(Color3.new(1, 1, 1), Color3.fromRGB(150, 146, 140)), nil, 90)
	local heat = Theme.frame(face, { name = "Heat", color = C.Ember, alpha = 1, z = 2 })
	Theme.gradient(heat, nil, Theme.alphas({ { 0, 1 }, { 0.5, 0.45 }, { 1, 1 } }), 0)
	local rim = Theme.stroke(face, C.Iron, 1, 0)
	local lip = Theme.frame(face, { name = "Lip", color = C.IronLit, size = UDim2.new(1, 0, 0, 1), z = 3 })
	Theme.gradient(lip, nil, Theme.alphas({ { 0, 1 }, { 0.5, 0.3 }, { 1, 1 } }), 0)
	local beads = { Carve.bead(face, UDim2.fromScale(0, 0.5), 9, C.IronLit, 5), Carve.bead(face, UDim2.fromScale(1, 0.5), 9, C.IronLit, 5) }
	local label = Theme.text(face, { name = "Label", text = text, face = Theme.Face.Display, px = 28, x = Enum.TextXAlignment.Center, z = 9 })
	Theme.stroke(label, C.Night, 1, 0.35, true)

	local self: Button
	local function paint(f: boolean, d: boolean)
		focus, down = f, d
		local warm = on and (focus or lit)
		Theme.tween(heat, if warm then 0.12 else 0.3, { BackgroundTransparency = if down and on then 0.1 elseif warm then 0.4 else 1 })
		label.TextColor3 = if not on then C.BoneFaint elseif warm then C.Bone else C.BoneDim
		label.TextTransparency = if on then 0 else 0.35
		rim.Color = if warm then C.Ember elseif focus then C.IronLit else C.Iron
		for _, bead in beads do
			bead.BackgroundColor3 = if warm then C.Ember else C.IronLit
		end
	end
	wire(b, function()
		return on
	end, paint, function()
		local fn = self.onFocus
		if fn then
			fn()
		end
	end, press, quiet)
	self = {
		root = b,
		setText = function(s: string)
			label.Text = s
		end,
		onFocus = nil :: (() -> ())?,
		setSub = function(_s: string) end,
		setEnabled = function(v: boolean)
			on = v
			paint(focus, false)
		end,
		enabled = function()
			return on
		end,
		setLit = function(v: boolean)
			lit = v
			paint(focus, false)
		end,
		resize = function(width: number, height: number, px: number)
			b.Size = UDim2.fromOffset(width, height)
			label.TextSize = px * 1.25 -- the display face is small for its size
		end,
	}
	paint(false, false)
	return self
end

-- Up and down through a list, round the ends.
function Button.chain(list: { Button })
	local n = #list
	for i, b in list do
		b.root.NextSelectionUp = list[(i - 2) % n + 1].root
		b.root.NextSelectionDown = list[i % n + 1].root
	end
end

return Button
