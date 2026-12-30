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
		reset = function(kind) boss.state, boss.kind = "waiting", kind end,
		seal = function(on) boss.sealed = on end,
		remove = function() boss.state = "none" end,
		waiting = function() return boss.state == "waiting" end,
		engaged = function() return boss.state == "engaged" end,
		engage = function() boss.state = "engaged" end,
		inside = function() return boss.isInside end,
		near = function() return boss.isInside end,
		model = function() return { boss = true } end,
	}
	local enemy = { resets = 0, reset = nil, clear = function() end, halls = "", extra = {} }
	enemy.reset = function(halls) enemy.resets += 1 enemy.halls = table.concat(halls or {}, ",") end
	enemy.reinforce = function(hall) table.insert(enemy.extra, hall) end
	local gates = { open = "" }
	local dropped = {}
	local fires = {
		Landing = { id = "Landing", title = "Landing" }, Netmakers = { id = "Netmakers", title = "Netmakers" },
		AudsFarm = { id = "AudsFarm", title = "Aud's Farm" }, Kaldvik = { id = "Kaldvik", title = "Kaldvik" },
	}
	local map = { groundY = 4 }
	-- Two worlds without geometry. A swap takes stage.seconds.
	local stage = { current = 1, busy = false, seconds = 1, has = true, swaps = 0 }
	local stageModule = {
		current = function() return stage.current end,
		busy = function() return stage.busy end,
		has = function() return stage.has end,
		open = function(n, clear)
			while stage.busy do fast.wait(0.05) end
			if stage.current == n then return true end
			if not stage.has or not clear() then return false end
			assert(w.fighter == nil, "somebody stands on the ground that is being swapped")
			stage.busy = true
			fast.wait(stage.seconds)
			stage.current, stage.busy = n, false
			stage.swaps += 1
			return true
		end,
	}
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
			["ServerScriptService/Saltgrave/World/Stage"] = stageModule,
			["ServerScriptService/Saltgrave/World/Gates"] = { apply = function(halls) gates.open = table.concat(halls, ",") end },
			["ServerScriptService/Saltgrave/WorldMap"] = {
				marker = function(name) return name end,
				markerPart = function(name) 
					local near = name == "Ferry" or (stage.current == 2 and (name == "Talk_Asgrim" or name == "Talk_Thyra" or name == "Talk_Orm" or name == "Talk_Aud"))
					return if near then { Position = w.env.Vector3.new(0, 7, 4) } else nil
				end,
				fire = function(id)
					local f = fires[id]
					return if f and (id == "AudsFarm" or id == "Kaldvik") == (stage.current == 2) then f else nil
				end,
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
	w.db, w.log, w.boss, w.enemy, w.map, w.dropped, w.stage, w.gates = db, log, boss, enemy, map, dropped, stage, gates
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
	w.require("ServerScriptService/Saltgrave/BossAI").onSlain("Hallvard")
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
	w.require("ServerScriptService/Saltgrave/BossAI").onSlain("Hallvard")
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
-- Someone who has finished chapter one, as the store keeps them.
local function veteran(over)
	local c = {
		name = "Ylva", generation = 1, stats = { Vigor = 1, Breath = 1, Might = 1, Resolve = 1 }, toll = 0,
		weapon = "Axe", weapons = { Axe = 0 }, drinks = 3, fires = { "Landing" }, lastFire = "Landing", playSeconds = 0,
		flags = { opening = true, bossIntro = true, hallvard = true, ending = true },
	}
	for k, v in over or {} do
		if k == "flags" then for f, on in v do c.flags[f] = on end else c[k] = v end
	end
	return { data = { player_1 = { data = { version = 1, character = c, fallen = {}, settings = {} } } } }
end
local function cross(w)
	w.S.interact(w.player, "ferry")
	w.until_("the other side", function() return not w.stage.busy and w.fighter ~= nil and w.last("Phase")[1] == "Play" end)
end
s.test("ferry: not before the ending, and not from afar", function()
	local w = started("Normal")
	w.S.interact(w.player, "ferry")
	s.equal(w.stage.swaps, 0) assert(w.fighter)
	finish(w)
	w = started("Normal", veteran())
	w.fighter.root.Position = w.env.Vector3.new(30, 7, 0)
	w.S.interact(w.player, "ferry")
	task.wait(0.02)
	s.equal(w.stage.swaps, 0) assert(w.fighter)
	finish(w)
end)
s.test("ferry: over, Arrival2 once, wake and rejoin there, and back", function()
	local w = started("Normal", veteran())
	s.equal(w.wokeAt, "Landing")
	w.S.interact(w.player, "ferry") w.S.interact(w.player, "ferry")
	s.equal(w.fighter, nil, "no body while the ground changes")
	w.until_("arrival", function() return w.count("PlayScene", "Arrival2") == 1 end)
	s.equal(w.fighter, nil)
	w.S.sceneDone(w.player, "Arrival2")
	w.until_("ashore", function() return w.fighter ~= nil end)
	s.equal(w.wokeAt, "Spawn2") s.equal(w.stage.current, 2) s.equal(w.stage.swaps, 1)
	s.equal(w.boss.state, "none")
	-- no fire yet on this side: death wakes at the jetty
	w.enemy.onSlain("Draugr", 40, w.player)
	w.Combat.kill(w.fighter, "Rower")
	w.phase("Dead") w.phase("Play")
	s.equal(w.wokeAt, "Spawn2") assert(w.dropped[1], "the toll lies on this side")
	cross(w)
	s.equal(w.stage.current, 1) s.equal(w.wokeAt, "Spawn") s.equal(w.dropped[1], nil, "and is not shown on the other")
	task.wait(0.03)
	cross(w)
	assert(w.dropped[1]) s.equal(w.count("PlayScene", "Arrival2"), 1)
	w.S.interact(w.player, "Kaldvik")
	s.equal(w.last("Phase")[1], "Fire")
	s.equal(w.S.travel(w.player, "Landing"), false, "no travel across the water")
	finish(w)
	s.equal(w.stored().data.character.lastFire, "Kaldvik")
	local again = started("Normal", w.db)
	s.equal(again.stage.current, 2) s.equal(again.wokeAt, "Kaldvik")
	cross(again)
	finish(again)
	s.equal(again.stored().data.character.lastFire, "Landing")
end)
s.test("ferry: nothing across the water, so they stay", function()
	local w = started("Normal", veteran())
	w.stage.has = false
	w.S.interact(w.player, "ferry")
	s.equal(w.last("Toast")[1], "FerryWaits") assert(w.fighter) s.equal(w.last("Phase")[1], "Play")
	finish(w)
end)
s.test("ferry: menu or leaving in the middle ends clean", function()
	for _, delay in { 0, 0.002, 0.008, 0.012, 0.03 } do
		local w = started("Normal", veteran())
		w.S.interact(w.player, "ferry")
		task.wait(delay)
		w.S.toMenu(w.player)
		s.equal(w.last("Phase")[1], "Menu")
		task.wait(0.03)
		s.equal(w.fighter, nil) s.equal(w.last("Phase")[1], "Menu")
		w.play("Normal")
		s.equal(w.wokeAt, "Landing") s.equal(w.stage.current, 1)
		w.S.interact(w.player, "ferry")
		task.wait(delay)
		finish(w)
		task.wait(0.03)
		s.equal(w.fighter, nil) s.equal(w.stored().lock, nil) s.equal(w.stored().data.character.flags.arrival2, nil)
	end
end)
local function acrossWater(flags, db)
	local w = started("Normal", db or veteran({ fires = { "AudsFarm" }, lastFire = "AudsFarm", flags = flags or { arrival2 = true } }))
	task.wait(0.03)
	return w
end
local function hear(w, name, choice)
	local n = w.count("PlayTalk")
	w.S.interact(w.player, "talk_" .. name)
	s.equal(w.count("PlayTalk"), n + 1, "PlayTalk") s.equal(w.fighter.state, "Scene")
	local id = w.last("PlayTalk")[1]
	w.S.talkDone(w.player, id, choice)
	w.until_("the end of the talk", function() return w.fighter.state == "Idle" end)
	task.wait(0.06)
	return id
end
s.test("talks: three jarls, one carried, choices final, gates and guards follow", function()
	local w = acrossWater()
	s.equal(hear(w, "Aud"), "Aud") s.equal(hear(w, "Aud"), "AudAgain")
	s.equal(hear(w, "Asgrim"), "Asgrim", "without an answer it is not heard")
	s.equal(hear(w, "Asgrim", "carry"), "Asgrim")
	s.equal(w.gates.open, "Hollowness") s.equal(table.concat(w.enemy.extra, ","), "Hollowness") s.equal(w.last("Toast")[1], "GateOpens")
	w.S.interact(w.player, "talk_Asgrim")
	w.S.talkDone(w.player, "AsgrimAgain", "keep")
	task.wait(0.01)
	s.equal(w.fighter.state, "Scene", "nothing to choose the second time")
	w.S.talkDone(w.player, "AsgrimAgain")
	w.until_("end", function() return w.fighter.state == "Idle" end)
	local flags = w.last("Profile")[1].character.flags
	assert(flags.asgrim and flags.asgrim_carried and not flags.asgrim_kept)
	hear(w, "Thyra", "keep") hear(w, "Orm", "keep")
	s.equal(w.last("Toast")[1], "JarlsHeard") s.equal(w.gates.open, "Hollowness") s.equal(#w.enemy.extra, 1)
	finish(w)
	local again = acrossWater(nil, w.db)
	s.equal(again.gates.open, "Hollowness") s.equal(again.enemy.halls, "Hollowness", "the extra guards are on the road again")
	finish(again)
end)
s.test("talks: far away, wrong names, wrong order and nonsense change nothing", function()
	local w = acrossWater()
	for _, id in { "talk_", "talk_Signe", "talk_asgrim", "talk_AsgrimAgain", "talk_Asgrim_1" } do w.S.interact(w.player, id) end
	w.S.talkDone(w.player, "Asgrim", "carry")
	s.equal(w.count("PlayTalk"), 0)
	w.fighter.root.Position = w.env.Vector3.new(25, 7, 0)
	task.wait(0.02)
	w.S.interact(w.player, "talk_Orm")
	s.equal(w.count("PlayTalk"), 0) s.equal(w.fighter.state, "Idle")
	w.fighter.root.Position = w.env.Vector3.new(0, 7, 0)
	task.wait(0.03)
	w.S.interact(w.player, "talk_Orm") w.S.interact(w.player, "talk_Orm") w.S.interact(w.player, "ferry")
	s.equal(w.count("PlayTalk"), 1) s.equal(w.stage.swaps, 1)
	for _, junk in { 0 / 0, {}, true, string.rep("y", 999) } do w.S.talkDone(w.player, junk, junk) w.S.talkDone(w.player, "Orm", junk) end
	w.S.talkDone(w.player, "Orm", "burn") w.S.talkDone(w.player, "Thyra", "carry") w.S.sceneDone(w.player, "Orm")
	task.wait(0.01)
	s.equal(w.fighter.state, "Scene")
	w.S.talkDone(w.player, "Orm", "keep") w.S.talkDone(w.player, "Orm", "carry")
	w.until_("end", function() return w.fighter.state == "Idle" end)
	local flags = w.last("Profile")[1].character.flags
	assert(flags.orm_kept and not flags.orm_carried and not flags.thyra)
	finish(w)
end)
s.test("talks: silence, death, menu and leaving in the middle end clean", function()
	local w = acrossWater()
	w.S.SceneTimeout = 3
	w.S.interact(w.player, "talk_Thyra")
	w.until_("timeout", function() return w.fighter.state == "Idle" end)
	w.S.talkDone(w.player, "Thyra", "carry")
	task.wait(0.01)
	w.S.SceneTimeout = 150
	w.S.interact(w.player, "talk_Thyra")
	w.Combat.kill(w.fighter, "Rower")
	w.S.talkDone(w.player, "Thyra", "carry")
	w.phase("Dead") w.phase("Play")
	task.wait(0.03)
	w.S.interact(w.player, "talk_Thyra")
	w.S.toMenu(w.player) w.S.talkDone(w.player, "Thyra", "carry")
	s.equal(w.last("Phase")[1], "Menu")
	task.wait(0.03)
	w.play("Normal")
	w.S.interact(w.player, "talk_Thyra")
	finish(w)
	w.S.talkDone(w.player, "Thyra", "carry")
	task.wait(0.02)
	s.equal(w.stored().data.character.flags.thyra, nil) s.equal(w.stored().lock, nil)
end)
s.test("Canvas: shut until all three are heard, intro, reward, Ending2, and he stays gone", function()
	local w = acrossWater({ arrival2 = true, asgrim = true, asgrim_kept = true, thyra = true, thyra_kept = true })
	s.equal(w.boss.state, "none") s.equal(w.boss.sealed, true)
	hear(w, "Orm", "keep")
	s.equal(w.boss.kind, "Canvas") s.equal(w.boss.sealed, false)
	w.boss.isInside = true
	w.until_("intro", function() return w.count("PlayScene", "CanvasIntro") == 1 end)
	w.S.sceneDone(w.player, "CanvasIntro")
	w.until_("fight", function() return w.boss.state == "engaged" end)
	w.until_("bar", function() return w.last("Boss")[2] == "The One in Canvas" end)
	w.S.interact(w.player, "ferry") w.S.interact(w.player, "talk_Orm")
	assert(w.fighter and w.fighter.state == "Idle", "no way out of the fight")
	w.boss.state = "none"
	w.require("ServerScriptService/Saltgrave/BossAI").onSlain("Canvas")
	finish(w) -- gone before the last scene: it is still owed
	local c = w.stored().data.character
	assert(c.flags.canvas and c.flags.redsocks and not c.flags.ending2) s.equal(c.toll, 1500) s.equal(c.weapons.Oar, nil)
	local again = acrossWater(nil, w.db)
	again.until_("Ending2", function() return again.count("PlayScene", "Ending2") == 1 end)
	again.S.sceneDone(again.player, "Ending2")
	again.until_("play", function() return again.fighter.state == "Idle" end)
	s.equal(again.boss.state, "none") s.equal(again.boss.sealed, false)
	finish(again)
	assert(again.stored().data.character.flags.ending2)
end)
s.test("Hardcore death across the water: the next one starts on the shore", function()
	local w = started("Hardcore", veteran({ fires = { "AudsFarm" }, lastFire = "AudsFarm", flags = { arrival2 = true } }))
	s.equal(w.stage.current, 2)
	w.Combat.kill(w.fighter, "Rower")
	w.phase("Menu")
	w.play("Hardcore")
	s.equal(w.stage.current, 1) s.equal(w.wokeAt, "Spawn")
	finish(w)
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
