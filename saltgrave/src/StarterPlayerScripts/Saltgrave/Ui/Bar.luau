--!strict
-- A long thin trough with fine iron caps. What is lost stays pale for a breath, then drains.
local Theme = require(script.Parent.Theme)
local Carve = require(script.Parent.Carve)

local C = Theme.Color
local Bar = {}

export type Bar = {
	root: Frame,
	set: (now: number, most: number) -> (),
	resize: (width: number, height: number) -> (),
	flash: () -> (),
}

export type Options = {
	lit: Color3,
	deep: Color3,
	z: number?,
	plain: boolean?, -- no caps, for the small bars over heads
	heavy: boolean?, -- a little more iron, for the boss
}

local function cap(root: Frame, side: number, heavy: boolean)
	local at = UDim2.new(side, if side == 0 then -2 else 2, 0.5, 0)
	local reach = if heavy then 8 else 5
	local post = Theme.frame(root, { name = "Cap", color = Color3.new(1, 1, 1), anchor = Vector2.new(0.5, 0.5), pos = at, size = UDim2.new(0, if heavy then 5 else 4, 1, reach * 2), z = 6 })
	Theme.gradient(post, Theme.colors(C.Iron, C.IronLit, C.Iron), Theme.alphas({ { 0, 0.5 }, { 0.25, 0 }, { 0.75, 0 }, { 1, 0.5 } }), 90)
	Carve.bead(root, at, if heavy then 13 else 9, C.IronLit, 7)
	-- The strap runs on along the edge and thins out.
	for _, y in { 0, 1 } do
		local strap = Theme.frame(root, { name = "Strap", color = C.IronLit, size = UDim2.new(0.12, 0, 0, 1), pos = UDim2.new(side, 0, y, if y == 0 then -2 else 1), anchor = Vector2.new(side, 0), z = 6 })
		Theme.gradient(strap, nil, Theme.alphas(if side == 0 then { { 0, 0 }, { 1, 1 } } else { { 0, 1 }, { 1, 0 } }), 0)
	end
end

function Bar.new(parent: Instance, name: string, o: Options): Bar
	local root = Theme.frame(parent, { name = name, color = Color3.fromRGB(9, 8, 8), alpha = 0.22, z = o.z })
	local bed = Theme.frame(root, { name = "Bed", pos = UDim2.fromOffset(1, 1), size = UDim2.new(1, -2, 1, -2), z = 2, clip = true })
	local ghost = Theme.frame(bed, { name = "Ghost", color = C.Ghost, alpha = 0.2, z = 1 })
	local fill = Theme.frame(bed, { name = "Fill", color = Color3.new(1, 1, 1), z = 2 })
	Theme.gradient(fill, Theme.colors(o.lit, o.deep:Lerp(o.lit, 0.4), o.deep), nil, 90)
	local worn = Theme.frame(fill, { name = "Worn", color = Color3.new(0, 0, 0) }) -- darker at the root, as if stained in
	Theme.gradient(worn, nil, Theme.alphas({ { 0, 0.5 }, { 0.35, 0.85 }, { 0.8, 1 }, { 1, 1 } }), 0)
	local tip = Theme.frame(fill, { name = "Tip", color = C.Bone, alpha = 0.45, size = UDim2.new(0, 2, 1, 0), pos = UDim2.fromScale(1, 0), anchor = Vector2.new(1, 0) })
	local light = Theme.frame(bed, { name = "Flash", color = C.Bone, alpha = 1, z = 3 })
	Theme.stroke(root, Color3.new(0, 0, 0), 1, 0.25)
	if not o.plain then
		cap(root, 0, o.heavy == true)
		cap(root, 1, o.heavy == true)
	end

	local shown = 1
	return {
		root = root,
		set = function(now: number, most: number)
			local part = if most > 0 then math.clamp(now / most, 0, 1) else 0
			if math.abs(part - shown) < 1e-4 then
				return
			end
			local goal = { Size = UDim2.fromScale(part, 1) }
			Theme.tween(fill, if part < shown then 0.1 else 0.3, goal)
			if part < shown then
				Theme.tween(ghost, 0.6, goal, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, 0.5)
			else
				Theme.tween(ghost, 0.3, goal)
			end
			tip.Visible = part > 0.01 and part < 0.999
			shown = part
		end,
		resize = function(width: number, height: number)
			root.Size = UDim2.fromOffset(width, height)
		end,
		flash = function()
			light.BackgroundTransparency = 0.5
			Theme.tween(light, 0.35, { BackgroundTransparency = 1 })
		end,
	}
end

return Bar
