--!strict
-- Short news, one line at a time, near the top.
local Theme = require(script.Parent.Theme)
local Carve = require(script.Parent.Carve)

local C = Theme.Color
local Toasts = {}
local HOLD, MOST = 2.6, 4

export type Toasts = { push: (string) -> (), layout: (Theme.View) -> () }

function Toasts.new(parent: Instance): Toasts
	local group = Theme.group(parent, { name = "Toast", anchor = Vector2.new(0.5, 0), visible = false })
	Carve.smoke(group, 0.25, true)
	Carve.rule(group, UDim2.new(0.5, 0, 0, 1), UDim2.new(0.9, 0, 0, 1))
	Carve.rule(group, UDim2.new(0.5, 0, 1, -1), UDim2.new(0.9, 0, 0, 1))
	local words = Theme.text(group, { name = "Words", x = Enum.TextXAlignment.Center, z = 3 })
	Theme.stroke(words, C.Night, 1, 0.35, true)
	local queue: { string } = {}
	local running = false
	local function run()
		running = true
		while #queue > 0 do
			words.Text = table.remove(queue, 1) :: string
			Theme.show(group, true, 0.3)
			task.wait(if #queue > 0 then HOLD * 0.6 else HOLD)
			Theme.show(group, false, 0.4)
			task.wait(0.45)
		end
		running = false
	end
	return {
		push = function(text: string)
			if text == "" or queue[#queue] == text or (running and #queue == 0 and words.Text == text) then
				return
			end
			if #queue >= MOST then
				table.remove(queue, 1)
			end
			table.insert(queue, text)
			if not running then
				task.spawn(run)
			end
		end,
		layout = function(view: Theme.View)
			local small = view.compact
			group.Size = UDim2.fromOffset(if small then 860 else 1080, if small then 46 else 58)
			group.Position = UDim2.new(0.5, 0, 0, if small then 150 else 170)
			words.TextSize = if small then 25 else 29
		end,
	}
end

return Toasts
