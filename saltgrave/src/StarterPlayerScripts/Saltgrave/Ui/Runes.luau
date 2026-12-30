--!strict
-- The twenty-four runes of the Elder Futhark, and a Latin hand cut in the same way.
-- Letters are strokes in a box one unit high: x1, y1, x2, y2, with y growing downward.
-- Every stroke is one thin turned frame, shaded like a V cut lit from the upper left.
local Theme = require(script.Parent.Theme)

local Runes = {}

export type Stroke = { number }
export type Glyph = { w: number, s: { Stroke } }

local STAFF: Stroke = { 0, 0, 0, 1 }

Runes.Futhark = {
	f = { w = 0.5, s = { STAFF, { 0, 0.36, 0.5, 0.02 }, { 0, 0.64, 0.5, 0.3 } } },
	u = { w = 0.5, s = { STAFF, { 0, 0, 0.5, 0.34 }, { 0.5, 0.34, 0.5, 1 } } },
	th = { w = 0.4, s = { STAFF, { 0, 0.24, 0.4, 0.5 }, { 0.4, 0.5, 0, 0.76 } } },
	a = { w = 0.46, s = { STAFF, { 0, 0, 0.46, 0.28 }, { 0, 0.3, 0.46, 0.58 } } },
	r = { w = 0.48, s = { STAFF, { 0, 0, 0.44, 0.24 }, { 0.44, 0.24, 0, 0.5 }, { 0, 0.5, 0.48, 1 } } },
	k = { w = 0.38, s = { { 0.38, 0.18, 0, 0.5 }, { 0, 0.5, 0.38, 0.82 } } },
	g = { w = 0.62, s = { { 0, 0.04, 0.62, 0.96 }, { 0.62, 0.04, 0, 0.96 } } },
	w = { w = 0.42, s = { STAFF, { 0, 0, 0.42, 0.24 }, { 0.42, 0.24, 0, 0.48 } } },
	h = { w = 0.52, s = { STAFF, { 0.52, 0, 0.52, 1 }, { 0, 0.36, 0.52, 0.64 } } },
	n = { w = 0.46, s = { { 0.23, 0, 0.23, 1 }, { 0, 0.36, 0.46, 0.62 } } },
	i = { w = 0, s = { STAFF } },
	j = { w = 0.56, s = { { 0.32, 0.08, 0, 0.34 }, { 0, 0.34, 0.32, 0.6 }, { 0.24, 0.4, 0.56, 0.66 }, { 0.56, 0.66, 0.24, 0.92 } } },
	ei = { w = 0.56, s = { { 0.28, 0, 0.28, 1 }, { 0.28, 0, 0.56, 0.24 }, { 0.28, 1, 0, 0.76 } } },
	p = { w = 0.52, s = { STAFF, { 0, 0, 0.27, 0.24 }, { 0.27, 0.24, 0.52, 0 }, { 0, 1, 0.27, 0.76 }, { 0.27, 0.76, 0.52, 1 } } },
	z = { w = 0.6, s = { { 0.3, 0, 0.3, 1 }, { 0.3, 0.42, 0, 0.04 }, { 0.3, 0.42, 0.6, 0.04 } } },
	s = { w = 0.4, s = { { 0.38, 0, 0, 0.34 }, { 0, 0.34, 0.4, 0.62 }, { 0.4, 0.62, 0.02, 1 } } },
	t = { w = 0.6, s = { { 0.3, 0, 0.3, 1 }, { 0.3, 0, 0, 0.32 }, { 0.3, 0, 0.6, 0.32 } } },
	b = { w = 0.42, s = { STAFF, { 0, 0, 0.42, 0.25 }, { 0.42, 0.25, 0, 0.5 }, { 0, 0.5, 0.42, 0.75 }, { 0.42, 0.75, 0, 1 } } },
	e = { w = 0.58, s = { STAFF, { 0.58, 0, 0.58, 1 }, { 0, 0, 0.29, 0.28 }, { 0.29, 0.28, 0.58, 0 } } },
	m = { w = 0.6, s = { STAFF, { 0.6, 0, 0.6, 1 }, { 0, 0, 0.6, 0.44 }, { 0.6, 0, 0, 0.44 } } },
	l = { w = 0.4, s = { STAFF, { 0, 0, 0.4, 0.3 } } },
	ng = { w = 0.5, s = { { 0.25, 0.2, 0, 0.5 }, { 0, 0.5, 0.25, 0.8 }, { 0.25, 0.8, 0.5, 0.5 }, { 0.5, 0.5, 0.25, 0.2 } } },
	d = { w = 0.6, s = { STAFF, { 0.6, 0, 0.6, 1 }, { 0, 0.04, 0.6, 0.96 }, { 0.6, 0.04, 0, 0.96 } } },
	o = { w = 0.56, s = { { 0.28, 0, 0, 0.32 }, { 0.28, 0, 0.56, 0.32 }, { 0, 0.32, 0.56, 1 }, { 0.56, 0.32, 0, 1 } } },
} :: { [string]: Glyph }

