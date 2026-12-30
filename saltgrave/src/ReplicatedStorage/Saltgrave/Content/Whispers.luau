--!strict
-- Small lines near things. Each is said once.
export type Whisper = { id: string, speaker: string?, text: string }

local Whispers = {}

-- By FireId, when you come near it.
Whispers.Fires = {
	Landing = "A bowl of lamp oil on the step. The boy still fills it every night.",
	Netmakers = "Someone left bread on the sill here. It is frozen through, with one bite gone.",
	Shipgrave = "Nobody likes to burn a boat. So they bring them here.",
	AudsFarm = "Two cups by the bucket. She lives alone.",
	Kaldvik = "Thirty pairs of boots by the door, all greased. Nobody has worn them this winter.",
	Hollowness = "They have burned the benches here. You can see on the floor where people used to sit.",
	Ternholt = "Bread, on a rock where nothing grows.",
} :: { [string]: string }

-- By the start of an object's name, when you come near it. Each kind goes down its list in order.
Whispers.Things = {
	Runestone = {
		"Aslak. I cut that one myself. I had to do the last letter twice.",
		"The snow has filled the names. I clear one with my thumb.",
		"A mother paid for this stone in butter. It took her two summers.",
	},
	Wreck = {
		"A child's height is notched on this mast. Five notches.",
		"Grain in the planks, swollen and black. It is good barley, or it was.",
		"The rowing bench is worn smooth in two places.",
	},
	-- One of the upturned boats. The ferry itself is "Boat_Ferry" and stays silent.
	Boat_1 = {
		"Turned over for the winter. Nobody meant to be at sea now.",
	},
	EmptyShroud = {
		"Canvas, opened from the inside. Those are my knots.",
	},
	Beacon = {
		"Hollowness keeps this light. The hearth is swept, and the wood is gone.",
	},
	-- The outer shore.
	AudsGate = {
		"It hangs level. I had forgotten how long I took over the hinges.",
	},
	FieldWalls = {
		"She has cleared these stones by hand. Next year there will be as many again.",
	},
	SeedShed = {
		"Sacks tied with a good knot, and a tally on the post. He has counted them more than once.",
		"There is room in here for ten times this.",
	},
	OxByre = {
		"One stall has fresh straw and a lamp. The ox in it is favouring a leg.",
	},
	LyeTub = {
		"The water is still warm. There are more sheets in it than there are beds.",
	},
	Washing = {
		"Forty sheets on the line. Two of them have been folded and put by.",
	},
	DryingRack = {
		"Barley, wet once and dried slowly. The seal on the sack is Kaldvik's.",
		"They turn it every hour. Somebody has worn a path round the rack.",
	},
	StiltHouse = {
		"Bread on the sill, and no field anywhere you look.",
	},
	CanvasRack = {
		"Good sailcloth. Nineteen lengths have been cut off it.",
	},
	Nineteen = {
		"Nineteen places in the sand, side by side. Somebody has kept the snow off them.",
	},
	HallGate = {
		"The bar is on the inside. It has been let down in a hurry, and more than once.",
	},
} :: { [string]: { string } }

-- The same places, for a ferryman who is not Ylva and does not have her memories.
Whispers.ThingsLater = {
	EmptyShroud = {
		"Canvas, opened from the inside. Someone had tied good knots in it.",
	},
	Runestone = {
		"Aslak, it says. Whoever cut it did the last letter twice.",
	},
	AudsGate = {
		"It hangs level. Two people worked on it, and the second took more care.",
	},
} :: { [string]: { string } }

Whispers.FirstDead = "He walks like a man who has just got off a boat."
Whispers.FirstYield = "He put it down. I had forgotten that people can do that."
Whispers.FirstName = "They speak, going down. I will cut it on the stick."
Whispers.LowHealth = "My hands are shaking. They did that before, too. I just did not look."
Whispers.LowHealthLater = "My hands are shaking. I wait until they are mine again."

-- Said by the dead as they go down. The names are of people who waited for them.
Whispers.LastWords = {
	"Oddny. The roof, Oddny.",
	"Tell Ketla the money is under the salt.",
	"Runolf?",
	"Is it Thorsday? I said I would be home by Thorsday.",
	"Ingrith. I had a comb for you.",
	"Mother. I am wet through.",
	"Arnora will be up. She always waits up.",
	"Who has the other oar?",
	"Dagny. Dagny. Dagny.",
	"Bersi, let the dog in.",
	"I can smell bread.",
	"Somebody tell Alof.",
}
-- One in this many goes down with a word.
Whispers.LastWordsOdds = 3

return Whispers
