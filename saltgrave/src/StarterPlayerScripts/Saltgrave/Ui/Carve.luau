--!strict
-- The material kit: planks with grain, chiselled edges, worn iron, nails.
-- All of it is frames and gradients. A fixed seed makes every board the same each time.
local Theme = require(script.Parent.Theme)

local Carve = {}
local C = Theme.Color
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)

export type Dice = (low: number, high: number) -> number

function Carve.dice(seed: number): Dice
	local s = (seed * 7919 + 13) % 2147483647
	return function(low: number, high: number): number
		s = (s * 48271) % 2147483647
		return low + (high - low) * (s / 2147483647)
	end
end

-- A strip of streaks: twenty colour steps, the most one gradient may hold.
local function streaks(roll: Dice, dark: Color3, lit: Color3, rough: number): ColorSequence
	local keys, tone = {}, roll(0.25, 0.6)
	for i = 0, 19 do
		tone = math.clamp(tone + roll(-rough, rough), 0, 1)
		local c = dark:Lerp(lit, tone)
		if roll(0, 1) < 0.16 then
			c = c:Lerp(BLACK, roll(0.25, 0.6)) -- a dark pore line
		end
		table.insert(keys, ColorSequenceKeypoint.new(i / 19, c))
	end
	return ColorSequence.new(keys)
end

export type WoodOptions = {
	seed: number,
	along: ("x" | "y")?, -- the way the grain runs
	strips: number?, -- more strips, finer grain
	dark: Color3?,
	lit: Color3?,
	alpha: number?,
	z: number?,
	size: UDim2?,
	pos: UDim2?,
	cracks: number?,
	calm: boolean?, -- no bright veins, for boards that carry text
}

-- Fills the parent (or `size`) with a plank surface.
function Carve.wood(parent: Instance, o: WoodOptions): Frame
	local roll = Carve.dice(o.seed)
	local down = o.along ~= "x"
	local dark, lit = o.dark or C.WoodDeep, o.lit or C.Wood:Lerp(C.WoodLit, 0.35)
	local base = Theme.frame(parent, { name = "Wood", color = dark, alpha = o.alpha or 0, z = o.z or 0, size = o.size, pos = o.pos, clip = true })
	local n = o.strips or 3
	local at = 0
	for i = 1, n do
		local w = if i == n then 1 - at else (1 / n) * roll(0.8, 1.2)
		local strip = Theme.frame(base, {
			name = "Grain",
			color = WHITE,
			alpha = o.alpha or 0,
			size = if down then UDim2.new(w, 1, 1, 0) else UDim2.new(1, 0, w, 1),
			pos = if down then UDim2.fromScale(at, 0) else UDim2.fromScale(0, at),
		})
		Theme.gradient(strip, streaks(roll, dark, lit, 0.24), nil, if down then 0 else 90)
		at += w
	end
	-- Lines that start and stop, so the grain does not run ruler-straight from end to end.
	for _ = 1, n * 4 do
		local len, across, start = roll(0.15, 0.7), roll(0.02, 0.98), roll(-0.1, 0.75)
		local line = Theme.frame(base, {
			name = "Vein",
			color = if roll(0, 1) < 0.7 or o.calm then BLACK else C.WoodLit,
			size = if down then UDim2.new(0, roll(1, 3), len, 0) else UDim2.new(len, 0, 0, roll(1, 3)),
			pos = if down then UDim2.fromScale(across, start) else UDim2.fromScale(start, across),
			z = 2,
		})
		Theme.gradient(line, nil, Theme.alphas({ { 0, 1 }, { 0.3, 0.72 }, { 0.6, 0.5 }, { 1, 1 } }), if down then 90 else 0)
	end
	for _ = 1, o.cracks or 0 do
		local len, across = roll(0.06, 0.2), roll(0.08, 0.92)
		local fromStart = roll(0, 1) < 0.5
		local crack = Theme.frame(base, {
			name = "Crack",
			color = C.Pitch,
			size = if down then UDim2.new(0, 3, len, 0) else UDim2.new(len, 0, 0, 3),
			pos = if down then UDim2.fromScale(across, if fromStart then 0 else 1 - len) else UDim2.fromScale(if fromStart then 0 else 1 - len, across),
			z = 3,
		})
		local fade = if fromStart then { { 0, 0.05 }, { 0.5, 0.3 }, { 1, 1 } } else { { 0, 1 }, { 0.5, 0.3 }, { 1, 0.05 } }
		Theme.gradient(crack, nil, Theme.alphas(fade), if down then 90 else 0)
	end
	-- Handled wood is darker toward the ends and where it turns away.
	local worn = Theme.frame(base, { name = "Worn", color = BLACK, z = 4 })
	Theme.gradient(worn, nil, Theme.alphas({ { 0, 0.55 }, { 0.12, 0.88 }, { 0.5, 1 }, { 0.88, 0.86 }, { 1, 0.45 } }), if down then 0 else 90)
	local lie = Theme.frame(base, { name = "Lie", color = BLACK, z = 4 })
	Theme.gradient(lie, nil, Theme.alphas({ { 0, 0.5 }, { roll(0.2, 0.35), 0.95 }, { roll(0.55, 0.75), 0.82 }, { 1, 0.45 } }), if down then 90 else 0)
	return base
