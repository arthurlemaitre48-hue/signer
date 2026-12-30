-- Story data checks. Run from the project root: lune run tests/test_story.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ROOT = "src/ReplicatedStorage/Saltgrave/"
local failed, passed = 0, 0
local function check(ok, what)
	if ok then
		passed += 1
	else
		failed += 1
		print("FAIL " .. what)
	end
end

-- Just enough of `script` for modules that only require their neighbours.
local cache = {}
local function load(path)
	if cache[path] == nil then
		local function node(p)
			return setmetatable({ path = p }, { __index = function(_, k)
				if k == "Parent" then
					return node(string.match(p, "^(.*)/[^/]*$") or "")
				end
				return node(if p == "" then k else p .. "/" .. k)
			end })
		end
		local source = fs.readFile(ROOT .. path .. ".luau")
		cache[path] = luau.load(source, {
			debugName = path,
			environment = {
				script = node(path),
				require = function(n)
					return load(n.path)
				end,
			},
		})()
	end
	return cache[path]
end

local Timing = load("Content/Timing")
local Scenes = load("Content/Scenes")
local Talks = load("Content/Talks")
local Whispers = load("Content/Whispers")
local Strings = load("Content/Strings")

local MARKERS = {}
for _, n in { "Open_1A", "Open_1B", "Open_2A", "Open_2B", "Open_3A", "Open_3B", "Open_4A", "Open_4B", "BossCam_A", "BossCam_B",
	"End_1A", "End_1B", "End_2A", "End_2B", "Actor_Ylva", "Actor_YlvaEnd", "Actor_Hallvard", "Actor_Dead1", "Actor_Dead2", "Actor_Dead3", "Actor_Dead4",
	"Row_1A", "Row_1B", "Row_2A", "Row_2B", "End2_1A", "End2_1B", "End2_2A", "End2_2B", "Actor_Canvas", "Actor_YlvaBoss", "Actor_Ylva2", "Talk_Aud" } do
	MARKERS[n] = true
end
local LONG_NAME = "Hergunna"

---------------------------------------------------------------- scenes
local LIMITS = { Opening = { 70, 90 }, OpeningLater = { 60, 90 }, BossIntro = { 11, 15.5 }, BossIntroLater = { 11, 15.5 }, Ending = { 35, 48 }, EndingLater = { 35, 48 },
	Arrival2 = { 30, 41 }, Arrival2Later = { 30, 41 }, CanvasIntro = { 12, 18 }, Ending2 = { 35, 48 }, Ending2Later = { 35, 48 } }