-- Latin capitals for titles and for names on stones.
Runes.Latin = {
	A = { w = 0.62, s = { { 0.31, 0, 0, 1 }, { 0.31, 0, 0.62, 1 }, { 0.1, 0.6, 0.52, 0.72 } } },
	B = { w = 0.48, s = { STAFF, { 0, 0, 0.44, 0.22 }, { 0.44, 0.22, 0, 0.46 }, { 0, 0.46, 0.48, 0.72 }, { 0.48, 0.72, 0, 1 } } },
	C = { w = 0.5, s = { { 0.5, 0.06, 0, 0.36 }, { 0, 0.36, 0, 0.66 }, { 0, 0.66, 0.5, 0.96 } } },
	D = { w = 0.56, s = { STAFF, { 0, 0, 0.56, 0.34 }, { 0.56, 0.34, 0.56, 0.66 }, { 0.56, 0.66, 0, 1 } } },
	E = { w = 0.46, s = { STAFF, { 0, 0.14, 0.44, 0 }, { 0, 0.52, 0.36, 0.42 }, { 0, 1, 0.46, 0.88 } } },
	F = { w = 0.46, s = { STAFF, { 0, 0.14, 0.46, 0 }, { 0, 0.54, 0.38, 0.42 } } },
	G = { w = 0.56, s = { { 0.52, 0.06, 0, 0.36 }, { 0, 0.36, 0, 0.66 }, { 0, 0.66, 0.34, 1 }, { 0.34, 1, 0.56, 0.86 }, { 0.56, 0.86, 0.56, 0.54 }, { 0.56, 0.54, 0.3, 0.6 } } },
	H = { w = 0.56, s = { STAFF, { 0.56, 0, 0.56, 1 }, { 0, 0.44, 0.56, 0.58 } } },
	I = { w = 0, s = { STAFF } },
	J = { w = 0.34, s = { { 0.34, 0, 0.34, 0.76 }, { 0.34, 0.76, 0, 1 } } },
	K = { w = 0.52, s = { STAFF, { 0.5, 0, 0, 0.56 }, { 0.14, 0.42, 0.52, 1 } } },
	L = { w = 0.46, s = { STAFF, { 0, 1, 0.46, 0.86 } } },
	M = { w = 0.72, s = { STAFF, { 0, 0, 0.36, 0.52 }, { 0.36, 0.52, 0.72, 0 }, { 0.72, 0, 0.72, 1 } } },
	N = { w = 0.56, s = { STAFF, { 0, 0, 0.56, 1 }, { 0.56, 0, 0.56, 1 } } },
	O = { w = 0.62, s = { { 0.31, 0, 0, 0.5 }, { 0, 0.5, 0.31, 1 }, { 0.31, 1, 0.62, 0.5 }, { 0.62, 0.5, 0.31, 0 } } },
	P = { w = 0.46, s = { STAFF, { 0, 0, 0.46, 0.26 }, { 0.46, 0.26, 0, 0.54 } } },
	Q = { w = 0.66, s = { { 0.31, 0, 0, 0.5 }, { 0, 0.5, 0.31, 1 }, { 0.31, 1, 0.62, 0.5 }, { 0.62, 0.5, 0.31, 0 }, { 0.36, 0.68, 0.66, 1 } } },
	R = { w = 0.52, s = { STAFF, { 0, 0, 0.46, 0.25 }, { 0.46, 0.25, 0, 0.52 }, { 0.06, 0.5, 0.52, 1 } } },
	S = { w = 0.48, s = { { 0.46, 0.02, 0, 0.28 }, { 0, 0.28, 0.48, 0.68 }, { 0.48, 0.68, 0.02, 0.98 } } },
	T = { w = 0.64, s = { { 0.32, 0, 0.32, 1 }, { 0, 0.14, 0.32, 0 }, { 0.32, 0, 0.64, 0.14 } } },
	U = { w = 0.54, s = { { 0, 0, 0, 0.7 }, { 0, 0.7, 0.27, 1 }, { 0.27, 1, 0.54, 0.7 }, { 0.54, 0, 0.54, 1 } } },
	V = { w = 0.6, s = { { 0, 0, 0.3, 1 }, { 0.6, 0, 0.3, 1 } } },
	W = { w = 0.84, s = { { 0, 0, 0.21, 1 }, { 0.21, 1, 0.42, 0.34 }, { 0.42, 0.34, 0.63, 1 }, { 0.63, 1, 0.84, 0 } } },
	X = { w = 0.58, s = { { 0, 0, 0.58, 1 }, { 0.58, 0, 0, 1 } } },
	Y = { w = 0.58, s = { { 0, 0, 0.29, 0.48 }, { 0.58, 0, 0.29, 0.48 }, { 0.29, 0.48, 0.29, 1 } } },
	Z = { w = 0.52, s = { { 0, 0.12, 0.52, 0 }, { 0.52, 0, 0, 1 }, { 0, 1, 0.52, 0.88 } } },
	["'"] = { w = 0.1, s = { { 0.1, 0, 0, 0.24 } } },
	["-"] = { w = 0.3, s = { { 0, 0.54, 0.3, 0.48 } } },
	[","] = { w = 0.1, s = { { 0.1, 0.86, 0, 1.12 } } },
	["."] = { w = 0.06, s = { { 0, 0.9, 0.06, 1 } } },
} :: { [string]: Glyph }

