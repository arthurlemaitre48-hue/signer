--!strict
-- What the jarls and Aud say, as data. `{name}` is the one who holds the oar.
-- Ids: Asgrim, Thyra, Orm, Aud, and "<Name>Again" once a talk was heard. Choices: keep, carry.
-- Flags read here: asgrim, thyra, orm, aud, <jarl>_kept, <jarl>_carried, canvas.
local Types = require(script.Parent.Parent.Types)
local Timing = require(script.Parent.Timing)

export type Flags = { [string]: boolean }
type When = (flags: Flags, later: boolean) -> boolean
type Entry = { line: Types.SceneLine, when: When? }
type Sheet = { speaker: string, lines: { Entry }, choices: { Types.TalkChoice }, after: { [string]: { Types.SceneLine } } }

local FERRY = "{name}"

local Talks = {}

local function line(speaker: string, text: string, hold: number?): Types.SceneLine
	return { speaker = speaker, text = text, seconds = Timing.lineSeconds(text, hold) }
end

local function say(speaker: string, text: string, hold: number?, when: When?): Entry
	return { line = line(speaker, text, hold), when = when }
end

local function flag(name: string): When
	return function(flags)
		return flags[name] == true
	end
end

-- For the first ferrywoman, and for everyone after her.
local function first(_flags: Flags, later: boolean): boolean
	return not later
end
local function later(_flags: Flags, isLater: boolean): boolean
	return isLater
end

-- The same two ways out of every hall. The notes say what follows and nothing about what is right.
local function choices(keep: string, carry: string, nextHall: string): { Types.TalkChoice }
	return {
		{ id = "keep", text = keep, note = "No gate opens. The way round stays, past the dead." },
		{ id = "carry", text = carry, note = `The gate at {nextHall} opens. Two more shields stand on that road.` },
	}
end

