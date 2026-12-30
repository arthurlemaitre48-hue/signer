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
	Carve.smoke(group, UDim2.fromScale(1, 1), UDim2.new(), Vector2.zero, 0.5)
	local name = Theme.text(group, { name = "Speaker", x = Enum.TextXAlignment.Center, y = Enum.TextYAlignment.Bottom, color = C.Ember, face = Theme.Face.Display, z = 2 })
	local words = Theme.text(group, { name = "Words", x = Enum.TextXAlignment.Center, y = Enum.TextYAlignment.Top, wrap = true, line = 1.15, z = 2 })
	Theme.stroke(name, C.Night, 2, 0.3, true)
	Theme.stroke(words, C.Night, 2, 0.3, true)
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
			local px, top = if small then 25 else 32, if small then 34 else 44
			local tall = top + px * 1.25 * 1.15 * 2 + 12
			group.Size = UDim2.fromOffset(math.min(view.w - 80, if small then 860 else 1300), tall)
			local low = if barred then view.h * 0.115 + 16 elseif small then 118 else 190
			group.Position = UDim2.new(0.5, 0, 1, -(low + view.bottom))
			name.TextSize = if small then 25 else 32
			name.Size = UDim2.new(1, 0, 0, top - 4)
			words.TextSize = px
			words.Position = UDim2.fromOffset(40, top)
			words.Size = UDim2.new(1, -80, 1, -top)
		end,
	}
end

return Subtitles
