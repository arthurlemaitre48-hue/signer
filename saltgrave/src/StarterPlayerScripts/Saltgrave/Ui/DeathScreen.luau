--!strict
-- Going under. In Normal it is a pause; in Hardcore it is a name cut in the dark.
local Theme = require(script.Parent.Theme)
local Carve = require(script.Parent.Carve)
local Runes = require(script.Parent.Runes)
local Button = require(script.Parent.Button)
local Focus = require(script.Parent.Focus)
local Overlay = require(script.Parent.Overlay)

local C = Theme.Color
local DeathScreen = {}

export type Data = { mode: string, seconds: number, name: string, cause: string, toll: number, level: number }
export type DeathScreen = {
	open: (Data) -> (),
	close: () -> (),
	holding: () -> boolean, -- the memorial is still being read
	onRelease: (() -> ()) -> (),
	layout: (Theme.View) -> (),
}

function DeathScreen.new(parent: Instance, over: Overlay.Overlay): DeathScreen
	local group = Theme.group(parent, { name = "Death", visible = false })
	local black = Theme.frame(group, { name = "Water", color = Color3.fromRGB(2, 3, 4), alpha = 1, z = 0 })
	local below = Theme.frame(group, { name = "Below", anchor = Vector2.new(0.5, 0), alpha = 1 })
	local lost = Theme.text(below, { name = "Lost", x = Enum.TextXAlignment.Center, alpha = 1 })
	Theme.stroke(lost, C.Night, 1, 0.35, true)
	local wake = Theme.text(below, { name = "Wake", x = Enum.TextXAlignment.Center, color = C.BoneDim, face = Theme.Face.BodyItalic, alpha = 1 })

	local stone = Theme.group(group, { name = "Memorial", visible = false, z = 2 })
	local names = Theme.frame(stone, { name = "Names" })
	Carve.rule(stone, UDim2.fromScale(0.5, 0.52), UDim2.fromOffset(760, 1), C.IronLit, true)
	local cause = Theme.text(stone, { name = "Cause", x = Enum.TextXAlignment.Center, wrap = true, color = C.BoneDim })
	local last = Theme.text(stone, { name = "Last", x = Enum.TextXAlignment.Center, text = "The oar is still warm. Someone will pick it up.", color = C.BoneFaint, face = Theme.Face.BodyItalic })
	local turn = 0
	local held = false
	local small = false
	local release: (() -> ())? = nil
	local leave: Button.Button
	leave = Button.option(stone, "LetGo", "Let the name stand", function()
		if held then
			held = false
			leave.setEnabled(false)
			local fn = release
			release = nil
			if fn then
				fn()
			end
		end
	end)

	return {
		open = function(d: Data)
			turn += 1
			local token = turn
			local hard = d.mode == "Hardcore"
			held, release = hard, nil
			group.Visible = false
			stone.Visible = false
			black.BackgroundTransparency = 1
			lost.TextTransparency, wake.TextTransparency = 1, 1
			lost.Text = if hard then "" elseif d.toll > 0 then Theme.whole(d.toll) .. " toll lies where you fell" else "You carried nothing, and lost nothing"
			wake.Text = ""
			Theme.show(group, true, 0.4)
			Theme.tween(black, 2.6, { BackgroundTransparency = if hard then 0 else 0.35 }, Enum.EasingStyle.Sine)
			over.banner("Death", "You go under", if hard then 3 else math.max(2.5, d.seconds - 1.2))
			if not hard then
				Theme.tween(lost, 0.9, { TextTransparency = 0 }, nil, nil, 1.1)
				Theme.tween(wake, 0.9, { TextTransparency = 0 }, nil, nil, 1.6)
				task.spawn(function()
					for left = math.max(1, math.ceil(d.seconds)), 1, -1 do
						if token ~= turn then
							return
						end
						wake.Text = "The fire calls. " .. left
						task.wait(1)
					end
					if token == turn then
						wake.Text = "The fire calls."
						Theme.tween(black, 0.5, { BackgroundTransparency = 0 })
					end
				end)
				return
			end
			for _, child in names:GetChildren() do
				child:Destroy()
			end
			local h = if small then 74 else 120
			local runes = Runes.line(names, d.name, { height = h, thickness = h * 0.1, gap = 0.36, runes = true, taper = true })
			runes.root.AnchorPoint = Vector2.new(0.5, 1)
			runes.root.Position = UDim2.new(0.5, 0, 0.42, if small then -8 else -20)
			local latin = Runes.line(names, d.name, { height = h * 0.3, thickness = 3, gap = 0.7, color = C.BoneDim })
			latin.root.AnchorPoint = Vector2.new(0.5, 1)
			latin.root.Position = UDim2.new(0.5, 0, 0.52, if small then -22 else -38)
			cause.Text = (if d.level > 0 then "Level " .. d.level .. ".  " else "") .. (if d.cause ~= "" then "Taken by " .. d.cause .. "." else "")
			leave.setEnabled(false)
			task.delay(3.9, function()
				if token ~= turn then
					return
				end
				Theme.show(stone, true, 1.2)
				Runes.draw(runes, 1.8, 0.4)
				Runes.draw(latin, 1.2, 1.6)
				task.wait(2.6)
				if token == turn then
					leave.setEnabled(true)
					Focus.enter(leave.root)
				end
			end)
		end,
		close = function()
			turn += 1
			held, release = false, nil
			Theme.show(group, false, 0.8)
		end,
		holding = function()
			return held
		end,
		onRelease = function(fn: () -> ())
			release = fn
		end,
		layout = function(view: Theme.View)
			small = view.compact
			below.Position = UDim2.new(0.5, 0, 0.47, if small then 118 else 186)
			below.Size = UDim2.fromOffset(1000, 100)
			lost.TextSize = if small then 28 else 33
			lost.Size = UDim2.new(1, 0, 0, 44)
			wake.TextSize = if small then 24 else 27
			wake.Position = UDim2.fromOffset(0, 46)
			wake.Size = UDim2.new(1, 0, 0, 36)
			cause.TextSize = if small then 27 else 33
			cause.AnchorPoint = Vector2.new(0.5, 0)
			cause.Position = UDim2.new(0.5, 0, 0.52, if small then 18 else 34)
			cause.Size = UDim2.fromOffset(900, if small then 40 else 54)
			last.TextSize = if small then 24 else 27
			last.AnchorPoint = Vector2.new(0.5, 0)
			last.Position = UDim2.new(0.5, 0, 0.52, if small then 62 else 96)
			last.Size = UDim2.fromOffset(900, 40)
			leave.root.AnchorPoint = Vector2.new(0.5, 1)
			leave.root.Position = UDim2.new(0.5, 0, 0.9, 0)
			leave.resize(480, 58, if small then 32 else 38)
		end,
	}
end

return DeathScreen