local SHEETS: { [string]: Sheet } = {
	-- Turf for a dead man's roof.
	Asgrim = {
		speaker = "Asgrim",
		lines = {
			say("Asgrim", "Take that end. Grass side down, or the wind has it off by morning."),
			say(FERRY, "Whose roof is it?"),
			say("Asgrim", "Hallvard's. It has leaked since the first snow. I go up after dark, so nobody has to ask why it is me."),
			say("Asgrim", "Last night I could not get down again. The boy came out and held the ladder. He did not say a word."),
			say(FERRY, "He knows. I told him.", 1),
			say("Asgrim", "Ah. Then he was being kind.", 0.8),
			say("Asgrim", "My men wanted the ships out this morning, over Orm's nineteen. I told them the ropes were frozen.", 0.4, flag("orm_carried")),
			say("Asgrim", "Ask Orm where the ship went. He has no fields, and there is barley drying on every floor in Ternholt."),
			say(FERRY, "What do the other houses think?"),
			say("Asgrim", "That the Heron is wintering in the south. It only had to hold until the ground was soft."),
			say("Asgrim", "I have the seed measured out for spring. I keep measuring it for thirty-two more than there are.", 1),
		},
		choices = choices("That is yours to tell them.", "Hollowness should hear this.", "Hollowness"),
		after = {
			keep = {
				line("Asgrim", "Yes. After the ox is seen to. She is lame on the near side.", 0.4),
			},
			carry = {
				line("Asgrim", "Then take the valley road. They will have their shields out by the time it gets there."),
			},
		},
	},

	AsgrimAgain = {
		speaker = "Asgrim",
		lines = {
			say("Asgrim", "I went to two doors yesterday. At the second I talked about the ox.", 0.4, flag("asgrim_kept")),
			say("Asgrim", "They come to me now and ask. It is quicker than going round. I would not call it easier.", 0.4, flag("asgrim_carried")),
			say("Asgrim", "Orm had nineteen of mine on his beach, and he wrote down their socks. I do not know what to do with that.", 0.4, flag("orm_carried")),
			say("Asgrim", "The roof is holding. Mind the ladder as you go."),
		},
		choices = {},
		after = {},
	},

	-- A child's hair, and a number.
	Thyra = {
		speaker = "Thyra",
		lines = {
			say("Thyra", "Have you a hand free? Pour, then. Slowly. Mine are split from the lye, and it stings her."),
			say(FERRY, "What is she called?"),
			say("Thyra", "Alof. Her father is on the Heron. She asks whether he is in yet, and then she forgets she asked.", 0.6),
			say("Thyra", "So Asgrim knew at the first frost. In the second he sent to me, about seed.", 0.6, flag("asgrim_carried")),
			say("Thyra", "He named the day they sailed. Three weeks late. That man knows every date there is, and he named it."),
			say(FERRY, "The light on the headland was out.", 0.6),
			say("Thyra", "Tip the bowl. Mind her ear. There.", 0.6),
			say("Thyra", "Thirty-eight.", 1),
			say(FERRY, "I did not ask."),
			say("Thyra", "Forty lay in here that night, and we had burned the benches. The beacon wood was dry. Thirty-eight got up again."),
			say("Thyra", "I was at the door when I heard the hull go.", 0.8),
			say("Thyra", "How many can you get in a ship?", 1.4),
		},
		choices = choices("I will leave that with you.", "Ternholt should hear this.", "Ternholt"),
		after = {
			keep = {
				line("Thyra", "Set the bowl down softly, then. She wakes if it touches the stone.", 0.4),
			},
			carry = {
				line("Thyra", "If you are going to say it, say both numbers.", 0.8),
			},
		},
	},

	ThyraAgain = {
		speaker = "Thyra",
		lines = {
			say("Thyra", "Her fever broke. She asked for bread, and then whether the boats were in.", 0.6, flag("thyra_kept")),
			say("Thyra", "Someone has left wood at the foot of the headland. No name with it. I have not carried it up yet.", 0.4, flag("thyra_carried")),
			say("Thyra", "Asgrim sent an ox-load of peat. It had no message with it. He is not good at messages.", 0.4, flag("asgrim_carried")),
			say("Thyra", "Go quietly past the beds."),
		},
		choices = {},
		after = {},
	},

	-- Nineteen men, by what there was to see.
	Orm = {
		speaker = "Orm",
		lines = {
			say("Orm", "Sit, there is bread. The children say it tastes of the sea. I tell them, what would you know, you get sick in a tub."),
			say(FERRY, "You have no fields."),
			say("Orm", "We have a rock, and a very fine view of other people's barley."),
			say("Orm", "Ask Hollowness why a ship should end up on my beach. It is their light. That night there was none."),
			say("Orm", "Now I hear she burned it under the sick. I would have put the door on as well. Do not tell her I said so.", 0.4, flag("thyra_carried")),
			say(FERRY, "Nineteen came to my boat in canvas. Someone paid double.", 0.4, first),
			say("Orm", "And you did not ask.", nil, first),
			say(FERRY, "No.", 1, first),
			say(FERRY, "Nineteen were sent to the ferry in canvas. Someone paid double.", 0.4, later),
			say("Orm", "And she did not ask.", nil, later),
			say(FERRY, "No. She cut nineteen marks and left the space beside them.", 0.6, later),
			say("Orm", "I had no names. So I wrote down what there was. Here. Tall. Broken thumb, set well."),
			say("Orm", "Red socks, darned by someone patient.", 1),
			say(FERRY, "Slower. I am cutting them into mine."),
			say("Orm", "I can do all nineteen without the stick. I do, most nights. Do you think that counts?", 1.2),
		},
		choices = choices("Say it to the ones who are waiting.", "Kaldvik should hear this.", "Kaldvik"),
		after = {
			keep = {
				line("Orm", "Yes. I shall need a better joke to go in with.", 0.6),
			},
			carry = {
				line("Orm", "He will ask how much grain there was. Everyone will ask that first.", 0.6),
			},
		},
	},

	OrmAgain = {
		speaker = "Orm",
		lines = {
			say(FERRY, "The one with the red socks is over the side.", 0.4, flag("canvas")),
			say("Orm", "Good. No. What is the word I want. Somebody still has the other wool.", 0.8, flag("canvas")),
			say("Orm", "I started a letter to Kaldvik. So far it says, good health to your cattle.", 0.4, flag("orm_kept")),
			say("Orm", "Kaldvik has sent a man to look at our floors. I gave him a loaf. He ate it, and then he looked ill.", 0.4, flag("orm_carried")),
			say("Orm", "Take some bread for the boat."),
		},
		choices = {},
		after = {},
	},

	-- The gate. She knows who finished it.
	Aud = {
		speaker = "Aud",
		lines = {
			say("Aud", "There is water in the bucket. You will have to break it."),
			say(FERRY, "Your gate hangs well.", 0.6, first),
			say("Aud", "It does. My father had it half done. Somebody finished it.", 1.2, first),
			say("Aud", "I know that axe. I was behind the woodpile. She finished this gate, afterwards.", 0.8, later),
			say(FERRY, "She is dead.", 0.6, later),
			say("Aud", "Hallvard came every autumn with silver. From the hall, he said. I asked at the hall once. They were very surprised."),
			say(FERRY, "He never told me.", 0.8, first),
			say(FERRY, "He was paying it himself.", 0.6, later),
			say("Aud", "He is late this year. Who will be bringing it now?", 0.8),
			say(FERRY, "Nobody. He drowned."),
			say("Aud", "Then I am sorry. He always wiped his feet.", 0.8),
			say("Aud", "He said there was a thing you ought to be asked, and he had not found the day for it.", 0.4, first),
			say("Aud", "He said there was a thing she ought to be asked. I suppose it is only mine now.", 0.4, later),
			say(FERRY, "What thing?", nil, first),
			say("Aud", "It has kept this long. Shut the gate after you. You have to lift it a little.", 0.4),
			say(FERRY, "I know.", 1.2, first),
			say(FERRY, "I will remember.", 0.8, later),
		},
		choices = {},
		after = {},
	},

	AudAgain = {
		speaker = "Aud",
		lines = {
			say("Aud", "Shields on the valley road again. They walk straight over the winter rye.", 0.4, function(flags)
				return flags.asgrim_carried == true or flags.thyra_carried == true or flags.orm_carried == true
			end),
			say("Aud", "It has been quiet. Quiet is when I get the posts done.", 0.4, function(flags)
				return not (flags.asgrim_carried or flags.thyra_carried or flags.orm_carried)
			end),
			say("Aud", "There is water, if you want it."),
		},
		choices = {},
		after = {},
	},
}

