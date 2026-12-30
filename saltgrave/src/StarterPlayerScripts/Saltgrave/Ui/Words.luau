--!strict
-- Every fixed word the interface says, and the looking-up of names.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Saltgrave"):WaitForChild("Types"))

local Words = {}

Words.FireOrder = { "Landing", "Netmakers", "Shipgrave" }

local FIRES: { [string]: string } = {
	Landing = "The Landing",
	Netmakers = "The Netmakers",
	Shipgrave = "The Shipgrave",
}

Words.Fires = {
	Landing = "Where the boat was pulled up.",
	Netmakers = "Nets still on the frames. No one to mend them.",
	Shipgrave = "Old hulls, keel up, like roofs.",
} :: { [string]: string }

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
	Vigor = { rune = "u", says = "How much the body can lose. Hers has carried the drowned uphill." },
	Breath = { rune = "a", says = "How long before the arms fail. Rowers count it in strokes." },
	Might = { rune = "t", says = "How hard the blow lands. It never made anyone lighter." },
	Resolve = { rune = "z", says = "How firmly you stand, and how much a block will hold." },
} :: { [Types.StatName]: StatWords }

Words.Weapons = {
	Axe = "Given by a jarl, with thanks. She kept it for firewood, and for nothing else.",
	Oar = "Longer and slower. It brought a whole crew home, eleven years late.",
} :: { [string]: string }

-- Toast keys sent by the server. "%s" is the value.
Words.Toasts = {
	FireLit = "%s burns again",
	Rested = "Warm, for a while",
	Toll = "%s toll",
	TollRecovered = "You took back %s toll",
	TollLost = "The sea kept %s toll",
	TollDropped = "%s toll lies where you fell",
	LevelUp = "Level %s",
	StatRaised = "%s grows",
	WeaponGained = "You carry %s now",
	WeaponUpgraded = "%s holds a better edge",
	Saved = "Kept",
	SaveFailed = "The sea kept no record this time",
	NoSaving = "Nothing is being saved here",
	NotEnoughToll = "Not enough toll",
	DrinksEmpty = "The horn is empty",
	NewCharacter = "%s takes up the oar",
} :: { [string]: string }

function Words.toast(key: string, value: string?): string
	local form = Words.Toasts[key]
	local v = value or ""
	if v == "Oar" then
		v = "Hallvard's Oar"
	elseif v == "Axe" then
		v = "the Bearded Axe"
	elseif FIRES[v] then
		v = Words.fire(v)
	end
	if form then
		local cleaned = string.gsub(v, "%%", "%%%%")
		local said = string.gsub(form, "%%s", cleaned)
		return (string.gsub(said, "^%s+", ""))
	end
	-- An unknown key is most likely a sentence already.
	if string.find(key, " ") then
		return if v ~= "" then key .. " " .. v else key
	end
	local spaced = string.gsub(key, "(%l)(%u)", "%1 %2")
	return if v ~= "" then spaced .. ": " .. v else spaced
end

return Words
