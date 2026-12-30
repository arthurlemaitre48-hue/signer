--!strict
-- What people say, low on the screen. The name is small; the words carry it.
local Theme = require(script.Parent.Theme)
local Carve = require(script.Parent.Carve)

local C = Theme.Color
local Subtitles = {}

export type Subtitles = {
	say: (speaker: string?, text: string?) -> (),
	setOn: (boolean) -> (),
	layout: (view: Theme.View, barred: boolean) -> (),
}

function Subtitles.new(parent: Instance): Subtitles
	local group = Theme.group(parent, { name = "Subtitles", anchor = Vector2.new(0.5, 1), visible = false })
	Carve.smoke(group, 0.45, false)
	local name = Theme.text(group, { name = "Speaker", x = Enum.TextXAlignment.Center, y = Enum.TextYAlignment.Bottom, color = C.Ember, face = Theme.Face.Display, z = 2 })
	local words = Theme.text(group, { name = "Words", x = Enum.TextXAlignment.Center, y = Enum.TextYAlignment.Top, wrap = true, line = 1.15, z = 2 })
	Theme.stroke(name, C.Night, 1, 0.35, true)
	Theme.stroke(words, C.Night, 1, 0.35, true)
	local on, speaking = true, false

	return {
		say = function(speaker: string?, text: string?)
			speaking = text ~= nil and text ~= ""
			if not speaking then
				Theme.show(group, false, 0.3)
				return
			end
			name.Text = speaker or ""
			words.Text = text or ""
			-- Narration has no name and leans.
			words.FontFace = if speaker then Theme.Face.Body else Theme.Face.BodyItalic
			if on then
				Theme.show(group, true, 0.25)
			end
		end,
		setOn = function(v: boolean)
			on = v
			Theme.show(group, on and speaking, 0.2)
		end,
		layout = function(view: Theme.View, barred: boolean)
			local small = view.compact
			local px, top = if small then 27 else 35, if small then 38 else 50
			local tall = top + px * 1.25 * 1.15 * 2 + 12
			local wide = math.min(view.w - 80, if small then 900 else 1320)
			group.Size = UDim2.new(1, 0, 0, tall + (if small then 50 else 80))
			local low = if barred then view.h * 0.115 + 16 elseif small then 118 else 190
			group.Position = UDim2.new(0.5, 0, 1, -(low + view.bottom) + (if small then 25 else 40))
			name.TextSize = if small then 32 else 42
			name.Size = UDim2.new(1, 0, 0, top - 4)
			name.Position = UDim2.fromOffset(0, if small then 25 else 40)
			words.TextSize = px
			words.AnchorPoint = Vector2.new(0.5, 0)
			words.Position = UDim2.new(0.5, 0, 0, top + (if small then 25 else 40))
			words.Size = UDim2.fromOffset(wide, tall - top)
		end,
	}
end

return Subtitles