local MARK: Glyph = { w = 0.08, s = { { 0, 0.3, 0.08, 0.38 }, { 0, 0.62, 0.08, 0.7 } } } -- word divider
local BLANK: Glyph = { w = 0.3, s = {} }

local PAIRS = { th = true, ng = true, ei = true }
local SOUNDS: { [string]: { string } } = {
	c = { "k" }, q = { "k" }, v = { "w" }, y = { "j" }, x = { "k", "s" },
}

-- Words to rune names; "|" is the divider between words.
function Runes.transliterate(text: string): { string }
	local out: { string } = {}
	local t = string.lower(text)
	local i = 1
	while i <= #t do
		local two, one = string.sub(t, i, i + 1), string.sub(t, i, i)
		if PAIRS[two] then
			table.insert(out, two)
			i += 2
		else
			local mapped = SOUNDS[one]
			if mapped then
				for _, m in mapped do
					table.insert(out, m)
				end
			elseif Runes.Futhark[one] then
				table.insert(out, one)
			elseif one == " " and #out > 0 and out[#out] ~= "|" then
				table.insert(out, "|")
			end
			i += 1
		end
	end
	if out[#out] == "|" then
		table.remove(out)
	end
	return out
end

local function plain(text: string): string
	-- Letters with marks fall back to the bare letter.
	local s = text
	local bare: { [string]: string } = { ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ý"] = "y", ["ö"] = "o", ["ø"] = "o", ["æ"] = "ae", ["å"] = "a", ["ä"] = "a", ["ð"] = "d", ["þ"] = "th" }
	for from, to in bare do
		s = string.gsub(s, from, to)
	end
	return string.upper(s)
end

export type Options = {
	height: number,
	thickness: number?, -- default a tenth of the height
	color: Color3?, -- the lit side
	shade: Color3?, -- the side in shadow
	gap: number?, -- between letters, in heights
	alpha: number?,
	runes: boolean?, -- true: transliterate into runes, false: Latin
	taper: boolean?, -- for large letters: thin at the ends, full in the middle, as a knife leaves it
	vertical: boolean?, -- letters under each other
	z: number?,
}

type Cut = { frame: Frame, size: UDim2, pos: UDim2, start: UDim2 }
export type Line = {
	root: Frame,
	width: number,
	height: number,
	cuts: { Cut },
	paints: { UIGradient },
	letters: { Frame },
	places: { number }, -- x of each letter
}

local function shades(lit: Color3, dark: Color3, dx: number, dy: number): ColorSequence
	-- The frame's own "down" points to the stroke's right-hand side. Light falls from the upper left.
	local len = math.sqrt(dx * dx + dy * dy)
	local facing = (-dy * 0.6 + dx * 0.8) / math.max(len, 1e-3) -- down-normal (-dy, dx) against light's travel
	local first, second = lit, dark
	if facing < 0 then
		first, second = dark, lit
	end
	local soft = math.abs(facing)
	local mid = lit:Lerp(dark, 0.35)
	local a, b = mid:Lerp(first, 0.35 + 0.65 * soft), mid:Lerp(second, 0.35 + 0.65 * soft)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, a),
		ColorSequenceKeypoint.new(0.48, a),
		ColorSequenceKeypoint.new(0.54, b),
		ColorSequenceKeypoint.new(1, b),
	})
