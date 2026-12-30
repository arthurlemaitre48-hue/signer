--!strict
-- Every fixed word the interface says, and the looking-up of names.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Saltgrave"):WaitForChild("Types"))

local Words = {}

-- By chapter. Only the fires of the open one can be walked to.
Words.FireOrder = {
	{ "Landing", "Netmakers", "Shipgrave" },
	{ "AudsFarm", "Kaldvik", "Hollowness", "Ternholt" },
} :: { { string } }

local FIRES: { [string]: string } = {
	Landing = "The Landing",
	Netmakers = "The Netmakers",
	Shipgrave = "The Shipgrave",
	AudsFarm = "Aud's Farm",
	Kaldvik = "Kaldvik",
	Hollowness = "Hollowness",
	Ternholt = "Ternholt",
}

Words.Fires = {
	Landing = "Where the boat was pulled up.",
	Netmakers = "Nets still on the frames. No one to mend them.",
	Shipgrave = "Old hulls, keel up, like roofs.",
	AudsFarm = "Four fields, more stone than field. The jetty is new.",
	Kaldvik = "Ship-sheds, and room on the benches.",
	Hollowness = "Up the valley, out of the wind. Smoke at all hours.",
	Ternholt = "A hall on bare rock. You smell the bread before you see it.",
} :: { [string]: string }

-- The fires of the chapter that lies open.
function Words.open(): { string }
	return Words.FireOrder[if workspace:GetAttribute("Chapter") == 2 then 2 else 1]
end

function Words.fire(id: string?): string
	if not id or id == "" then
		return "the shore"
	end
	for _, model in CollectionService:GetTagged("Shorefire") do
		if model:GetAttribute("FireId") == id then
			local title = model:GetAttribute("Title")
			if type(title) == "string" and title ~= "" then
				return title
			end
		end
	end
	return FIRES[id] or id
end

type StatWords = { rune: string, says: string }
Words.Stats = {
	Vigor = { rune = "u", says = "How much the body can lose. It has carried the drowned uphill." },
	Breath = { rune = "a", says = "How long before the arms fail. Rowers count it in strokes." },
	Might = { rune = "t", says = "How hard the blow lands. It never made anyone lighter." },
	Resolve = { rune = "z", says = "How firmly you stand, and how much a block will hold." },
} :: { [Types.StatName]: StatWords }

Words.Weapons = {
	Axe = "Nine winters in a jarl's hall. After that, firewood.",
	Oar = "Longer and slower. It brought a whole crew home, one winter late.",
} :: { [string]: string }

return Words
