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
	LevelUp = "You stand a little steadier.",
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
