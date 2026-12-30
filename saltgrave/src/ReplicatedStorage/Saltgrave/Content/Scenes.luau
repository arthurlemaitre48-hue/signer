--!strict
-- Every scene, as data. `{name}` is the one who holds the oar now, `{fallen}` the one before.
-- A scene may have a "<id>Later" version for anyone who is not Ylva.
local Types = require(script.Parent.Parent.Types)
local Timing = require(script.Parent.Timing)

export type ActorCue = {
	rig: string, -- model in ReplicatedStorage.ActorRigs
	marker: string,
	pose: string, -- ActorPose
}

local FERRY = "{name}"

local function say(speaker: string?, text: string, hold: number?): Types.SceneLine
	return { speaker = speaker, text = text, seconds = Timing.lineSeconds(text, hold) }
end

local Scenes = {}

-- Both endings share the second half: the news, and who gets it first.
local function ending(id: string, farewell: { Types.SceneLine }): Types.Scene
	return {
		id = id,
		title = "Three Jarls",
		subtitle = "The next chapter, still to be told",
		skippable = true,
		shots = {
			{ from = "End_1A", to = "End_1B", fov = 40, fade = true, lines = farewell },
			{
				from = "End_2A", to = "End_2B", fov = 52, fade = true,
				lines = {
					say(FERRY, "In his coat was a grain order with three seals. Kaldvik, Hollowness, Ternholt."),
					say(FERRY, "By noon three riders had come. Each told me to ask the other two."),
					say(FERRY, "I let them wait. I went to the boy first.", 1),
				},
			},
		},
	}
end

local List: { [string]: Types.Scene } = {
	Opening = {
		id = "Opening",
		title = "The Rowing Dead",
		subtitle = "Chapter One",
		skippable = true,
		shots = {
			{
				from = "Open_1A", to = "Open_1B", fov = 55, fade = true,
				lines = {
					say(FERRY, "I row the dead out past the skerries. I say each name once, over the side."),
					say(FERRY, "They weigh very little. It is the empty boat, coming home, that is heavy."),
				},
			},
			{
				from = "Open_2A", to = "Open_2B", fov = 42,
				lines = {
					say(FERRY, "Before the ferry I held an axe for a jarl. I wanted the man who killed my brother."),
					say(FERRY, "In the sixth year Hallvard rowed me to him. Hroar was old. He was mending a gate.", 0.8),
					say(FERRY, "Hallvard waited in the boat. When it was over, I finished the gate.", 1.2),
				},
			},
			{
				from = "Open_3A", to = "Open_3B", fov = 48, fade = true,
				lines = {
					say(FERRY, "This autumn nineteen came to my boat already sewn in canvas. There were no names with them."),
					say(FERRY, "Whoever sent them paid double. I took the coin. I did not ask.", 0.8),
				},
			},
			{
				from = "Open_4A", to = "Open_4B", fov = 50, fade = true,
				lines = {
					say(FERRY, "Now it is midwinter, and before light I hear oars. A good crew. They are keeping the stroke."),
					say(FERRY, "Nobody living is out in this. I took the axe down from the wall, and went to meet the boats.", 0.8),
				},
			},
		},
	},

	OpeningLater = {
		id = "OpeningLater",
		title = "The Rowing Dead",
		subtitle = "Another at the oar",
		skippable = true,
		shots = {
			{
				from = "Open_1A", to = "Open_1B", fov = 55, fade = true,
				lines = {
					say(nil, "{fallen} went along the shore to meet the dead, and did not come back.", 0.6),
					say(nil, "For three days the ferry knocked against the landing. Everyone in the village could hear it."),
				},
			},
			{
				from = "Open_2A", to = "Open_2B", fov = 42,
				lines = {
					say(FERRY, "The ferry belongs to no family. It belongs to whoever picks up the oar."),
					say(FERRY, "I waited for someone else to do it. I think we all did.", 0.6),
				},
			},
			{
				from = "Open_3A", to = "Open_3B", fov = 48, fade = true,
				lines = {
					say(FERRY, "Under the bench was a stick with names cut in it. At the end there are nineteen marks and no names."),
					say(FERRY, "I have cut one more. {fallen}. I said it over the side, the way it is done.", 0.6),
				},
			},
			{
				from = "Open_4A", to = "Open_4B", fov = 50, fade = true,
				lines = {
					say(FERRY, "The oars are still coming. The axe was where it fell, with snow on it."),
					say(FERRY, "It is heavier than it looks.", 0.8),
				},
			},
		},
	},

	BossIntro = {
		id = "BossIntro",
		skippable = true,
		shots = {
			{
				from = "BossCam_A", to = "BossCam_B", fov = 45,
				lines = {
					say("Hallvard", "That axe. I rowed it to Hroar's gate once."),
					say(FERRY, "Put the oar down, Hallvard. You drowned."),
					say("Hallvard", "Then who has told my son?", 0.6),
				},
			},
		},
	},

	BossIntroLater = {
		id = "BossIntroLater",
		skippable = true,
		shots = {
			{
				from = "BossCam_A", to = "BossCam_B", fov = 45,
				lines = {
					say("Hallvard", "I know that axe. I do not know the hand."),
					say(FERRY, "You can stop rowing. You drowned."),
					say("Hallvard", "Then who has told my son?", 0.6),
				},
			},
		},
	},

	Ending = ending("Ending", {
		say("Hallvard", "At Hroar's gate I asked if it was done. You said no."),
		say(FERRY, "It never was. I only stopped.", 0.6),
		say("Hallvard", "My boy is Jostein. He is nine. He keeps the lamp."),
		say(FERRY, "I will tell him myself.", 0.6),
	}),

	EndingLater = ending("EndingLater", {
		say("Hallvard", "I rowed that axe to a gate once. I asked if it was done. She said no."),
		say(FERRY, "She is dead. It was still not done.", 0.6),
		say("Hallvard", "My boy is Jostein. He is nine. He keeps the lamp."),
		say(FERRY, "I will tell him myself.", 0.6),
	}),
}

