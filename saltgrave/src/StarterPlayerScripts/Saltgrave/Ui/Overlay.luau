--!strict
-- Black, letterbox, chapter card, and the ring that fills while a scene is being skipped.
local Theme = require(script.Parent.Theme)
local Runes = require(script.Parent.Runes)

local C = Theme.Color
local Overlay = {}

local TICKS = 28

export type BannerKind = "Death" | "Fire" | "Victory"

export type Overlay = {
	fade: (toBlack: boolean, seconds: number) -> (),
	letterbox: (on: boolean) -> (),
	barred: () -> boolean,
	card: (title: string, subtitle: string) -> (),
	banner: (kind: BannerKind, words: string, seconds: number, under: string?) -> (),
	skip: (progress: number?) -> (),
	layout: (view: Theme.View) -> (),
}

function Overlay.new(under: Instance, over: Instance): Overlay
	local black = Theme.frame(under, { name = "Black", color = Color3.new(0, 0, 0), alpha = 1, visible = false })
	local barTop = Theme.frame(under, { name = "BarTop", color = Color3.new(0, 0, 0), size = UDim2.new(1, 0, 0.115, 0), pos = UDim2.fromScale(0, 0), anchor = Vector2.new(0, 1), z = 2 })
	local barLow = Theme.frame(under, { name = "BarLow", color = Color3.new(0, 0, 0), size = UDim2.new(1, 0, 0.115, 0), pos = UDim2.fromScale(0, 1), z = 2 })
	local on = false
	local fadeToken, cardToken = 0, 0
	local compact, ringOn = false, false

	local cardGroup = Theme.group(over, { name = "ChapterCard", size = UDim2.new(1, 0, 0, 420), pos = UDim2.fromScale(0.5, 0.45), anchor = Vector2.new(0.5, 0.5), visible = false })
	local shade = Theme.frame(cardGroup, { name = "Shade", color = C.Night, z = 0 })
	Theme.gradient(shade, nil, Theme.alphas({ { 0, 1 }, { 0.3, 0.45 }, { 0.7, 0.45 }, { 1, 1 } }), 90)

	-- A wide dark band, and letters that move slowly apart.
	local band = Theme.group(over, { name = "Banner", size = UDim2.new(1, 0, 0, 330), pos = UDim2.fromScale(0, 0.47), anchor = Vector2.new(0, 0.5), visible = false })
	local bandDark = Theme.frame(band, { name = "Band", color = Color3.new(0, 0, 0), z = 0 })
	Theme.gradient(bandDark, nil, Theme.alphas({ { 0, 1 }, { 0.24, 0.16 }, { 0.5, 0.06 }, { 0.76, 0.16 }, { 1, 1 } }), 90)
	local bandWarm = Theme.frame(band, { name = "Warm", size = UDim2.new(0.8, 0, 0.5, 0), pos = UDim2.fromScale(0.5, 0.5), anchor = Vector2.new(0.5, 0.5), color = C.Ember, z = 1 })
	Theme.gradient(bandWarm, nil, Theme.alphas({ { 0, 1 }, { 0.5, 0.86 }, { 1, 1 } }), 0)
	local bandSub = Theme.text(band, { name = "Below", x = Enum.TextXAlignment.Center, color = C.BoneDim, face = Theme.Face.BodyItalic, size = UDim2.new(1, 0, 0, 40), anchor = Vector2.new(0.5, 0), z = 3 })
	local bandToken = 0
	local bandLine: Runes.Line? = nil

	local ring = Theme.group(over, { name = "Skip", size = UDim2.fromOffset(300, 84), anchor = Vector2.new(1, 1), visible = false })
	local hub = Theme.frame(ring, { name = "Hub", size = UDim2.fromOffset(60, 60), pos = UDim2.new(1, -38, 0.5, 0), anchor = Vector2.new(0.5, 0.5) })
	local ticks: { Frame } = {}
	for i = 1, TICKS do
		local a = (i - 1) / TICKS * math.pi * 2 - math.pi / 2
		ticks[i] = Theme.frame(hub, {
			name = "Tick",
			color = C.BoneFaint,
			alpha = 0.5,
			size = UDim2.fromOffset(10, 3),
			pos = UDim2.new(0.5, math.cos(a) * 25, 0.5, math.sin(a) * 25),
			anchor = Vector2.new(0.5, 0.5),
			rot = math.deg(a),
		})
	end
	local oar = Runes.line(hub, "r", { height = 24, thickness = 4, runes = true })
	oar.root.AnchorPoint = Vector2.new(0.5, 0.5)
	oar.root.Position = UDim2.fromScale(0.5, 0.5)
	local hold = Theme.text(ring, { name = "Hold", text = "Hold to pass on", px = 22, x = Enum.TextXAlignment.Right, color = C.BoneDim, size = UDim2.new(1, -84, 1, 0), face = Theme.Face.BodyItalic })
	Theme.stroke(hold, C.Night, 2, 0.4, true)

	return {
		fade = function(toBlack: boolean, seconds: number)
			fadeToken += 1
			local token = fadeToken
			local s = math.max(0, if seconds == seconds then seconds else 0)
			if toBlack then
				black.Visible = true
			end
			if s < 0.02 then
				Theme.tween(black, 0, { BackgroundTransparency = if toBlack then 0 else 1 }) -- also stops a fade in progress
				black.BackgroundTransparency = if toBlack then 0 else 1
			else
				Theme.tween(black, s, { BackgroundTransparency = if toBlack then 0 else 1 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			end
			if not toBlack then
				task.delay(s + 0.05, function()
					if token == fadeToken then
						black.Visible = false
					end
				end)
			end
		end,
		letterbox = function(v: boolean)
			on = v
			Theme.tween(barTop, 0.8, { AnchorPoint = Vector2.new(0, if v then 0 else 1) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
			Theme.tween(barLow, 0.8, { AnchorPoint = Vector2.new(0, if v then 1 else 0) }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		end,
		barred = function()
			return on
		end,
		card = function(title: string, subtitle: string)
			cardToken += 1
			local token = cardToken
			for _, child in cardGroup:GetChildren() do
				if child ~= shade then
					child:Destroy()
				end
			end
			local size = if compact then 62 else 104
			local wide = if compact then 1000 else 1640
			local o: Runes.Options = { height = size, thickness = size * 0.1, gap = 0.26 }
			local w = Runes.measure(title, o)
			if w > wide then
				size *= wide / w
				o.height, o.thickness = size, size * 0.1
			end
			local middle = UDim2.fromScale(0.5, 0.46)
			local line = Runes.line(cardGroup, title, o)
			line.root.AnchorPoint = Vector2.new(0.5, 0.5)
			line.root.Position = middle
			local over_ = Theme.text(cardGroup, { name = "Sub", text = subtitle, px = if compact then 25 else 34, color = C.BoneDim, face = Theme.Face.BodyItalic, x = Enum.TextXAlignment.Center, size = UDim2.new(1, -80, 0, 50), pos = UDim2.new(0.5, 0, 0.46, size / 2 + (if compact then 30 else 48)), anchor = Vector2.new(0.5, 0), alpha = 1 })
			local staves = Runes.line(cardGroup, title, { height = if compact then 22 else 30, thickness = 3, gap = 0.5, runes = true, color = C.Ember, shade = C.EmberDeep })
			staves.root.AnchorPoint = Vector2.new(0.5, 1)
			staves.root.Position = UDim2.new(0.5, 0, 0.46, -size / 2 - (if compact then 32 else 52))
			Theme.show(cardGroup, true, 0.5)
			Runes.draw(line, 1.6, 0.2)
			Runes.draw(staves, 1.4, 1)
			Theme.tween(over_, 1, { TextTransparency = 0 }, Enum.EasingStyle.Sine, Enum.EasingDirection.Out, 1.5)
			task.delay(5.2, function()
				if token == cardToken then
					Theme.show(cardGroup, false, 1.1)
				end
			end)
		end,
		banner = function(kind: BannerKind, words: string, seconds: number, below: string?)
			bandToken += 1
			local token = bandToken
			if bandLine then
				Runes.clear(bandLine)
			end
			local lit, dark = C.Bone, C.BoneFaint
			if kind == "Death" then
				lit, dark = Color3.fromRGB(158, 52, 40), Color3.fromRGB(78, 22, 18)
			elseif kind == "Fire" then
				lit, dark = Color3.fromRGB(240, 164, 92), Color3.fromRGB(150, 70, 30)
			end
			bandWarm.BackgroundColor3 = if kind == "Victory" then C.FrostLit elseif kind == "Fire" then C.Ember else C.Blood
			local size = if compact then 66 else 104
			local line = Runes.line(band, words, { height = size, thickness = size * 0.085, gap = 0.34, color = lit, shade = dark, z = 3 })
			line.root.AnchorPoint = Vector2.new(0.5, 0.5)
			line.root.Position = UDim2.fromScale(0.5, 0.5)
			bandLine = line
			bandSub.Text = below or ""
			bandSub.TextSize = if compact then 24 else 28
			bandSub.Position = UDim2.new(0.5, 0, 0.5, size / 2 + (if compact then 12 else 22))
			Runes.spread(line, 0.16, seconds + 1)
			Theme.show(band, true, 0.9)
			task.delay(seconds, function()
				if token == bandToken then
					Theme.show(band, false, 1)
				end
			end)
		end,
		skip = function(progress: number?)
			if progress then
				local filled = math.floor(math.clamp(progress, 0, 1) * TICKS + 0.5)
				for i, t in ticks do
					t.BackgroundColor3 = if i <= filled then C.Ember else C.BoneFaint
					t.BackgroundTransparency = if i <= filled then 0 else 0.5
				end
			end
			local want = progress ~= nil
			if want ~= ringOn then
				ringOn = want
				Theme.show(ring, want, 0.3)
			end
		end,
		layout = function(view: Theme.View)
			compact = view.compact
			band.Size = UDim2.new(1, 0, 0, if compact then 220 else 330)
			ring.Position = UDim2.new(1, -(24 + view.right), 1, -(view.h * 0.0575 - 42 + view.bottom))
			if view.compact then
				ring.Position = UDim2.new(1, -(16 + view.right), 1, -math.max(0, view.h * 0.0575 - 42))
			end
		end,
	}
end

return Overlay
