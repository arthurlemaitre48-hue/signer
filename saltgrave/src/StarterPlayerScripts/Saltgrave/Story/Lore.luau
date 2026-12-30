--!strict
-- Small lines on the way. Each once, never in a fight, never over a scene.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Timing = require(ReplicatedStorage.Saltgrave.Content.Timing)
local Whispers = require(ReplicatedStorage.Saltgrave.Content.Whispers)
local Types = require(ReplicatedStorage.Saltgrave.Types)
local UiRoot = require(script.Parent.Parent.Ui.UiRoot)
local Voice = require(script.Parent.Voice)

local Lore = {}

local CLOSE = 38 -- a dead man nearer than this has probably seen you
local SIGHT = 65
local NEAR = 15
local QUIET = 14 -- seconds between two lines

type Spot = { kind: string, at: Vector3 }

local said: { [string]: boolean } = {}
local spots: { Spot } = {}
local spotsAt = -math.huge
local person = ""
local generation = 1
local nextAt = 0
local token = 0
local held = false
local isFree: () -> boolean = function()
	return false
end

local function show(speaker: string?, text: string, soon: boolean?)
	token += 1
	local mine = token
	local seconds = Timing.lineSeconds(text, 0.8)
	nextAt = os.clock() + seconds + (if soon then 0 else QUIET)
	UiRoot.subtitle(speaker, text)
	Voice.whisper(speaker or person, text)
	task.delay(seconds, function()
		if token == mine then
			UiRoot.subtitle(nil, nil)
		end
	end)
end

-- A scene takes the subtitle line over: forget ours.
function Lore.yield()
	token += 1
end

-- While somebody is talking to her there is nothing else to notice.
function Lore.hold(on: boolean)
	held = on
end

-- A new ferryman has not heard any of it.
function Lore.setPerson(character: Types.Character)
	generation = character.generation
	if character.name ~= person then
		person = character.name
		table.clear(said)
	end
end

local function once(id: string, text: string): boolean
	if said[id] then
		return false
	end
	said[id] = true
	show(nil, text)
	return true
end

-- Distance to the nearest of the dead still standing.
local function nearestDead(from: Vector3, except: Instance?): number
	local best = math.huge
	for _, m in CollectionService:GetTagged("Combatant") do
		if m ~= except and m:IsA("Model") and m:GetAttribute("Team") == "Dead" and m:GetAttribute("State") ~= "Dead" and m:GetAttribute("State") ~= "Yield" then
			local hp = m:GetAttribute("HP")
			if type(hp) ~= "number" or hp > 0 then
				best = math.min(best, (m:GetPivot().Position - from).Magnitude)
			end
		end
	end
	return best
end

