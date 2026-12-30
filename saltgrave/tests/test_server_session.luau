-- The whole flow with the real Session, Combat, ProfileStore and Profiles.
-- Bodies, world, AI and DataStore are stand-ins. Time runs 100 times faster.
local task = require("@lune/task")
local loader = require("./loader")
local s = loader.suite("session")
local FAST = 100

local function copy(v)
	if type(v) ~= "table" then return v end
	local out = {}
	for k, x in v do out[k] = copy(x) end
	return out
end

local function world(db)
	db = db or { data = {} }
	db.UpdateAsync = function(_, key, transform)
		task.wait((db.slow or 0.05) / FAST)
		if db.down then error("502: down") end
		local new = transform(copy(db.data[key]))
		if new ~= nil then db.data[key] = copy(new) end
	end
	local t0 = os.clock()
	local function clock() return (os.clock() - t0) * FAST end
	local fast = {
		wait = function(t) return task.wait((t or 0) / FAST) end,
		spawn = task.spawn,
		delay = function(t, f, ...) return task.delay(t / FAST, f, ...) end,
	}
	local log = {}
	local net = {}
	function net.event(name)
		return {
			FireClient = function(_, player, ...) table.insert(log, { name = name, player = player, args = copy({ ... }) }) end,
			FireAllClients = function(_, ...) table.insert(log, { name = name, args = { ... } }) end,
		}
	end
	local w
	local boss = { state = "none", isInside = false }
	local bossModule = {
		reset = function() boss.state = "waiting" end,
		remove = function() boss.state = "none" end,
		waiting = function() return boss.state == "waiting" end,
		engaged = function() return boss.state == "engaged" end,
		engage = function() boss.state = "engaged" end,
		inside = function() return boss.isInside end,
		near = function() return boss.isInside end,
		model = function() return { boss = true } end,
	}
	local enemy = { resets = 0, reset = nil, clear = function() end }
	enemy.reset = function() enemy.resets += 1 end
	local dropped = {}
	local fires = {
		Landing = { id = "Landing", title = "Landing" }, Netmakers = { id = "Netmakers", title = "Netmakers" },
	}
	local map = { groundY = 4 }
	w = loader.new({
		services = {
			DataStoreService = {
				GetDataStore = function() return db end,
				GetRequestBudgetForRequestType = function() return 10 end,
			},
		},
		modules = {
			["ReplicatedStorage/Saltgrave/Net"] = net,
			["ServerScriptService/Saltgrave/BossAI"] = bossModule,
			["ServerScriptService/Saltgrave/EnemyAI"] = enemy,
			["ServerScriptService/Saltgrave/WorldMap"] = {
				marker = function() return "Spawn" end,
				fire = function(id) return fires[id] end,
				ground = function() return if map.groundY then w.env.Vector3.new(0, map.groundY, 0) else nil end,
				shielded = function() return false end,
			},
			["ServerScriptService/Saltgrave/DropToll"] = {
				hide = function(id) dropped[id] = nil end,
				show = function(id, c)
					local d = c and c.dropped
					dropped[id] = d and w.env.Vector3.new(d.x, d.y, d.z)
				end,
				position = function(id) return dropped[id] end,
			},
			["ServerScriptService/Saltgrave/Spawner"] = {
				player = function(player, c, at, killed)
					local Combat = w.require("ServerScriptService/Saltgrave/Combat")
					local V, CF = w.env.Vector3, w.env.CFrame
					local attributes = {}
					local f = Combat.add({
						model = { SetAttribute = function(_, k, v) attributes[k] = v end },
						root = { Position = V.new(0, 7, 0), CFrame = CF.new(0, 7, 0), AssemblyLinearVelocity = V.new(0, 0, 0) },
						humanoid = { Died = { Connect = function() end } }, player = player,
						team = "Living", kind = "Player", title = c.name, boss = false,
						hp = 1, stamina = 1, poise = 1, power = 1, killed = killed,
					})
					Combat.applyStats(f, c)
					Combat.restore(f)
					w.fighter, w.wokeAt = f, at
					return f
				end,
				despawn = function(f)
					w.require("ServerScriptService/Saltgrave/Combat").remove(f)
					if w.fighter == f then w.fighter = nil end
				end,
				giveWeapon = function() end,
				place = function() end,
			},
		},
		env = {
			warn = function() end,
			os = { time = os.time, clock = clock },
			task = fast,
			workspace = { GetServerTimeNow = clock },
			Random = { new = function() return { NextNumber = function() return 0.4 end } end },
			Enum = { DataStoreRequestType = { UpdateAsync = 1 } },
		},
	})
	for _, f in fires do
		f.position, f.stand = w.env.Vector3.new(0, 7, 3), f.id
	end
	w.db, w.log, w.boss, w.enemy, w.map, w.dropped = db, log, boss, enemy, map, dropped
	w.S = w.require("ServerScriptService/Saltgrave/Session")
	w.Combat = w.require("ServerScriptService/Saltgrave/Combat")
	w.player = { UserId = 1, Name = "Tester", Kick = function(p) p.kicked = true end, GetNetworkPing = function() return 0 end }
	w.stop = false
	task.spawn(function()
		while not w.stop do
			w.S.update()
			w.Combat.step(0.1)
			task.wait(0.001)
		end
	end)
	function w.count(name, first)
		local n = 0
		for _, e in log do
			if e.name == name and (first == nil or e.args[1] == first) then n += 1 end
		end
		return n
	end
	function w.last(name)
		for i = #log, 1, -1 do
			if log[i].name == name then return log[i].args end
		end
		return {}
	end
	function w.until_(what, check, seconds)
		local ends = os.clock() + (seconds or 30) / FAST + 0.3
		while not check() do
			if os.clock() > ends then error("timed out waiting for " .. what, 2) end
			task.wait()
		end
	end
	function w.phase(name, seconds)
		w.until_("phase " .. name, function() return w.last("Phase")[1] == name end, seconds)
	end
	function w.stored() return db.data.player_1 end
	function w.play(mode)
		local ok, why = w.S.begin(w.player, mode)
		assert(ok, why)
		w.until_("opening or play", function() return w.last("PlayScene")[1] == "Opening" or w.last("Phase")[1] == "Play" end)
		w.S.sceneDone(w.player, "Opening")
		w.phase("Play")
	end
	return w
