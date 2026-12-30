--!strict
-- Pure profile logic: new people, repairs, migration, death. No Instances, no services.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Saltgrave.Config)
local Rules = require(ReplicatedStorage.Saltgrave.Rules)
local Types = require(ReplicatedStorage.Saltgrave.Types)
local Chapters = require(script.Parent.Chapters)

local Profiles = {}

export type LoadStatus = "Ok" | "Newer" | "Broken"

local FIRST_NAME = "Ylva"
local MAX_TOLL = 1e9
local MAX_LIST = 64
local FAR_HEAP = "dropped2" -- flag: the lost toll lies in the second chapter

-- Those who may pick up the oar after her.
Profiles.Names = {
	"Alvdis", "Asfrid", "Bersa", "Dagrun", "Eldrun", "Fastny", "Gautrun", "Geirrun",
	"Halldis", "Hergun", "Hravna", "Isgerd", "Jorlaug", "Ketilrun", "Kolfrid", "Ljotun",
	"Marrun", "Nordis", "Oddlaug", "Ranvei", "Saeun", "Steinvor", "Tordis", "Ulvrun",
	"Unnvor", "Vebjorg", "Vigdrun", "Ystrid",
}

Profiles.Settings = {
	Master = { 0, 1 }, Music = { 0, 1 }, Voice = { 0, 1 }, Effects = { 0, 1 },
	Shake = { 0, 1 }, Sensitivity = { 0.2, 3 }, Subtitles = { 0, 1 },
} :: { [string]: { number } }

local function finite(v: unknown): number?
	if type(v) == "number" and v == v and v > -math.huge and v < math.huge then
		return v
	end
	return nil
end

local function whole(v: unknown, low: number, high: number, default: number): number
	local n = finite(v)
	return if n then math.clamp(math.floor(n), low, high) else default
end

local function text(v: unknown, limit: number, default: string): string
	if type(v) == "string" and #v > 0 and #v <= limit and utf8.len(v) then
		return v
	end
	return default
end

local function dict(v: unknown): { [any]: unknown }
	return if type(v) == "table" then v :: { [any]: unknown } else {}
end

function Profiles.new(): Types.Profile
	return { version = Config.ProfileVersion, character = nil, fallen = {}, settings = {} }
end

function Profiles.newCharacter(name: string, generation: number): Types.Character
	return {
		name = name,
		generation = generation,
		stats = Rules.newStats(),
		toll = 0,
		weapon = "Axe",
		weapons = { Axe = 0 },
		drinks = Config.StartDrinks,
		fires = {},
		lastFire = "", -- empty: wakes at the Spawn marker
		flags = {},
		dropped = nil,
		playSeconds = 0,
	}
end

