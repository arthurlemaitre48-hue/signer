--!strict
-- Small silhouettes for the slots. A shape is an outline, filled with thin slices like planed wood.
local Theme = require(script.Parent.Theme)
local Runes = require(script.Parent.Runes)

local C = Theme.Color
local Icons = {}

type Point = { number } -- x, y in shares of the box
type Paint = { left: Color3, middle: Color3, right: Color3 }

local IRON: Paint = { left = C.Bone:Lerp(C.IronLit, 0.55), middle = Color3.fromRGB(112, 117, 118), right = Color3.fromRGB(66, 70, 72) }
local ASH: Paint = { left = Color3.fromRGB(176, 146, 108), middle = Color3.fromRGB(128, 99, 70), right = Color3.fromRGB(72, 54, 38) }
local HORN: Paint = { left = Color3.fromRGB(120, 98, 74), middle = Color3.fromRGB(205, 184, 150), right = Color3.fromRGB(92, 70, 50) }

local SOFT = Theme.alphas({ { 0, 0.7 }, { 0.06, 0 }, { 0.94, 0 }, { 1, 0.7 } })

-- Fills an outline with level slices. Handles outlines that a slice crosses more than twice.
local function fill(root: Frame, size: number, outline: { Point }, paint: Paint, z: number)
	local top: number, low: number = outline[1][2], outline[1][2]
	for _, p in outline do
		local at: number = p[2]
		if at < top then
			top = at
		elseif at > low then
			low = at
		end
	end
	local step: number = 1.5 / size
	local colors = ColorSequence.new({
		ColorSequenceKeypoint.new(0, paint.left),
		ColorSequenceKeypoint.new(0.22, paint.middle:Lerp(paint.left, 0.35)),
		ColorSequenceKeypoint.new(0.6, paint.middle),
		ColorSequenceKeypoint.new(1, paint.right),
	})
	local y: number = top + step / 2
	while y < low do
		local hits: { number } = {}
		for i, a in outline do
			local b = outline[i % #outline + 1]
			if (a[2] <= y) ~= (b[2] <= y) then
				table.insert(hits, a[1] + (y - a[2]) / (b[2] - a[2]) * (b[1] - a[1]))
			end
		end
		table.sort(hits)
		for i = 1, #hits - 1, 2 do
			local slice = Theme.frame(root, {
				name = "Slice",
				color = Color3.new(1, 1, 1),
				pos = UDim2.fromOffset(hits[i] * size, (y - step / 2) * size),
				size = UDim2.fromOffset((hits[i + 1] - hits[i]) * size, step * size * 2), -- laid over each other, so no seams show at odd scales
				z = z,
			})
			Theme.gradient(slice, colors, SOFT, 0)
		end
		y += step
	end
end

-- The horn: a curve that thins from mouth to tip.
local function hornOutline(): { Point }
	local near: { Point }, far: { Point } = {}, {}
	for i = 0, 18 do
		local t = i / 18
		local u = 1 - t
		local x = u * u * 0.2 + 2 * u * t * 0.3 + t * t * 0.95
		local y = u * u * 0.2 + 2 * u * t * 0.92 + t * t * 0.6
		local dx = 2 * u * (0.3 - 0.2) + 2 * t * (0.95 - 0.3)
		local dy = 2 * u * (0.92 - 0.2) + 2 * t * (0.6 - 0.92)
		local len = math.sqrt(dx * dx + dy * dy)
		local half = 0.13 * u ^ 0.8 + 0.008
		table.insert(near, { x - dy / len * half, y + dx / len * half })
		table.insert(far, 1, { x + dy / len * half, y - dx / len * half })
	end
	for _, p in far do
		table.insert(near, p)
	end
	return near
end

local AXE_HEAD: { Point } = {
	{ 0.72, 0.13 }, { 0.71, 0.3 }, { 0.56, 0.31 }, { 0.45, 0.36 }, { 0.38, 0.46 }, { 0.34, 0.63 },
	{ 0.22, 0.57 }, { 0.13, 0.46 }, { 0.09, 0.33 }, { 0.1, 0.19 }, { 0.16, 0.06 }, { 0.3, 0.13 }, { 0.5, 0.16 },
}
local OAR_BLADE: { Point } = {
	{ 0.54, 0.46 }, { 0.58, 0.3 }, { 0.7, 0.12 }, { 0.84, 0.04 }, { 0.93, 0.09 }, { 0.93, 0.22 }, { 0.82, 0.37 }, { 0.66, 0.5 }, { 0.58, 0.52 },
}

local function rod(root: Frame, size: number, x1: number, y1: number, x2: number, y2: number, t: number, paint: Paint, z: number)
	Runes.cut(root, x1 * size, y1 * size, x2 * size, y2 * size, t * size, paint.left, paint.right, 0, z)
end

function Icons.draw(parent: Instance, name: string, size: number): Frame
	local root = Theme.frame(parent, { name = name, size = UDim2.fromOffset(size, size), anchor = Vector2.new(0.5, 0.5), pos = UDim2.fromScale(0.5, 0.5), z = 3 })
	if name == "Horn" then
		fill(root, size, hornOutline(), HORN, 3)
		rod(root, size, 0.06, 0.2, 0.36, 0.17, 0.06, IRON, 5)
		rod(root, size, 0.23, 0.63, 0.41, 0.47, 0.035, IRON, 5)
		rod(root, size, 0.9, 0.57, 0.97, 0.63, 0.05, IRON, 5)
	elseif name == "Oar" then
		rod(root, size, 0.1, 0.97, 0.62, 0.42, 0.055, ASH, 3)
		fill(root, size, OAR_BLADE, ASH, 4)
		rod(root, size, 0.6, 0.45, 0.87, 0.12, 0.018, ASH, 5)
		rod(root, size, 0.52, 0.42, 0.63, 0.53, 0.04, IRON, 6)
		rod(root, size, 0.15, 0.83, 0.23, 0.9, 0.035, IRON, 6)
	else
		rod(root, size, 0.4, 0.97, 0.66, 0.05, 0.06, ASH, 3)
		fill(root, size, AXE_HEAD, IRON, 4)
		rod(root, size, 0.44, 0.67, 0.52, 0.7, 0.03, IRON, 6)
		rod(root, size, 0.42, 0.73, 0.5, 0.76, 0.03, IRON, 6)
	end
	return root
end

-- A coin with a square bite, as worn as the hands it went through.
function Icons.coin(parent: Instance, size: number): Frame
	local root = Theme.frame(parent, { name = "Coin", size = UDim2.fromOffset(size, size), color = Color3.new(1, 1, 1) })
	Theme.corner(root, UDim.new(0.5, 0))
	Theme.gradient(root, Theme.colors(C.Bone:Lerp(C.IronLit, 0.3), Color3.fromRGB(128, 122, 108), C.Iron), nil, 60)
	local ring = Theme.frame(root, { name = "Ring", size = UDim2.new(1, -7, 1, -7), pos = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5) })
	Theme.corner(ring, UDim.new(0.5, 0))
	Theme.stroke(ring, C.Night, 1, 0.4)
	Theme.frame(root, { name = "Bite", color = C.Night, alpha = 0.15, size = UDim2.fromScale(0.26, 0.26), pos = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5), rot = 45, z = 2 })
	return root
end

return Icons