end

-- Paired strokes: light where the chisel left an edge, dark where it cut away.
function Carve.edges(parent: Instance, raised: boolean, strength: number?, z: number?)
	local k = strength or 1
	local top, low = C.WoodLit:Lerp(C.Bone, 0.25), BLACK
	if not raised then
		top, low = low, top
	end
	local a, b = if raised then 1 - 0.55 * k else 1 - 0.8 * k, if raised then 1 - 0.85 * k else 1 - 0.32 * k
	local zz = z or 6
	Theme.frame(parent, { name = "EdgeT", color = top, alpha = a, size = UDim2.new(1, 0, 0, 2), z = zz })
	Theme.frame(parent, { name = "EdgeL", color = top, alpha = a + (1 - a) * 0.3, size = UDim2.new(0, 2, 1, 0), z = zz })
	Theme.frame(parent, { name = "EdgeB", color = low, alpha = b, size = UDim2.new(1, 0, 0, 2), pos = UDim2.new(0, 0, 1, -2), z = zz })
	Theme.frame(parent, { name = "EdgeR", color = low, alpha = b, size = UDim2.new(0, 2, 1, 0), pos = UDim2.new(1, -2, 0, 0), z = zz })
end

-- One long cut in the wood.
function Carve.groove(parent: Instance, pos: UDim2, size: UDim2, z: number?): Frame
	local flat = size.X.Scale > 0 or size.X.Offset > size.Y.Offset
	local cut = Theme.frame(parent, { name = "Groove", pos = pos, size = size, color = BLACK, z = z or 5 })
	local fade = Theme.alphas({ { 0, 1 }, { 0.08, 0.3 }, { 0.55, 0.4 }, { 0.93, 0.35 }, { 1, 1 } })
	Theme.gradient(cut, nil, fade, if flat then 0 else 90)
	local lip = Theme.frame(cut, {
		name = "Lip",
		color = C.WoodLit:Lerp(C.Bone, 0.2),
		size = if flat then UDim2.new(1, 0, 0, 1) else UDim2.new(0, 1, 1, 0),
		pos = if flat then UDim2.fromScale(0, 1) else UDim2.fromScale(1, 0),
	})
	Theme.gradient(lip, nil, Theme.alphas({ { 0, 1 }, { 0.1, 0.55 }, { 0.5, 0.75 }, { 0.9, 0.6 }, { 1, 1 } }), if flat then 0 else 90)
	return cut
end