Scenes.List = List

local OPENING: { ActorCue } = {
	{ rig = "Ylva", marker = "Actor_Ylva", pose = "Stand" },
	{ rig = "Draugr", marker = "Actor_Dead1", pose = "Row" },
	{ rig = "Draugr", marker = "Actor_Dead2", pose = "Row" },
	{ rig = "Draugr", marker = "Actor_Dead3", pose = "Row" },
	{ rig = "Draugr", marker = "Actor_Dead4", pose = "Row" },
}

Scenes.Cast = {
	Opening = OPENING,
	BossIntro = {
		{ rig = "Hallvard", marker = "Actor_Hallvard", pose = "Stand" },
	},
	Ending = {
		{ rig = "Ylva", marker = "Actor_YlvaEnd", pose = "Kneel" },
		{ rig = "Hallvard", marker = "Actor_Hallvard", pose = "LieDown" },
	},
} :: { [string]: { ActorCue } }

-- The version of a scene for this character, or nil for an unknown id.
function Scenes.get(id: string, generation: number): Types.Scene?
	if generation > 1 then
		local later = List[id .. "Later"]
		if later then
			return later
		end
	end
	return List[id]
end

function Scenes.fill(text: string, name: string, fallen: string): string
	-- Function replacement: a "%" in a name must stay a plain character.
	local out = string.gsub(text, "{%a+}", function(key: string): string
		return if key == "{name}" then name elseif key == "{fallen}" then fallen else key
	end)
	return out
end

-- Key a real recording is looked up under in AssetIds.
function Scenes.voiceKey(id: string, shot: number, line: number): string
	return string.format("voice/%s_%d_%d", id, shot, line)
end

return Scenes