end

local EDGE = Theme.alphas({ { 0, 1 }, { 0.14, 0 }, { 0.86, 0 }, { 1, 1 } }) -- soft long edges, so turned frames do not look stepped

function Runes.cut(parent: Instance, x1: number, y1: number, x2: number, y2: number, thickness: number, lit: Color3, dark: Color3, alpha: number?, z: number?, taper: boolean?): (Frame, UIGradient)
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	local f = Theme.frame(parent, {
		name = "Cut",
		size = if taper then UDim2.fromOffset(len + thickness * 0.35, thickness * 0.5) else UDim2.fromOffset(len + thickness * 0.55, thickness),
		pos = UDim2.fromOffset((x1 + x2) / 2, (y1 + y2) / 2),
		anchor = Vector2.new(0.5, 0.5),
		color = Color3.new(1, 1, 1),
		rot = math.deg(math.atan2(dy, dx)),
		alpha = alpha or 0,
		z = z,
	})
	local paint = shades(lit, dark, dx, dy)
	if taper then
		for _, part in { { 0.95, 1.2 }, { 0.86, 1.4 }, { 0.75, 1.6 }, { 0.6, 1.8 }, { 0.42, 2 } } do
			local belly = Theme.frame(f, { name = "Belly", size = UDim2.fromScale(part[1], part[2]), pos = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5), color = Color3.new(1, 1, 1), alpha = alpha or 0 })
			Theme.gradient(belly, paint, EDGE, 90)
		end
	end
	return f, Theme.gradient(f, paint, EDGE, 90)
end