-- A hammered nail head.
function Carve.nail(parent: Instance, pos: UDim2, size: number, z: number?): Frame
	local seat = Theme.frame(parent, { name = "Nail", pos = pos, size = UDim2.fromOffset(size + 4, size + 4), anchor = Vector2.new(0.5, 0.5), color = BLACK, alpha = 0.45, z = z or 8 })
	Theme.corner(seat, UDim.new(0.5, 0))
	local head = Theme.frame(seat, { name = "Head", pos = UDim2.new(0.5, 0, 0.5, -1), size = UDim2.fromOffset(size, size), anchor = Vector2.new(0.5, 0.5), color = WHITE })
	Theme.corner(head, UDim.new(0.5, 0))
	Theme.gradient(head, ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.IronLit),
		ColorSequenceKeypoint.new(0.35, C.Iron),
		ColorSequenceKeypoint.new(1, C.IronDeep),
	}), nil, 55)
	local dent = Theme.frame(head, { name = "Dent", pos = UDim2.fromScale(0.36, 0.3), size = UDim2.fromScale(0.26, 0.2), anchor = Vector2.new(0.5, 0.5), color = C.Bone, alpha = 0.55 })
	Theme.corner(dent, UDim.new(0.5, 0))
	return seat
end

export type IronOptions = {
	seed: number,
	pos: UDim2?,
	size: UDim2?,
	anchor: Vector2?,
	upright: boolean?, -- a band that runs down instead of across
	nails: number?,
	nailSize: number?,
	z: number?,
}

-- A forged strap: uneven grey, a bright worn edge, rust in the low places, nails.
function Carve.iron(parent: Instance, o: IronOptions): Frame
	local roll = Carve.dice(o.seed)
	local up = o.upright == true
	local band = Theme.frame(parent, { name = "Iron", pos = o.pos, size = o.size, anchor = o.anchor, color = WHITE, z = o.z or 7 })
	local keys = {}
	for i = 0, 15 do
		local c = C.IronDeep:Lerp(C.Iron, roll(0.35, 1))
		if roll(0, 1) < 0.18 then
			c = c:Lerp(C.IronLit, roll(0.15, 0.4))
		elseif roll(0, 1) < 0.2 then
			c = c:Lerp(Color3.fromRGB(84, 50, 32), roll(0.3, 0.6))
		end
		table.insert(keys, ColorSequenceKeypoint.new(i / 15, c))
	end
	Theme.gradient(band, ColorSequence.new(keys), nil, if up then 90 else 0)
	local round = Theme.frame(band, { name = "Round", color = BLACK, z = 2 })
	Theme.gradient(round, nil, Theme.alphas({ { 0, 0.8 }, { 0.25, 1 }, { 0.6, 0.85 }, { 1, 0.3 } }), if up then 0 else 90)
	local glint = Theme.frame(band, {
		name = "Glint",
		color = C.IronLit:Lerp(C.Bone, 0.3),
		size = if up then UDim2.new(0, 2, 1, 0) else UDim2.new(1, 0, 0, 2),
		z = 3,
	})
	Theme.gradient(glint, nil, Theme.alphas({ { 0, 0.7 }, { roll(0.15, 0.3), 0.25 }, { roll(0.4, 0.5), 0.85 }, { roll(0.65, 0.8), 0.35 }, { 1, 0.8 } }), if up then 90 else 0)
	Theme.frame(band, {
		name = "Under",
		color = BLACK,
		alpha = 0.2,
		size = if up then UDim2.new(0, 2, 1, 0) else UDim2.new(1, 0, 0, 2),
		pos = if up then UDim2.new(1, -2, 0, 0) else UDim2.new(0, 0, 1, -2),
		z = 3,
	})
	-- The strap throws a small shadow on the wood.
	local cast = Theme.frame(band, {
		name = "Cast",
		color = BLACK,
		size = if up then UDim2.new(0, 8, 1, 0) else UDim2.new(1, 0, 0, 8),
		pos = if up then UDim2.fromScale(1, 0) else UDim2.fromScale(0, 1),
	})
	Theme.gradient(cast, nil, Theme.alphas({ { 0, 0.45 }, { 1, 1 } }), if up then 0 else 90)
	local n = o.nails or 0
	for i = 1, n do
		local at = if n == 1 then 0.5 else (i - 0.5) / n
		Carve.nail(band, if up then UDim2.fromScale(0.5, at) else UDim2.fromScale(at, 0.5), o.nailSize or 12, 4)
	end
	return band
end

export type SheetOptions = {
	name: string?,
	seed: number,
	size: UDim2?,
	pos: UDim2?,
	anchor: Vector2?,
	alpha: number?,
	z: number?,
}