local function findSpots()
	spotsAt = os.clock()
	table.clear(spots)
	local world = Workspace:FindFirstChild("World")
	if not world then
		return
	end
	for _, name in { "Props", "Markers" } do
		local folder = world:FindFirstChild(name)
		for _, d in if folder then folder:GetDescendants() else {} do
			if d:IsA("PVInstance") then
				for kind in Whispers.Things do
					if string.sub(d.Name, 1, #kind) == kind then
						table.insert(spots, { kind = kind, at = d:GetPivot().Position })
					end
				end
			end
		end
	end
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function lineFor(kind: string): (string?, string?)
	local lines = (if generation > 1 then Whispers.ThingsLater[kind] else nil) or Whispers.Things[kind]
	for i, text in lines do
		local id = kind .. i
		if not said[id] then
			return id, text
		end
	end
	return nil, nil
end

local lastAt: { [string]: Vector3 } = {}

local function look(character: Model)
	local here = character:GetPivot().Position
	local dead = nearestDead(here)
	if dead < CLOSE then
		return
	end
	if dead < SIGHT and Workspace:GetAttribute("Chapter") ~= 2 and once("FirstDead", Whispers.FirstDead) then
		return
	end
	local hp, max = character:GetAttribute("HP"), character:GetAttribute("MaxHP")
	if type(hp) == "number" and type(max) == "number" and hp > 0 and hp < max * 0.3 then
		if once("LowHealth", if generation > 1 then Whispers.LowHealthLater else Whispers.LowHealth) then
			return
		end
	end
	for _, fire in CollectionService:GetTagged("Shorefire") do
		local id = fire:GetAttribute("FireId")
		if fire:IsA("PVInstance") and type(id) == "string" then
			local text = Whispers.Fires[id]
			if text and flat(fire:GetPivot().Position, here) < NEAR and once("Fire" .. id, text) then
				return
			end
		end
	end
	if os.clock() - spotsAt > 20 then
		findSpots()
	end
	for _, spot in spots do
		if flat(spot.at, here) < NEAR then
			local id, text = lineFor(spot.kind)
			-- One stone, one line: standing still must not read out the whole list.
			local last = lastAt[spot.kind]
			if id and text and (not last or flat(last, spot.at) > NEAR * 2) then
				lastAt[spot.kind] = spot.at
				once(id, text)
				return
			end
		end
	end
end

local function lastWord(model: Model)
	local character = Players.LocalPlayer.Character
	if not isFree() or not character or math.random(Whispers.LastWordsOdds) ~= 1 then
		return
	end
	local here = character:GetPivot().Position
	if (model:GetPivot().Position - here).Magnitude > CLOSE or nearestDead(here, model) < CLOSE then
		return
	end
	local left: { number } = {}
	for i in Whispers.LastWords do
		if not said["Word" .. i] then
			table.insert(left, i)
		end
	end
	if #left == 0 then
		return
	end
	local i = left[math.random(#left)]
	said["Word" .. i] = true
	local title = model:GetAttribute("Title")
	show(if type(title) == "string" then title else nil, Whispers.LastWords[i], not said.FirstName)
	if not said.FirstName then
		local mine = token
		task.delay(Timing.lineSeconds(Whispers.LastWords[i], 1.6), function()
			local c = Players.LocalPlayer.Character
			if mine == token and isFree() and c and nearestDead(c:GetPivot().Position) >= CLOSE then
				once("FirstName", Whispers.FirstName)
			end
		end)
	end
end

local function watch(m: Instance)
	if not m:IsA("Model") then
		return
	end
	local done = false
	local function check()
		if not done and m:GetAttribute("State") == "Dead" then
			done = true
			if m:GetAttribute("Team") == "Dead" and m:GetAttribute("Enemy") ~= "Guard" and not m:GetAttribute("IsBoss") then
				lastWord(m)
			end
		end
	end
	m:GetAttributeChangedSignal("State"):Connect(function()
		check()
		if m:GetAttribute("State") == "Yield" and isFree() then
			task.delay(1.6, function()
				local c = Players.LocalPlayer.Character
				if isFree() and c and nearestDead(c:GetPivot().Position) >= CLOSE then
					once("FirstYield", Whispers.FirstYield)
				end
			end)
		end
	end)
end

-- `free` says whether the world has the player's attention: playing, and no scene.
function Lore.start(free: () -> boolean)
	isFree = function()
		return not held and free()
	end
	Workspace:GetAttributeChangedSignal("Chapter"):Connect(function()
		-- Other ground, other stones.
		table.clear(spots)
		table.clear(lastAt)
		spotsAt = -math.huge
	end)
	for _, m in CollectionService:GetTagged("Combatant") do
		watch(m)
	end
	CollectionService:GetInstanceAddedSignal("Combatant"):Connect(watch)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local character = Players.LocalPlayer.Character
			if character and os.clock() >= nextAt and isFree() then
				local ok, err = pcall(look, character)
				if not ok then
					warn("[Saltgrave] Lore: " .. tostring(err))
				end
			end
		end
	end)
end

return Lore