local function glyphs(text: string, asRunes: boolean): { Glyph }
	local list: { Glyph } = {}
	if asRunes then
		for _, name in Runes.transliterate(text) do
			table.insert(list, if name == "|" then MARK else Runes.Futhark[name] or BLANK)
		end
	else
		for ch in string.gmatch(plain(text), ".") do
			local g = Runes.Latin[ch]
			if g then
				table.insert(list, g)
			elseif ch == " " then
				table.insert(list, BLANK)
			end
		end
	end
	return list
end

function Runes.measure(text: string, o: Options): number
	local gap, w = (o.gap or 0.28) * o.height, 0
	local list = glyphs(text, o.runes == true)
	for i, g in list do
		w += g.w * o.height
		if i < #list then
			w += gap
		end
	end
	return w
end

-- Cuts a line of letters. The root is exactly as wide as the letters.
function Runes.line(parent: Instance, text: string, o: Options): Line
	local h = o.height
	local t = o.thickness or h * 0.1
	local lit, dark = o.color or Theme.Color.Bone, o.shade or Theme.Color.BoneFaint
	local gap = (o.gap or 0.28) * h
	local root = Theme.frame(parent, { name = "Letters", z = o.z })
	local cuts: { Cut }, paints: { UIGradient } = {}, {}
	local letters: { Frame }, places: { number } = {}, {}
	local x, y, widest = 0, 0, 0
	local list = glyphs(text, o.runes == true)
	for i, g in list do
		if #g.s > 0 then
			local ox = if o.vertical then (0.6 - g.w) * h / 2 else x
			local letter = Theme.frame(root, { name = "Letter", size = UDim2.fromOffset(g.w * h, h), pos = UDim2.fromOffset(ox, y) })
			table.insert(letters, letter)
			table.insert(places, ox)
			for _, s in g.s do
				local f, paint = Runes.cut(letter, s[1] * h, s[2] * h, s[3] * h, s[4] * h, t, lit, dark, o.alpha, nil, o.taper)
				table.insert(cuts, { frame = f, size = f.Size, pos = f.Position, start = UDim2.fromOffset(s[1] * h, s[2] * h) })
				table.insert(paints, paint)
			end
		end
		local w = g.w * h
		if o.vertical then
			y += (if g == MARK then h * 0.9 else h) + gap
			widest = 0.6 * h
		else
			x += w + (if i < #list then gap else 0)
			widest = x
		end
	end
	local height = if o.vertical then math.max(0, y - gap) else h
	root.Size = UDim2.fromOffset(widest, height)
	return { root = root, width = widest, height = height, cuts = cuts, paints = paints, letters = letters, places = places }
end

function Runes.recolor(line: Line, lit: Color3, dark: Color3)
	for i, cut in line.cuts do
		local r = math.rad(cut.frame.Rotation)
		line.paints[i].Color = shades(lit, dark, math.cos(r), math.sin(r))
	end
end

-- Strokes appear one by one, as if a knife made them.
function Runes.draw(line: Line, seconds: number, delay: number?)
	local n = math.max(1, #line.cuts)
	local each = seconds / n
	for i, cut in line.cuts do
		cut.frame.Size = UDim2.fromOffset(0, cut.size.Y.Offset)
		cut.frame.Position = cut.start
		Theme.tween(cut.frame, math.max(0.12, each * 2.5), { Size = cut.size, Position = cut.pos }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, (delay or 0) + (i - 1) * each)
	end
end

-- Letters drift apart from the middle, slowly. `amount` is the extra width as a share of the line.
function Runes.spread(line: Line, amount: number, seconds: number)
	local middle = line.width / 2
	for i, letter in line.letters do
		local x = line.places[i]
		local centre = x + letter.Size.X.Offset / 2
		letter.Position = UDim2.fromOffset(x, 0)
		Theme.tween(letter, seconds, { Position = UDim2.fromOffset(x + (centre - middle) * amount, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	end
end

function Runes.clear(line: Line)
	line.root:Destroy()
	table.clear(line.cuts)
	table.clear(line.paints)
	table.clear(line.letters)
end

return Runes
