--!strict
-- How long words stay on screen. Pure: the tests and the scene director share it.
local Types = require(script.Parent.Parent.Types)

local Timing = {
	CharsPerSecond = 14.5,
	Breath = 1.1, -- silence at the end of every line, counted in its seconds
	Lead = 1.6, -- picture before the first line of a shot
	Gap = 0.35, -- between two lines, no text on screen
	Tail = 1.3, -- picture after the last line of a shot
	Card = 5.6, -- chapter card, as long as Ui/Overlay keeps it up
}

-- Characters, not bytes, so names with accents are timed right.
function Timing.length(text: string): number
	return utf8.len(text) or #text
end

function Timing.lineSeconds(text: string, hold: number?): number
	local s = Timing.length(text) / Timing.CharsPerSecond + Timing.Breath + (hold or 0)
	return math.floor(s * 10 + 0.5) / 10
end

function Timing.shotSeconds(shot: Types.SceneShot): number
	local s = Timing.Lead + Timing.Tail
	for i, l in shot.lines do
		s += l.seconds + (if i > 1 then Timing.Gap else 0)
	end
	return s
end

function Timing.sceneSeconds(scene: Types.Scene): number
	local s = if scene.title then Timing.Card else 0
	for _, shot in scene.shots do
		s += Timing.shotSeconds(shot)
	end
	return s
end

return Timing
