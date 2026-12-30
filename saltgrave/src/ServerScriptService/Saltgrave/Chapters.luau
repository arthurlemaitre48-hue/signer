--!strict
-- What belongs to which chapter. Pure data and small questions about it.
local Chapters = {}

export type Chapter = {
	folder: string, -- its name while it waits in ServerStorage.Worlds
	terrain: string, -- ModuleScript in ReplicatedStorage.Saltgrave
	spawn: string, -- marker where the ferry lands and where one wakes without a fire
	fires: { string }, -- the first one is nearest to the ferry
	arrival: { scene: string, flag: string }?, -- played on the first landing
}

Chapters.List = {
	{ folder = "Shore", terrain = "TerrainData", spawn = "Spawn", fires = { "Landing", "Netmakers", "Shipgrave" } },
	{
		folder = "Halls", terrain = "TerrainDataHalls", spawn = "Spawn2",
		fires = { "AudsFarm", "Kaldvik", "Hollowness", "Ternholt" },
		arrival = { scene = "Arrival2", flag = "arrival2" },
	},
} :: { Chapter }

export type Jarl = { flag: string, opens: string } -- opens: the hall whose gate a carried shame opens

Chapters.Jarls = {
	Asgrim = { flag = "asgrim", opens = "Hollowness" },
	Thyra = { flag = "thyra", opens = "Ternholt" },
	Orm = { flag = "orm", opens = "Kaldvik" },
} :: { [string]: Jarl }

Chapters.Halls = { "Kaldvik", "Hollowness", "Ternholt" }

type Flags = { [string]: boolean }

-- Unknown ids and "" belong to the first chapter: everyone can wake there.
function Chapters.ofFire(id: string): number
	for n, chapter in Chapters.List do
		if table.find(chapter.fires, id) then
			return n
		end
	end
	return 1
end

function Chapters.mayCross(flags: Flags): boolean
	return flags.hallvard == true and flags.ending == true
end

-- The fire to wake at after crossing: the one by the ferry if it burns, else the last one lit there.
-- nil: none was lit in that chapter.
function Chapters.homeFire(chapter: number, lit: { string }): string?
	local fires = Chapters.List[chapter].fires
	if table.find(lit, fires[1]) then
		return fires[1]
	end
	for i = #lit, 1, -1 do
		if table.find(fires, lit[i]) then
			return lit[i]
		end
	end
	return nil
end

function Chapters.allHeard(flags: Flags): boolean
	for _, jarl in Chapters.Jarls do
		if not flags[jarl.flag] then
			return false
		end
	end
	return true
end

-- Halls whose shortcut gate stands open, and whose road has two more guards.
function Chapters.openHalls(flags: Flags): { string }
	local out: { string } = {}
	for _, hall in Chapters.Halls do
		for _, jarl in Chapters.Jarls do
			if jarl.opens == hall and flags[`{jarl.flag}_carried`] then
				table.insert(out, hall)
			end
		end
	end
	return out
end

export type TalkEnd = "Heard" | "Again" | "Refused"

-- The id to play for a name, or nil when nobody of that name talks.
function Chapters.talkId(name: string, flags: Flags): string?
	local jarl = Chapters.Jarls[name]
	if not jarl and name ~= "Aud" then
		return nil
	end
	return if flags[string.lower(name)] then `{name}Again` else name
end

-- Is this choice on offer in the talk with this id? "AsgrimAgain" and Aud offer none.
function Chapters.offers(talkId: string, choice: string): boolean
	return Chapters.Jarls[talkId] ~= nil and (choice == "keep" or choice == "carry")
end

-- Writes what a finished talk changes. A choice is made once and stays made.
function Chapters.finishTalk(name: string, choice: string?, flags: Flags): TalkEnd
	local jarl = Chapters.Jarls[name]
	if not jarl and name ~= "Aud" then
		return "Refused"
	end
	local flag = string.lower(name)
	if flags[flag] then
		return if choice == nil then "Again" else "Refused"
	end
	if jarl then
		if choice == "keep" then
			flags[`{flag}_kept`] = true
		elseif choice == "carry" then
			flags[`{flag}_carried`] = true
		else
			return "Refused"
		end
	elseif choice ~= nil then
		return "Refused"
	end
	flags[flag] = true
	return "Heard"
end

-- Stored flags that contradict each other are settled the cautious way.
function Chapters.repair(flags: Flags)
	local function drop(key: string)
		(flags :: any)[key] = nil
	end
	for _, jarl in Chapters.Jarls do
		local kept, carried = `{jarl.flag}_kept`, `{jarl.flag}_carried`
		if flags[kept] and flags[carried] then
			drop(carried)
		end
		if flags[kept] or flags[carried] then
			flags[jarl.flag] = true
		else
			drop(jarl.flag) -- heard without an answer: ask again
		end
	end
	if flags.canvas then
		flags.redsocks = true
	else
		drop("redsocks")
		drop("ending2")
	end
end

return Chapters