end
local function started(mode, db)
	local w = world(db)
	w.S.setReady()
	w.S.join(w.player)
	s.equal(w.last("Phase")[1], "Menu")
	if mode then w.play(mode) end
	return w
end
local function finish(w) w.S.leave(w.player) w.stop = true end

s.test("join, begin, opening once, play at Spawn", function()
	local w = started()
	s.equal(w.last("Profile")[1].character, nil)
	local ok, why = w.S.begin(w.player, "Online")
	s.equal(ok, false) s.equal(why, "Online opens in a later chapter")
	s.equal((w.S.begin(w.player, { 1 })), false)
	assert((w.S.begin(w.player, "Normal")))
	s.equal((w.S.begin(w.player, "Hardcore")), false, "not re-entrant")
	w.until_("opening", function() return w.count("PlayScene", "Opening") == 1 end)
	w.S.sceneDone(w.player, "Ending")
	task.wait(0.02)
	s.equal(w.fighter, nil, "wrong scene id must not count")
	w.S.sceneDone(w.player, "Opening")
	w.phase("Play")
	s.equal(w.wokeAt, "Spawn")
	w.S.toMenu(w.player)
	s.equal(w.fighter, nil)
	task.wait(0.03)
	w.play("Normal")
	s.equal(w.count("PlayScene", "Opening"), 1)
	finish(w)
end)
s.test("nobody spawns before the terrain is there", function()
	local w = world()
	w.S.join(w.player)
	assert(w.S.begin(w.player, "Normal"))
	task.wait(0.05)
	s.equal(w.count("PlayScene"), 0)
	w.S.setReady()
	w.until_("opening", function() return w.count("PlayScene", "Opening") == 1 end)
	finish(w)
end)
s.test("a client that never answers a scene is carried on", function()
	local w = started()
	w.S.SceneTimeout = 20
	w.S.begin(w.player, "Normal")
	w.phase("Play", 40)
	finish(w)
end)
s.test("remotes in wrong states and with nonsense do nothing", function()
	local w = started()
	for _, junk in { 0 / 0, {}, "x", true, string.rep("y", 9999) } do
		w.S.interact(w.player, junk) w.S.sceneDone(w.player, junk) w.S.setSetting(w.player, junk, junk)
		s.equal(w.S.raiseStat(w.player, junk), false) s.equal(w.S.travel(w.player, junk), false)
		s.equal(w.S.upgradeWeapon(w.player, junk), false) s.equal(w.S.equipWeapon(w.player, junk), false)
		w.S.action(w.player, junk, junk, junk) w.S.action(w.player, "Light", nil, 1)
	end
	w.S.leaveFire(w.player) w.S.toMenu(w.player)
	s.equal(w.last("Phase")[1], "Menu")
	local stranger = { UserId = 5 }
	s.equal((w.S.begin(stranger, "Normal")), false)
	w.S.action(stranger, "Light", nil, 1) w.S.toMenu(stranger) w.S.leave(stranger)
	finish(w)
end)
s.test("fire: rest, heal, level, travel, leave", function()
	local w = started("Normal")
	w.fighter.hp = 10
	local before = w.enemy.resets
	w.S.interact(w.player, "Landing")
	s.equal(w.last("Phase")[1], "Fire") s.equal(w.last("Phase")[2].fireId, "Landing")
	s.equal(w.fighter.hp, w.fighter.maxHp) s.equal(w.enemy.resets, before + 1) s.equal(w.last("Toast")[1], "FireLit")
	s.equal(w.S.raiseStat(w.player, "Vigor"), false, "no toll")
	s.equal(w.S.travel(w.player, "Netmakers"), false, "not lit")
	s.equal(w.S.equipWeapon(w.player, "Oar"), false)
	w.S.leaveFire(w.player)
	s.equal(w.fighter.state, "Idle")
	w.enemy.onSlain("Draugr", 60, w.player)
	s.equal(w.S.raiseStat(w.player, "Vigor"), false, "not at a fire")
	w.S.interact(w.player, "Netmakers")
	assert(w.S.raiseStat(w.player, "Vigor"))
	s.equal(w.fighter.maxHp, 114) s.equal(w.last("Profile")[1].level, 2)
	assert(w.S.travel(w.player, "Landing"))
	s.equal(w.last("Phase")[2].fireId, "Landing")
	finish(w)
	s.equal(w.stored().data.character.stats.Vigor, 2)
	s.equal(w.stored().lock, nil)
end)
s.test("Normal death: toll lies there, wake at the fire, pick it up", function()
	local w = started("Normal")
	w.S.interact(w.player, "Landing") w.S.leaveFire(w.player)
	w.enemy.onSlain("Draugr", 28, w.player)
	w.Combat.kill(w.fighter, "Rower")
	w.phase("Dead")
	local d = w.last("Phase")[2]
	s.equal(d.toll, 28) s.equal(d.name, "Ylva") s.equal(d.cause, "Rower") s.equal(d.mode, "Normal")
	w.S.toMenu(w.player)
	s.equal(w.last("Phase")[1], "Dead", "no way out of dying")
	w.phase("Play")
	s.equal(w.wokeAt, "Landing") s.equal(w.last("Profile")[1].character.toll, 0)
	w.S.interact(w.player, "toll")
	s.equal(w.last("Profile")[1].character.toll, 28) s.equal(w.dropped[1], nil)
	finish(w)
end)
s.test("Hardcore death: stored before the menu, next one is new", function()
	local w = started("Hardcore")
	w.Combat.kill(w.fighter, "Rower")
	w.phase("Dead")
	w.phase("Menu")
	s.equal(w.stored().data.character, nil) s.equal(w.stored().data.fallen[1].name, "Ylva")
	s.equal(w.last("Profile")[1].character, nil)
	w.play("Normal")
	local c = w.last("Profile")[1].character
	assert(c.name ~= "Ylva") s.equal(c.generation, 2) s.equal(w.count("PlayScene", "Opening"), 2)
	finish(w)
end)
s.test("Hardcore: leaving in the moment of death does not undo it", function()
	local w = started("Hardcore")
	task.wait(0.02)
	w.db.slow = 1
	w.Combat.kill(w.fighter, "the sea")
	finish(w)
	s.equal(w.stored().data.character, nil) s.equal(w.stored().data.fallen[1].cause, "the sea") s.equal(w.stored().lock, nil)
end)
s.test("Hardcore: quitting alive changes nothing", function()
	local w = started("Hardcore")
	finish(w)
	s.equal(w.stored().data.character.name, "Ylva") s.equal(#w.stored().data.fallen, 0)
end)
s.test("Hardcore: saves down at death. Gone here at once, stored when the store is back", function()
	local w = started("Hardcore")
	task.wait(0.02)
	w.db.down = true
	w.Combat.kill(w.fighter, "Rower")
	w.phase("Menu", 60)
	s.equal(w.last("Profile")[1].character, nil)
	s.equal(w.stored().data.character.name, "Ylva")
	w.db.down = false
	w.until_("late save", function() return w.stored().data.character == nil end, 60)
	finish(w)
end)
s.test("boss: intro once, fight, death resets him, victory gives the oar and the ending", function()
	local w = started("Normal")
	s.equal(w.boss.state, "waiting")
	w.boss.isInside = true
	w.until_("intro", function() return w.count("PlayScene", "BossIntro") == 1 end)
	s.equal(w.fighter.state, "Scene")
	w.S.sceneDone(w.player, "BossIntro")
	w.until_("fight", function() return w.boss.state == "engaged" end)
	w.until_("bar", function() return w.last("Boss")[2] == "Hallvard, First at the Oar" end)
	w.S.interact(w.player, "Landing")
	s.equal(w.last("Phase")[1], "Play", "no resting in the fight")
	w.boss.isInside = false
	w.Combat.kill(w.fighter, "Hallvard, First at the Oar")
	w.phase("Dead")
	s.equal(w.last("Boss")[1], nil)
	w.phase("Play")
	s.equal(w.boss.state, "waiting")
	w.boss.isInside = true
	w.until_("second fight", function() return w.boss.state == "engaged" end)
	s.equal(w.count("PlayScene", "BossIntro"), 1)
	w.boss.state = "none"
	w.require("ServerScriptService/Saltgrave/BossAI").onSlain()
	w.until_("ending", function() return w.count("PlayScene", "Ending") == 1 end)
	w.S.sceneDone(w.player, "Ending")
	w.until_("play again", function() return w.fighter.state == "Idle" end)
	finish(w)
	local c = w.stored().data.character
	assert(c.flags.hallvard and c.flags.ending) s.equal(c.weapons.Oar, 0) s.equal(c.toll, 900)
	local again = started("Normal", w.db)
	s.equal(again.boss.state, "none", "he does not come back")
	finish(again)
end)
s.test("leaving before the ending: it is still owed", function()
	local w = started("Normal")
	w.boss.isInside = true
	w.require("ServerScriptService/Saltgrave/BossAI").onSlain()
	finish(w)
	local again = started("Normal", w.db)
	again.until_("ending", function() return again.count("PlayScene", "Ending") == 1 end)
	finish(again)
end)
s.test("the sea: falling is quick, swimming takes a moment", function()
	local w = started("Normal")
	w.fighter.root.Position = w.env.Vector3.new(0, 0, 0)
	w.map.groundY = nil
	w.until_("cold", function() return w.last("Toast")[1] == "ColdWater" end)
	s.equal(w.fighter.state, "Idle")
	w.phase("Dead")
	s.equal(w.last("Phase")[2].cause, "the sea")
	w.map.groundY = 4
	w.phase("Play")
	w.fighter.root.Position = w.env.Vector3.new(0, -7, 0)
	w.phase("Dead", 5)
	finish(w)
end)
s.test("teleporting is undone", function()
	local w = started("Normal")
	task.wait(0.01)
	w.fighter.root.Position = w.env.Vector3.new(220, 7, 0)
	w.until_("snap back", function() return math.abs(w.fighter.root.CFrame.Position.X) < 1 and w.fighter.root.CFrame.Position.Y > 7.2 end)
	finish(w)
end)
s.test("leaving at any moment ends clean", function()
	for _, delay in { 0, 0.0005, 0.002, 0.01, 0.03, 0.08 } do
		local w = world()
		w.S.setReady()
		task.spawn(w.S.join, w.player)
		task.wait(delay)
		pcall(w.S.begin, w.player, "Hardcore")
		w.S.sceneDone(w.player, "Opening")
		task.wait(delay)
		w.S.leave(w.player) w.S.leave(w.player)
		w.until_("lock gone", function() return w.stored() == nil or w.stored().lock == nil end, 40)
		w.stop = true
		s.equal(w.fighter, nil)
	end
end)
s.test("server shutdown stores everyone in time", function()
	local w = started("Normal")
	w.enemy.onSlain("Draugr", 28, w.player)
	task.spawn(w.S.leave, w.player)
	w.S.closeAll(27)
	w.stop = true
	s.equal(w.stored().data.character.toll, 28) s.equal(w.stored().lock, nil)
end)
s.done()
