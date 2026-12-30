--!strict
-- Words shared by server messages and the screen.
local Strings = {}

-- Keys the server sends with the Toast event. "{value}" is the value that came with it.
Strings.Toasts = {
	FireLit = "{value}. The fire has taken.",
	TollFound = "You pick up what you dropped. {value} toll.",
	TollLost = "The older coins are gone. The tide had them.",
	WeaponFound = "You carry {value} now.",
	ColdWater = "The cold has you. Get out of the water.",
	NotSaving = "Nothing is being written down. What you do here ends when you leave.",
	FerryWaits = "The boat will not go yet. Not while there is someone at your back.",
	Yielded = "A debt let go. {value} toll.",
	GateOpens = "Your news got there first. The gate at {value} stands open.",
	JarlsHeard = "All three have been heard. Down on Orm's beach the canvas is off its pegs.",
	LevelUp = "You stand a little steadier.",
} :: { [string]: string }

-- What stands over a place when she walks into its grounds: the name, and a line below it.
Strings.Places = {
	AudsFarm = { title = "Aud's Farm", line = "Four stony fields and a good gate" },
	Kaldvik = { title = "Kaldvik", line = "Asgrim's hall" },
	Hollowness = { title = "Hollowness", line = "Thyra's hall" },
	Ternholt = { title = "Ternholt", line = "Orm's hall" },
} :: { [string]: { title: string, line: string } }

Strings.Bosses = {
	Hallvard = "Hallvard, First at the Oar",
	Canvas = "The One in Canvas",
} :: { [string]: string }

-- Beside the hand, when there is something it can do.
Strings.Prompts = {
	FerryOut = "Row to the outer shore",
	FerryBack = "Row back to the Landing",
	Asgrim = "Give Asgrim a hand",
	Thyra = "Sit down by Thyra",
	Orm = "Sit with Orm",
	Aud = "Speak to Aud",
	Again = "Speak to {value}",
} :: { [string]: string }

-- An unknown key still shows something readable: its value, or the key in plain words.
function Strings.toast(key: string, value: string?): string
	local text = Strings.Toasts[key]
	if not text then
		if value and value ~= "" then
			return value
		end
		return (string.gsub(key, "(%l)(%u)", "%1 %2"))
	end
	if string.find(text, "{value}", 1, true) then
		if not value or value == "" then
			-- Drop the sentence that needed it.
			local rest = string.gsub(text, "[^%.]*{value}[^%.]*%.?%s*", "")
			return if rest ~= "" then rest else key
		end
		local plain = value
		return (string.gsub(text, "{value}", function()
			return plain
		end))
	end
	return text
end

return Strings