-- Smoke-black oak with a hair of iron round it. Quiet on purpose: words go on top.
function Carve.sheet(parent: Instance?, o: SheetOptions): (Frame, Frame)
	local root = Theme.frame(parent, { name = o.name or "Sheet", size = o.size, pos = o.pos, anchor = o.anchor, z = o.z })
	Theme.shadow(root, 60, 0.35, 10)
	Carve.wood(root, { seed = o.seed, along = "x", strips = 6, dark = Color3.fromRGB(10, 8, 7), lit = Color3.fromRGB(33, 25, 19), alpha = o.alpha or 0.06, calm = true })
	-- A fine line, a gap, a finer line.
	Theme.stroke(root, C.IronDeep, 2, 0.1)
	local rule = Theme.frame(root, { name = "Rule", size = UDim2.new(1, -16, 1, -16), pos = UDim2.fromOffset(8, 8), z = 3 })
	Theme.stroke(rule, C.IronLit, 1, 0.72)
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		Carve.corner(root, corner, 58, 5)
	end
	local inner = Theme.frame(root, { name = "Inner", z = 12 })
	return root, inner
end

-- Two thin worn straps that meet under one small nail.
function Carve.corner(parent: Instance, corner: Vector2, reach: number, width: number)
	local sx, sy = if corner.X == 0 then 1 else -1, if corner.Y == 0 then 1 else -1
	local out = 2
	for k = 1, 2 do
		local flat = k == 1
		local strap = Theme.frame(parent, {
			name = "Strap",
			color = Color3.new(1, 1, 1),
			anchor = corner,
			pos = UDim2.new(corner.X, -sx * out, corner.Y, -sy * out),
			size = if flat then UDim2.fromOffset(reach, width) else UDim2.fromOffset(width, reach),
			z = 9,
		})
		local first = if flat then corner.X == 0 else corner.Y == 0
		local a, b = C.IronLit, C.Iron
		Theme.gradient(strap, if first then Theme.colors(a, b) else Theme.colors(b, a), Theme.alphas(if first then { { 0, 0 }, { 0.7, 0.1 }, { 1, 1 } } else { { 0, 1 }, { 0.3, 0.1 }, { 1, 0 } }), if flat then 0 else 90)
	end
	Carve.nail(parent, UDim2.new(corner.X, sx * (width / 2 - out + 1), corner.Y, sy * (width / 2 - out + 1)), math.min(7, width + 2), 11)
end

-- A hairline that thins out at both ends, with a small turned square in the middle.
function Carve.rule(parent: Instance, pos: UDim2, size: UDim2, color: Color3?, bead: boolean?): Frame
	local line = Theme.frame(parent, { name = "Rule", pos = pos, size = size, anchor = Vector2.new(0.5, 0.5), color = color or C.IronLit, z = 3 })
	Theme.gradient(line, nil, Theme.alphas({ { 0, 1 }, { 0.3, 0.45 }, { 0.5, 0.2 }, { 0.7, 0.45 }, { 1, 1 } }), 0)
	if bead then
		Carve.bead(parent, pos, 9, color or C.IronLit, 4)
	end
	return line
end

function Carve.bead(parent: Instance, pos: UDim2, size: number, color: Color3, z: number?): Frame
	local bead = Theme.frame(parent, { name = "Bead", pos = pos, size = UDim2.fromOffset(size, size), anchor = Vector2.new(0.5, 0.5), color = color, rot = 45, z = z or 4 })
	Theme.gradient(bead, Theme.colors(Color3.new(1, 1, 1), Color3.fromRGB(110, 110, 110)), nil, 45)
	return bead
end

-- Soft dark behind text that has no sheet of its own. `across`: fades at the left and right, else at top and bottom.
function Carve.smoke(parent: Instance, alpha: number, across: boolean): Frame
	local f = Theme.frame(parent, { name = "Smoke", color = C.Night, z = 0 })
	Theme.gradient(f, nil, Theme.alphas({ { 0, 1 }, { 0.25, alpha + (1 - alpha) * 0.35 }, { 0.5, alpha }, { 0.75, alpha + (1 - alpha) * 0.35 }, { 1, 1 } }), if across then 0 else 90)
	return f
end

return Carve
