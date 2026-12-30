--!strict
-- Small drawings for the slots, made of the same cuts as the letters. Each fills a box `size` wide and high.
local Theme = require(script.Parent.Theme)
local Runes = require(script.Parent.Runes)

local C = Theme.Color
local Icons = {}

-- x1, y1, x2, y2, thickness, in shares of the box; true for iron, false for wood
type Mark = { x1: number, y1: number, x2: number, y2: number, t: number, iron: boolean }
local function m(x1: number, y1: number, x2: number, y2: number, t: number, iron: boolean): Mark
	return { x1 = x1, y1 = y1, x2 = x2, y2 = y2, t = t, iron = iron }
end

local ART: { [string]: { Mark } } = {
	Axe = {
		m(0.24, 0.94, 0.66, 0.1, 0.06, false),
		m(0.5, 0.2, 0.7, 0.3, 0.09, true),
		m(0.5, 0.2, 0.3, 0.13, 0.07, true),
		m(0.52, 0.27, 0.25, 0.27, 0.08, true),
		m(0.5, 0.33, 0.24, 0.42, 0.08, true),
		m(0.48, 0.38, 0.27, 0.55, 0.06, true),
		m(0.28, 0.1, 0.19, 0.32, 0.045, true),
		m(0.19, 0.31, 0.24, 0.6, 0.045, true),
	},
	Oar = {
		m(0.2, 0.95, 0.62, 0.38, 0.06, false),
		m(0.62, 0.38, 0.86, 0.06, 0.17, false),
		m(0.6, 0.36, 0.78, 0.07, 0.04, false),
		m(0.7, 0.44, 0.9, 0.16, 0.04, false),
		m(0.56, 0.38, 0.66, 0.46, 0.05, true),
	},
	Horn = {
		m(0.2, 0.14, 0.5, 0.26, 0.05, true),
		m(0.23, 0.24, 0.47, 0.34, 0.12, false),
		m(0.29, 0.35, 0.49, 0.44, 0.12, false),
		m(0.37, 0.45, 0.54, 0.56, 0.11, false),
		m(0.46, 0.54, 0.62, 0.66, 0.1, false),
		m(0.55, 0.62, 0.74, 0.72, 0.075, false),
		m(0.68, 0.7, 0.86, 0.74, 0.045, false),
		m(0.44, 0.58, 0.58, 0.46, 0.03, true),
	},
}

function Icons.draw(parent: Instance, name: string, size: number): Frame
	local root = Theme.frame(parent, { name = name, size = UDim2.fromOffset(size, size), anchor = Vector2.new(0.5, 0.5), pos = UDim2.fromScale(0.5, 0.5), z = 3 })
	for i, k in ART[name] or ART.Axe do
		local lit, dark = C.Bone:Lerp(C.WoodLit, 0.5), C.WoodDeep:Lerp(C.WoodLit, 0.35)
		if k.iron then
			lit, dark = C.IronLit:Lerp(C.Bone, 0.4), C.Iron
		end
		Runes.cut(root, k.x1 * size, k.y1 * size, k.x2 * size, k.y2 * size, k.t * size, lit, dark, 0, if k.iron then 5 else 3 + i % 2)
	end
	return root
end

-- A coin with a square bite, as worn as the hands it went through.
function Icons.coin(parent: Instance, size: number): Frame
	local root = Theme.frame(parent, { name = "Coin", size = UDim2.fromOffset(size, size), color = Color3.new(1, 1, 1) })
	Theme.corner(root, UDim.new(0.5, 0))
	Theme.gradient(root, Theme.colors(C.Bone:Lerp(C.IronLit, 0.5), C.Iron, C.IronDeep), nil, 60)
	local ring = Theme.frame(root, { name = "Ring", size = UDim2.new(1, -7, 1, -7), pos = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5) })
	Theme.corner(ring, UDim.new(0.5, 0))
	Theme.stroke(ring, C.Night, 1, 0.4)
	Theme.frame(root, { name = "Bite", color = C.Night, alpha = 0.15, size = UDim2.fromScale(0.26, 0.26), pos = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5), rot = 45, z = 2 })
	return root
end

return Icons