-- Every line keeps one recording key, whatever was left out before it.
local keys: { [Types.SceneLine]: string } = {}
for id, sheet in SHEETS do
	for i, entry in sheet.lines do
		keys[entry.line] = `voice/Talk_{id}_{i}`
	end
	for choice, lines in sheet.after do
		for i, l in lines do
			keys[l] = `voice/Talk_{id}_{choice}_{i}`
		end
	end
end

Talks.Names = { "Asgrim", "Thyra", "Orm", "Aud" }

-- The talk as this character hears it, or nil for an unknown id.
function Talks.get(id: string, flags: Flags, generation: number): Types.Talk?
	local sheet = SHEETS[id]
	if not sheet then
		return nil
	end
	local lines: { Types.SceneLine } = {}
	for _, entry in sheet.lines do
		if not entry.when or entry.when(flags, generation > 1) then
			table.insert(lines, entry.line)
		end
	end
	return { id = id, speaker = sheet.speaker, lines = lines, choices = sheet.choices, after = sheet.after }
end

-- The choice ids that belong to a talk. Empty when there is nothing to decide.
function Talks.choices(id: string): { string }
	local out: { string } = {}
	local sheet = SHEETS[id]
	for _, c in if sheet then sheet.choices else {} do
		table.insert(out, c.id)
	end
	return out
end

-- Which version to open for a person: the long one until its flag is set.
function Talks.idFor(name: string, flags: Flags): string
	return if flags[string.lower(name)] then name .. "Again" else name
end

-- Key a real recording is looked up under in AssetIds.
function Talks.voiceKey(l: Types.SceneLine): string?
	return keys[l]
end

return Talks