-- roll is in [0, 1). A name on the list of the fallen is not used again while it stands there.
function Profiles.nextName(fallen: { Types.Fallen }, roll: number): string
	local used: { [string]: boolean } = {}
	for _, f in fallen do
		used[f.name] = true
	end
	local free: { string } = {}
	for _, n in Profiles.Names do
		if not used[n] then
			table.insert(free, n)
		end
	end
	return free[math.clamp(math.floor(roll * #free) + 1, 1, #free)]
end

-- Makes sure somebody holds the oar. Returns true when a new person was made.
function Profiles.ensureCharacter(p: Types.Profile, roll: number): boolean
	if p.character then
		return false
	end
	local last = p.fallen[1]
	if last then
		p.character = Profiles.newCharacter(Profiles.nextName(p.fallen, roll), last.generation + 1)
	else
		p.character = Profiles.newCharacter(FIRST_NAME, 1)
	end
	return true
end

local function sanitiseCharacter(raw: unknown): Types.Character?
	if type(raw) ~= "table" then
		return nil
	end
	local r = dict(raw)
	local c = Profiles.newCharacter(text(r.name, 40, FIRST_NAME), whole(r.generation, 1, 1e6, 1))

	local stats = dict(r.stats)
	c.stats = {
		Vigor = whole(stats.Vigor, 1, Config.MaxStat, 1),
		Breath = whole(stats.Breath, 1, Config.MaxStat, 1),
		Might = whole(stats.Might, 1, Config.MaxStat, 1),
		Resolve = whole(stats.Resolve, 1, Config.MaxStat, 1),
	}
	c.toll = whole(r.toll, 0, MAX_TOLL, 0)
	c.drinks = whole(r.drinks, 1, 20, Config.StartDrinks)

	for id, level in dict(r.weapons) do
		if type(id) == "string" and Config.Weapons[id] and finite(level) then
			c.weapons[id] = whole(level, 0, Config.WeaponMaxLevel, 0)
		end
	end
	if type(r.weapon) == "string" and c.weapons[r.weapon] then
		c.weapon = r.weapon :: Types.WeaponId
	end

	local seen: { [string]: boolean } = {}
	for _, id in dict(r.fires) do
		if type(id) == "string" and #id > 0 and #id <= 40 and utf8.len(id) and not seen[id] and #c.fires < MAX_LIST then
			seen[id] = true
			table.insert(c.fires, id)
		end
	end
	if type(r.lastFire) == "string" and seen[r.lastFire] then
		c.lastFire = r.lastFire
	end

	local flags = 0
	for key, on in dict(r.flags) do
		if type(key) == "string" and #key <= 40 and utf8.len(key) and on == true and flags < 256 then
			flags += 1
			c.flags[key] = true
		end
	end
	Chapters.repair(c.flags)
	-- Nobody wakes across the water who could not take the ferry back.
	if Chapters.ofFire(c.lastFire) ~= 1 and not Chapters.mayCross(c.flags) then
		c.lastFire = Chapters.homeFire(1, c.fires) or ""
	end

	local d = dict(r.dropped)
	local x, y, z = finite(d.x), finite(d.y), finite(d.z)
	local toll = whole(d.toll, 0, MAX_TOLL, 0)
	if x and y and z and toll > 0 and math.max(math.abs(x), math.abs(y), math.abs(z)) < 1e4 then
		c.dropped = { toll = toll, x = x, y = y, z = z }
	else
		(c.flags :: any)[FAR_HEAP] = nil
	end
	c.playSeconds = math.clamp(finite(r.playSeconds) or 0, 0, 1e10)
	return c
end

-- Turns anything into a legal profile of the current version.
function Profiles.sanitise(raw: unknown): Types.Profile
	local r = dict(raw)
	local p = Profiles.new()
	p.character = sanitiseCharacter(r.character)
	-- Read in order; stop at the first hole, as ipairs would.
	if type(r.fallen) == "table" then
		for _, entry in ipairs(r.fallen :: { unknown }) do
			if #p.fallen >= Config.MaxFallen then
				break
			end
			if type(entry) == "table" then
				local f = dict(entry)
				table.insert(p.fallen, {
					name = text(f.name, 40, "Unnamed"),
					level = whole(f.level, 1, 1e6, 1),
					cause = text(f.cause, 80, "the sea"),
					generation = whole(f.generation, 1, 1e6, 1),
				})
			end
		end
	end
	for key, value in dict(r.settings) do
		if type(key) == "string" then
			Profiles.setSetting(p, key, value)
		end
	end
	return p
end

-- Step n turns a version n profile into version n + 1.
local migrations: { [number]: (old: { [any]: unknown }) -> () } = {
	-- Version 0 is anything written before versions were stored.
	[0] = function(_old) end,
}

-- "Newer" must never be written back over what is stored. "Broken" holds what could be saved.
function Profiles.migrate(raw: unknown): (Types.Profile, LoadStatus)
	if raw == nil then
		return Profiles.new(), "Ok"
	end
	if type(raw) ~= "table" then
		return Profiles.new(), "Broken"
	end
	local work = Profiles.copy(raw) :: { [any]: unknown }
	local version = if work.version == nil then 0 else finite(work.version)
	if not version or version < 0 or version ~= math.floor(version) then
		return Profiles.sanitise(work), "Broken"
	end
	if version > Config.ProfileVersion then
		return Profiles.sanitise(work), "Newer"
	end
	for v = version, Config.ProfileVersion - 1 do
		local step = migrations[v]
		if step then
			step(work)
		end
	end
	return Profiles.sanitise(work), "Ok"
end

function Profiles.validate(p: Types.Profile): boolean
	local function same(a: unknown, b: unknown): boolean
		if type(a) ~= "table" or type(b) ~= "table" then
			return a == b
		end
		for k, v in dict(a) do
			if not same(v, dict(b)[k]) then
				return false
			end
		end
		for k in dict(b) do
			if dict(a)[k] == nil then
				return false
			end
		end
		return true
	end
	return same(p, Profiles.sanitise(p))
end

function Profiles.setSetting(p: Types.Profile, key: string, value: unknown): boolean
	local range = Profiles.Settings[key]
	local n = finite(value)
	if not range or not n then
		return false
	end
	p.settings[key] = math.clamp(n, range[1], range[2])
	return true
end

function Profiles.addToll(c: Types.Character, amount: number)
	c.toll = math.clamp(c.toll + math.floor(amount), 0, MAX_TOLL)
end

function Profiles.hasFire(c: Types.Character, fireId: string): boolean
	return table.find(c.fires, fireId) ~= nil
end

-- Marks a fire as lit and as the place to wake. True when it was new.
function Profiles.lightFire(c: Types.Character, fireId: string): boolean
	c.lastFire = fireId
	if Profiles.hasFire(c, fireId) then
		return false
	end
	table.insert(c.fires, fireId)
	return true
end

function Profiles.raiseStat(c: Types.Character, stat: string): boolean
	local current: number? = nil
	for _, name in Rules.StatNames do
		if name == stat then
			current = (c.stats :: any)[name] :: number
		end
	end
	local cost = Rules.levelCost(Rules.level(c.stats))
	if not current or current >= Config.MaxStat or c.toll < cost then
		return false
	end
	c.toll -= cost;
	(c.stats :: any)[stat] = current + 1
	return true
end

function Profiles.upgradeWeapon(c: Types.Character, weapon: string): boolean
	local level = c.weapons[weapon]
	if not level or level >= Config.WeaponMaxLevel then
		return false
	end
	local cost = Rules.weaponCost(level)
	if c.toll < cost then
		return false
	end
	c.toll -= cost
	c.weapons[weapon] = level + 1
	return true
end

function Profiles.equipWeapon(c: Types.Character, weapon: string): boolean
	if not c.weapons[weapon] or not Config.Weapons[weapon] then
		return false
	end
	c.weapon = weapon :: Types.WeaponId
	return true
end

export type Death = { name: string, toll: number, forever: boolean }

-- Everything a death changes, in one step without yielding. After this returns the outcome is
-- decided, whether or not the player is still here.
function Profiles.die(p: Types.Profile, mode: Types.Mode, cause: string, where: { x: number, y: number, z: number }, chapter: number?): Death?
	local c = p.character
	if not c then
		return nil
	end
	local result: Death = { name = c.name, toll = c.toll, forever = mode == "Hardcore" }
	if mode == "Hardcore" then
		table.insert(p.fallen, 1, {
			name = c.name,
			level = Rules.level(c.stats),
			cause = text(cause, 80, "the sea"),
			generation = c.generation,
		})
		while #p.fallen > Config.MaxFallen do
			table.remove(p.fallen)
		end
		p.character = nil
	else
		-- Only one heap of toll waits for you. An older one is lost, even if you carried nothing.
		c.dropped = if c.toll > 0 then { toll = c.toll, x = where.x, y = where.y, z = where.z } else nil;
		(c.flags :: any)[FAR_HEAP] = if c.dropped and chapter == 2 then true else nil
		c.toll = 0
	end
	return result
end

function Profiles.collectDropped(c: Types.Character): number
	local d = c.dropped
	if not d then
		return 0
	end
	c.dropped = nil;
	(c.flags :: any)[FAR_HEAP] = nil
	Profiles.addToll(c, d.toll)
	return d.toll
end

-- The chapter the lost toll lies in.
function Profiles.heapChapter(c: Types.Character): number
	return if c.flags[FAR_HEAP] then 2 else 1
end

-- They are across: wake there from now on, if a fire of theirs burns there.
function Profiles.cross(c: Types.Character, chapter: number)
	local fire = Chapters.homeFire(chapter, c.fires)
	if fire then
		c.lastFire = fire
	elseif chapter == 1 then
		c.lastFire = ""
	end
end

function Profiles.view(p: Types.Profile, mode: Types.Mode?, saving: boolean): Types.ProfileView
	local level = if p.character then Rules.level(p.character.stats) else 1
	return {
		character = p.character,
		fallen = p.fallen,
		settings = p.settings,
		level = level,
		nextCost = Rules.levelCost(level),
		mode = mode,
		saving = saving,
	}
end

function Profiles.copy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local out = {}
	for k, v in value do
		out[k] = Profiles.copy(v)
	end
	return out
end

return Profiles