local all = {} -- every line a player can read
for id, scene in Scenes.List do
	check(scene.id == id, id .. ": id matches its key")
	check(scene.skippable, id .. ": can be skipped")
	for s, shot in scene.shots do
		check(MARKERS[shot.from] and MARKERS[shot.to], `{id} shot {s}: markers exist in the contract`)
		check(#shot.lines > 0, `{id} shot {s}: has lines`)
		for l, line in shot.lines do
			local text = Scenes.fill(line.text, LONG_NAME, LONG_NAME)
			local n = utf8.len(text)
			local where = `{id} {s}.{l}`
			table.insert(all, { where, text })
			-- Reading speed with the breath after the line taken off.
			local speed = n / (line.seconds - Timing.Breath)
			check(speed <= 17, `{where}: {speed} characters a second is too fast`)
			check(n / (line.seconds - Timing.Breath - 1.2) >= 12 or n < 45, `{where}: {speed} characters a second is too slow`)
			check(n <= 118, `{where}: {n} characters do not fit two lines on a phone`)
			check(n <= 300, `{where}: too long for text-to-speech`)
			check(not string.find(text, "[{}]"), where .. ": placeholder left over")
		end
	end
	local total = Timing.sceneSeconds(scene)
	local limit = LIMITS[id]
	check(limit ~= nil, id .. ": has a length limit in this test")
	if limit then
		check(total >= limit[1] and total <= limit[2], `{id}: {total} s, wanted {limit[1]} to {limit[2]}`)
	end
	print(string.format("  %-15s %5.1f s", id, total))
end
for id, cues in Scenes.Cast do
	check(Scenes.List[id] ~= nil, "cast for a real scene: " .. id)
	for _, cue in cues do
		check(MARKERS[cue.marker], "actor marker " .. cue.marker)
		check(table.find({ "Row", "Stand", "Kneel", "LieDown", "Offer" }, cue.pose) ~= nil, "actor pose " .. cue.pose)
		check(table.find({ "Ylva", "Draugr", "Hallvard", "Canvas", "Guard" }, cue.rig) ~= nil, "actor rig " .. cue.rig)
	end
end
for _, id in { "Opening", "BossIntro", "Ending", "Arrival2", "Ending2" } do
	check(Scenes.get(id, 1).id == id, id .. ": Ylva gets her own version")
	check(Scenes.get(id, 2).id == id .. "Later", id .. ": the next one gets the other")
	for _, shot in Scenes.get(id, 3).shots do
		for _, line in shot.lines do
			check(line.speaker ~= "Ylva" and not string.find(line.text, "Ylva"), id .. ": a later ferryman is not called Ylva")
		end
	end
end
check(Scenes.get("Nothing", 1) == nil, "unknown scene is nil")
check(Scenes.fill("{name}, {fallen}, {other}", "A%1", "B%") == "A%1, B%, {other}", "names with percent signs survive")
check(Scenes.List.Opening.title == "The Rowing Dead", "the opening ends on its chapter card")

---------------------------------------------------------------- talks
local TALK_LIMIT = 150 -- seconds the server waits
local JARLS = { "Asgrim", "Thyra", "Orm" }
local OPENS = { Asgrim = "Hollowness", Thyra = "Ternholt", Orm = "Kaldvik" }
local LONG = 0
-- Every mix of what may have been decided so far, for the first ferrywoman and a later one.
local WORLDS = {}
for bits = 0, 3 ^ 3 * 2 - 1 do
	local flags, n = {}, bits
	for _, name in JARLS do
		local way, key = n % 3, string.lower(name)
		n //= 3
		if way > 0 then
			flags[key] = true
			flags[key .. (if way == 1 then "_kept" else "_carried")] = true
		end
	end
	if n % 2 == 1 then
		flags.canvas, flags.redsocks = true, true
	end
	table.insert(WORLDS, flags)
end
local talkLines = {}
local function readTalkLine(where, line)
	local text = Scenes.fill(line.text, LONG_NAME, LONG_NAME)
	local n = utf8.len(text)
	check(n / (line.seconds - Timing.Breath) <= 17, where .. ": too fast to read")
	check(n <= 118, `{where}: {n} characters do not fit two lines on a phone`)
	check(line.seconds > 0 and line.seconds < 14, where .. ": ends")
	check(not string.find(text, "[{}]"), where .. ": placeholder left over")
	local key = Talks.voiceKey(line)
	check(key ~= nil, where .. ": has a voice key")
	if not talkLines[line] then
		talkLines[line] = true
		table.insert(all, { where, text })
	end
end
local usedKeys = {}
for _, name in Talks.Names do
	check(Talks.get(name, {}, 1) ~= nil and Talks.get(name .. "Again", {}, 1) ~= nil, name .. ": long and short talk exist")
	check(Talks.idFor(name, {}) == name and Talks.idFor(name, { [string.lower(name)] = true }) == name .. "Again", name .. ": heard once, then short")
	for _, id in { name, name .. "Again" } do
		local again = id ~= name
		for _, generation in { 1, 2 } do
			for w, flags in WORLDS do
				local talk = Talks.get(id, flags, generation)
				check(talk.id == id and talk.speaker == name and #talk.lines > 0, `{id} world {w}: someone speaks`)
				local total, spoke = 0, false
				for i, line in talk.lines do
					readTalkLine(`{id} {i}`, line)
					total += line.seconds + Timing.Gap
					spoke = spoke or line.speaker == name
					check(line.speaker == name or line.speaker == "{name}", id .. ": only the two of them speak")
					if generation > 1 then
						check(not string.find(line.text, "Ylva"), id .. ": a later ferryman is not called Ylva")
					end
				end
				check(spoke, id .. ": the host speaks")
				local longest = 0
				for choice, lines in talk.after do
					local s = 0
					for i, line in lines do
						readTalkLine(`{id} after {choice} {i}`, line)
						s += line.seconds + Timing.Gap
					end
					check(table.find(Talks.choices(id), choice) ~= nil, `{id}: an answer without a choice, {choice}`)
					longest = math.max(longest, s)
				end
				LONG = math.max(LONG, total + longest)
				check(total + longest <= TALK_LIMIT - 40, `{id}: {total + longest} s leaves too little time to decide`)
				check(not again or total <= 25, `{id}: a short talk is short, {total} s`)
				-- Every choice has a line, an honest note, and an answer.
				check(#talk.choices == #Talks.choices(id), id .. ": choices agree")
				for i, c in talk.choices do
					check(Talks.choices(id)[i] == c.id, id .. ": choice order")
					check(talk.after[c.id] ~= nil and #talk.after[c.id] > 0, `{id}: {c.id} is answered`)
					check(#c.text <= 44 and #c.note <= 78, `{id}: {c.id} fits the board`)
				end
			end
		end
	end
	check(#Talks.choices(name .. "Again") == 0, name .. ": nothing is decided twice")
end
for _, name in JARLS do
	local ids = Talks.choices(name)
	check(#ids == 2 and ids[1] == "keep" and ids[2] == "carry", name .. ": keep or carry")
	local talk = Talks.get(name, {}, 1)
	check(string.find(talk.choices[2].note, OPENS[name], 1, true) ~= nil and string.find(talk.choices[2].text, OPENS[name], 1, true) ~= nil, name .. ": the note names the gate that opens")
	for _, c in talk.choices do
		table.insert(all, { name .. " " .. c.id, c.text .. " " .. c.note })
		for _, praise in { "good", "right", "wrong", "honou?r", "brave", "kind", "better", "mercy" } do
			check(not string.find(string.lower(c.text .. " " .. c.note), "%f[%a]" .. praise .. "%f[%A]"), `{name}: {c.id} is not judged ("{praise}")`)
		end
	end
	local key = string.lower(name)
	local kept, carried = Talks.get(name .. "Again", { [key] = true, [key .. "_kept"] = true }, 1), Talks.get(name .. "Again", { [key] = true, [key .. "_carried"] = true }, 1)
	check(kept.lines[1].text ~= carried.lines[1].text, name .. ": notices what she chose")
end
check(#Talks.choices("Aud") == 0 and #Talks.choices("Nobody") == 0 and Talks.get("Nobody", {}, 1) == nil, "Aud asks nothing, nobody is nobody")
for line in talkLines do
	local key = Talks.voiceKey(line)
	check(not usedKeys[key], "one recording, one line: " .. key)
	usedKeys[key] = true
end
print(string.format("  longest talk    %5.1f s of %d", LONG, TALK_LIMIT))

---------------------------------------------------------------- the outer shore, as built
for id, place in Strings.Places do
	table.insert(all, { "Place " .. id, place.title .. ". " .. place.line })
end
for key, text in Strings.Prompts do
	table.insert(all, { "Prompt " .. key, text })
end
if fs.isFile("builder/halls.py") then
	local found = process.exec("python3", { "-c", [[
import sys
sys.path.insert(0, ".")
from builder import halls
def walk(i, inside=""):
    print(inside + "\t" + str(i.name))
    for c in i.children: walk(c, i.name if i.name in ("Markers", "Props", "Fires", "Lights") else inside)
walk(halls.build())
]] })
	check(found.ok, "builder/halls.py builds: " .. string.sub(found.stderr, -300))
	local have, props = {}, {}
	for folder, name in string.gmatch(found.stdout, "([^\t\n]*)\t([^\n]*)") do
		have[name] = true
		if folder == "Props" then
			props[name] = true
		end
	end
	local want = { "Spawn2", "Ferry", "BossSpawn", "BossArena", "BossGate", "BossCam_A", "BossCam_B", "Actor_Canvas", "Actor_YlvaBoss", "Actor_Ylva2" }
	for _, name in Talks.Names do
		table.insert(want, "Talk_" .. name)
		table.insert(want, "TalkCam_" .. name)
	end
	for _, hall in OPENS do
		for _, n in { "Gate_" .. hall, "HallGate_" .. hall, "Extra_" .. hall .. "_1", "Extra_" .. hall .. "_2" } do
			table.insert(want, n)
		end
	end
	for _, id in { "Arrival2", "Ending2" } do
		for _, shot in Scenes.List[id].shots do
			table.insert(want, shot.from)
			table.insert(want, shot.to)
		end
	end
	for id in Strings.Places do
		table.insert(want, id)
	end
	for _, name in want do
		check(have[name], "the outer shore has " .. name)
	end
	local silent = {}
	for kind in Whispers.Things do
		local seen = false
		for name in props do
			seen = seen or string.sub(name, 1, #kind) == kind
		end
		if not seen then
			table.insert(silent, kind)
		end
	end
	print("  whispers with nothing to stand by on the outer shore: " .. table.concat(silent, ", "))
else
	print("  builder/halls.py is not there yet: its markers were not checked")
end

---------------------------------------------------------------- whispers
for _, group in { Whispers.Things, Whispers.ThingsLater } do
	for kind, lines in group do
		for i, text in lines do
			table.insert(all, { kind .. i, text })
		end
	end
end
for _, id in { "Landing", "Netmakers", "Shipgrave", "AudsFarm", "Kaldvik", "Hollowness", "Ternholt" } do
	check(Whispers.Fires[id] ~= nil, "whisper for the fire " .. id)
	table.insert(all, { id, Whispers.Fires[id] })
end
for _, key in { "FirstDead", "FirstName", "FirstYield", "LowHealth", "LowHealthLater" } do
	table.insert(all, { key, Whispers[key] })
end
for i, text in Whispers.LastWords do
	table.insert(all, { "LastWords" .. i, text })
end

---------------------------------------------------------------- toasts
local seen = 0
for _, dir in { "src/ServerScriptService/Saltgrave", "src/StarterPlayerScripts/Saltgrave" } do
	local function walk(path)
		for _, name in fs.readDir(path) do
			local p = path .. "/" .. name
			if fs.isDir(p) then
				walk(p)
			else
				local source = fs.readFile(p)
				for key in string.gmatch(source, "[tT]oast%(%s*[%w_%.]*,?%s*\"(%w+)\"") do
					seen += 1
					check(Strings.Toasts[key] ~= nil, `toast "{key}" from {name} has words`)
				end
				for key in string.gmatch(source, "event%(\"Toast\"%):FireClient%([^,]+,%s*\"(%w+)\"") do
					seen += 1
					check(Strings.Toasts[key] ~= nil, `toast "{key}" from {name} has words`)
				end
			end
		end
	end
	walk(dir)
end
print("  " .. seen .. " toasts found in the code")
for key, text in Strings.Toasts do
	table.insert(all, { "Toast " .. key, text })
	for _, value in { "", "12" } do
		check(not string.find(Strings.toast(key, value), "%s$") and not string.find(Strings.toast(key, value), "{value}", 1, true), "toast is clean: " .. key)
	end
end
check(#Strings.toast("NoSuchKey", nil) > 0, "unknown toast falls back")
check(string.find(Strings.toast("TollFound", "40"), "40") ~= nil, "toast shows its value")

---------------------------------------------------------------- words
-- Names from Vinland Saga must not turn up here.
local FOREIGN = { "thorfinn", "askeladd", "thors", "thorkell", "canute", "einar", "arnheid", "gudrid", "leif", "ketil", "olmar", "thorgil", "garm", "hild", "floki", "vinland", "vagn", "halfdan", "sigurd", "bjorn", "gardar", "karli", "helga", "atli", "ragnar", "willibald", "jomsviking" }
local once = {}
for _, entry in all do
	local where, text = entry[1], entry[2]
	for word in string.gmatch(string.lower(text), "%a+") do
		check(table.find(FOREIGN, word) == nil, `{where}: "{word}" belongs to another story`)
	end
	check(not string.find(text, "  ") and not string.find(text, "—"), where .. ": plain punctuation")
end
for _, id in { "Opening", "BossIntro", "Ending", "Arrival2", "CanvasIntro", "Ending2" } do
	for _, shot in Scenes.List[id].shots do
		for _, line in shot.lines do
			check(not once[line.text], "said twice: " .. line.text)
			once[line.text] = true
		end
	end
end
for _, group in { Whispers.LastWords, Whispers.Fires } do
	for _, text in group do
		check(not once[text], "said twice: " .. text)
		once[text] = true
	end
end

print(`story: {passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
