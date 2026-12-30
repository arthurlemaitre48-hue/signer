local loader = require("./loader")
local s = loader.suite("profiles")
local w = loader.new()
local P = w.require("ServerScriptService/Saltgrave/Profiles")
local Config = w.require("ReplicatedStorage/Saltgrave/Config")
local Rules = w.require("ReplicatedStorage/Saltgrave/Rules")
local nan = 0 / 0
local HERE = { x = 1, y = 2, z = 3 }

s.test("first is Ylva, and a new profile is valid", function()
	local p = P.new()
	assert(P.validate(p))
	assert(P.ensureCharacter(p, 0.5))
	assert(not P.ensureCharacter(p, 0.5))
	s.equal(p.character.name, "Ylva")
	s.equal(p.character.generation, 1)
	assert(P.validate(p))
end)
s.test("garbage in any place gives a legal profile", function()
	local junk = { nan, math.huge, -math.huge, -5, 1.5, 1e300, "", "x", string.rep("a", 500), "\255\254", true, false, {}, { 1, 2 }, { a = { b = {} } } }
	local rng = Random and Random.new(7)
	local seed = 11
	local function roll(n)
		seed = (seed * 48271) % 2147483647
		return seed % n + 1
	end
	local _ = rng
	for _, j in junk do
		assert(P.validate((P.migrate(j))))
		assert(P.validate((P.migrate({ version = j, character = j, fallen = j, settings = j }))))
	end
	for _ = 1, 4000 do
		local good = P.new()
		P.ensureCharacter(good, 0)
		good.character.dropped = { toll = 5, x = 1, y = 1, z = 1 }
		good.character.fires = { "Landing" }
		good.fallen = { { name = "A", level = 3, cause = "the sea", generation = 1 } }
		good.settings = { Master = 1 }
		local at, key = good, nil
		for _ = 1, roll(4) do
			local keys = {}
			for k in at do
				table.insert(keys, k)
			end
			if #keys == 0 then
				break
			end
			table.sort(keys, function(a, b)
				return tostring(a) < tostring(b)
			end)
			key = keys[roll(#keys)]
			if type(at[key]) ~= "table" or roll(3) == 1 then
				break
			end
			at = at[key]
		end
		if key ~= nil then
			at[key] = junk[roll(#junk)]
			at[junk[2 + roll(#junk - 2)]] = junk[roll(#junk)]
		end
		local out = P.migrate(good)
		assert(P.validate(out), "not valid after repair")
	end
end)
s.test("good values survive the round trip", function()
	local p = P.new()
	P.ensureCharacter(p, 0)
	local c = p.character
	c.toll, c.stats.Might, c.weapons.Oar, c.weapon, c.flags.hallvard = 321, 7, 2, "Oar", true
	P.lightFire(c, "Landing")
	P.lightFire(c, "Netmakers")
	c.playSeconds = 12.25
	P.setSetting(p, "Sensitivity", 9)
	s.equal(p.settings.Sensitivity, 3)
	assert(not P.setSetting(p, "Nope", 1) and not P.setSetting(p, "Master", nan))
	local out, status = P.migrate(P.copy(p))
	s.equal(status, "Ok")
	s.equal(out.character.toll, 321)
	s.equal(out.character.weapon, "Oar")
	s.equal(out.character.weapons.Oar, 2)
	s.equal(out.character.lastFire, "Netmakers")
	s.equal(#out.character.fires, 2)
	assert(out.character.flags.hallvard and out.character.playSeconds == 12.25)
end)
s.test("versions: old is migrated, newer and broken are told apart", function()
	local _, a = P.migrate({ settings = { Master = 0.5 } })
	local _, b = P.migrate({ version = Config.ProfileVersion + 1 })
	local _, c = P.migrate("text")
	local _, d = P.migrate(nil)
	s.equal(a, "Ok") s.equal(b, "Newer") s.equal(c, "Broken") s.equal(d, "Ok")
end)
s.test("Normal death drops everything; a second death loses the first heap", function()
	local p = P.new()
	P.ensureCharacter(p, 0)
	P.addToll(p.character, 100)
	local d = P.die(p, "Normal", "Rower", HERE)
	s.equal(d.toll, 100) s.equal(d.forever, false)
	s.equal(p.character.toll, 0) s.equal(p.character.dropped.toll, 100)
	P.addToll(p.character, 40)
	P.die(p, "Normal", "Rower", HERE)
	s.equal(p.character.dropped.toll, 40)
	s.equal(P.collectDropped(p.character), 40)
	s.equal(p.character.toll, 40) s.equal(p.character.dropped, nil)
	s.equal(P.collectDropped(p.character), 0)
end)
s.test("Hardcore death: gone, remembered, and the next one starts bare", function()
	local p = P.new()
	P.setSetting(p, "Master", 0.4)
	P.ensureCharacter(p, 0)
	P.addToll(p.character, 5000)
	assert(P.raiseStat(p.character, "Vigor"))
	p.character.flags.opening = true
	p.character.weapons.Oar = 3
	assert(P.die(p, "Hardcore", "the sea", HERE).forever)
	s.equal(p.character, nil)
	s.equal(P.die(p, "Hardcore", "the sea", HERE), nil, "dies once")
	s.equal(#p.fallen, 1) s.equal(p.fallen[1].name, "Ylva") s.equal(p.fallen[1].level, 2)
	-- Survives saving and loading in between.
	p = P.migrate(P.copy(p))
	P.ensureCharacter(p, 0.99)
	local c = p.character
	assert(c.name ~= "Ylva")
	s.equal(c.generation, 2) s.equal(c.toll, 0) s.equal(Rules.level(c.stats), 1)
	s.equal(c.weapons.Oar, nil) s.equal(next(c.flags), nil) s.equal(p.settings.Master, 0.4)
end)
s.test("thirty generations: list stays short, names do not repeat in it", function()
	local p = P.new()
	for i = 1, 30 do
		P.ensureCharacter(p, (i * 0.37) % 1)
		s.equal(p.character.generation, i)
		P.die(p, "Hardcore", "Rower", HERE)
		local seen = {}
		for _, f in p.fallen do
			assert(not seen[f.name], f.name)
			seen[f.name] = true
		end
	end
	s.equal(#p.fallen, Config.MaxFallen)
	s.equal(p.fallen[1].generation, 30)
end)
s.test("levels and weapons: paid, capped, checked", function()
	local p = P.new()
	P.ensureCharacter(p, 0)
	local c = p.character
	assert(not P.raiseStat(c, "Vigor"), "no money")
	c.toll = 1e8
	assert(not P.raiseStat(c, "toll") and not P.raiseStat(c, "Luck"))
	local before = c.toll
	assert(P.raiseStat(c, "Vigor"))
	s.equal(before - c.toll, Rules.levelCost(1))
	c.stats.Vigor = Config.MaxStat
	c.toll = 1e9
	assert(not P.raiseStat(c, "Vigor"), "cap")
	assert(not P.equipWeapon(c, "Oar") and not P.upgradeWeapon(c, "Oar"), "not owned")
	for _ = 1, Config.WeaponMaxLevel do
		assert(P.upgradeWeapon(c, "Axe"))
	end
	assert(not P.upgradeWeapon(c, "Axe"))
end)
s.done()
