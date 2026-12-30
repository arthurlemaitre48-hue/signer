--!strict
-- One name and one long bar, low in the middle.
local Theme = require(script.Parent.Theme)
local Bar = require(script.Parent.Bar)
local Carve = require(script.Parent.Carve)

local C = Theme.Color
local BossBar = {}

export type BossBar = {
	set: (model: Model?, title: string) -> (),
	step: () -> (),
	model: () -> Model?,
	setShown: (boolean) -> (),
	layout: (Theme.View) -> (),
}

function BossBar.new(parent: Instance): BossBar
	local group = Theme.group(parent, { name = "Boss", anchor = Vector2.new(0.5, 1), visible = false })
	Carve.smoke(group, UDim2.new(1, 0, 1, 0), UDim2.new(), Vector2.zero, 0.62)
	local name = Theme.text(group, { name = "Name", face = Theme.Face.Display, z = 3 })
	Theme.stroke(name, C.Night, 2, 0.3, true)
	local bar = Bar.new(group, "Bar", { lit = C.BloodLit, deep = Color3.fromRGB(92, 24, 18), heavy = true, z = 3 })
	bar.root.AnchorPoint = Vector2.new(0.5, 0)
	local current: Model? = nil
	local allowed, on = true, false
	local function update()
		local want = allowed and current ~= nil
		if want ~= on then
			on = want
			Theme.show(group, want, if want then 0.9 else 0.7)
		end
	end
	return {
		set = function(model: Model?, title: string)
			current = model
			if model then
				name.Text = title
			end
			update()
		end,
		model = function()
			return current
		end,
		step = function()
			local m = current
			if m then
				local hp, most = m:GetAttribute("HP"), m:GetAttribute("MaxHP")
				if type(hp) == "number" and type(most) == "number" then
					bar.set(hp, most)
				end
			end
		end,
		setShown = function(v: boolean)
			allowed = v
			update()
		end,
		layout = function(view: Theme.View)
			local small = view.compact
			local w = if small then 520 else 1060
			group.Size = UDim2.fromOffset(w + 60, if small then 70 else 92)
			group.Position = UDim2.new(0.5, 0, 1, -((if small then 14 else 74) + view.bottom))
			name.TextSize = if small then 26 else 36
			name.Size = UDim2.new(1, -60, 0, if small then 32 else 46)
			name.Position = UDim2.fromOffset(34, 2)
			bar.root.Position = UDim2.new(0.5, 0, 0, if small then 42 else 56)
			bar.resize(w, if small then 11 else 15)
		end,
	}
end

return BossBar
