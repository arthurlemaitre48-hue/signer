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
local Whispers = load("Content/Whispers")
local Strings = load("Content/Strings")

local MARKERS = {}
for _, n in { "Open_1A", "Open_1B", "Open_2A", "Open_2B", "Open_3A", "Open_3B", "Open_4A", "Open_4B", "BossCam_A", "BossCam_B",
	"End_1A", "End_1B", "End_2A", "End_2B", "Actor_Ylva", "Actor_YlvaEnd", "Actor_Hallvard", "Actor_Dead1", "Actor_Dead2", "Actor_Dead3", "Actor_Dead4" } do
	MARKERS[n] = true
end
local LONG_NAME = "Hergunna"

---------------------------------------------------------------- scenes
local LIMITS = { Opening = { 70, 90 }, OpeningLater = { 60, 90 }, BossIntro = { 11, 15.5 }, BossIntroLater = { 11, 15.5 }, Ending = { 35, 48 }, EndingLater = { 35, 48 } }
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
		check(table.find({ "Ylva", "Draugr", "Hallvard" }, cue.rig) ~= nil, "actor rig " .. cue.rig)
	end
end
for _, id in { "Opening", "BossIntro", "Ending" } do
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

---------------------------------------------------------------- whispers
for _, group in { Whispers.Things, Whispers.ThingsLater } do
	for kind, lines in group do
		for i, text in lines do
			table.insert(all, { kind .. i, text })
		end
	end
end
for _, id in { "Landing", "Netmakers", "Shipgrave" } do
	check(Whispers.Fires[id] ~= nil, "whisper for the fire " .. id)
	table.insert(all, { id, Whispers.Fires[id] })
end
for _, key in { "FirstDead", "FirstName", "LowHealth", "LowHealthLater" } do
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
for _, id in { "Opening", "BossIntro", "Ending" } do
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
