--!strict
-- The toll counter. Digits roll like worn coins being turned over.
local Theme = require(script.Parent.Theme)

local Tally = {}
local PLACES = 7

export type Tally = { root: Frame, set: (number, boolean?) -> (), resize: (px: number) -> () }

function Tally.new(parent: Instance): Tally
	local root = Theme.frame(parent, { name = "Tally" })
	local wheels: { { box: Frame, strip: Frame, digits: { TextLabel } } } = {}
	for i = 1, PLACES do -- 1 is the units, on the far right
		local box = Theme.frame(root, { name = "Place" .. i, clip = true })
		local strip = Theme.frame(box, { name = "Strip" })
		local digits: { TextLabel } = {}
		for d = 0, 9 do
			digits[d + 1] = Theme.text(strip, { name = tostring(d), text = tostring(d), face = Theme.Face.Display, x = Enum.TextXAlignment.Center, size = UDim2.fromScale(1, 1), pos = UDim2.fromScale(0, d) })
		end
		wheels[i] = { box = box, strip = strip, digits = digits }
	end
	return {
		root = root,
		set = function(n: number, now: boolean?)
			local whole = math.clamp(math.floor(n + 0.5), 0, 10 ^ PLACES - 1)
			for i, wheel in wheels do
				local digit = (whole // 10 ^ (i - 1)) % 10
				local goal = { Position = UDim2.fromScale(0, -digit) }
				wheel.box.Visible = i == 1 or whole >= 10 ^ (i - 1)
				Theme.tween(wheel.strip, if now then 0 else 0.45 + i * 0.08, goal, Enum.EasingStyle.Cubic)
			end
		end,
		resize = function(px: number)
			local w, h = px * 0.5, px * 1.2
			root.Size = UDim2.fromOffset(w * PLACES, h)
			for i, wheel in wheels do
				wheel.box.Size = UDim2.new(0, w, 1, 0)
				wheel.box.Position = UDim2.new(1, -w * i, 0, 0)
				for _, t in wheel.digits do
					t.TextSize = px
				end
			end
		end,
	}
end

return Tally
