-- Pure rules first, then the real Combat module with stand-in bodies and a hand-cranked clock.
local loader = require("./loader")
local s = loader.suite("combat")

local clock = 100
local blocked = false
local hits, rejects = {}, {}
local function reset()
	hits, rejects = {}, {}
end
local w = loader.new({
	modules = {
		["ReplicatedStorage/Saltgrave/Net"] = {
			event = function(name)
				return {
					FireAllClients = function(_, info) table.insert(hits, info) end,
					FireClient = function(_, _, seq) if name == "Reject" then table.insert(rejects, seq) end end,
				}
			end,
		},
		["ServerScriptService/Saltgrave/WorldMap"] = { shielded = function() return blocked end },
	},
	env = { workspace = { GetServerTimeNow = function() return clock end } },
})
local C = w.require("ServerScriptService/Saltgrave/CombatRules")
local A = w.require("ServerScriptService/Saltgrave/AiRules")
local M = w.require("ServerScriptService/Saltgrave/MotionRules")
local RL = w.require("ServerScriptService/Saltgrave/RateLimit")
local Combat = w.require("ServerScriptService/Saltgrave/Combat")
local Moves = w.require("ReplicatedStorage/Saltgrave/Moves")
local Config = w.require("ReplicatedStorage/Saltgrave/Config")
local Rules = w.require("ReplicatedStorage/Saltgrave/Rules")
local Vector3, CFrame = w.env.Vector3, w.env.CFrame

local function defence(over)
	local d = { state = "Idle", elapsed = 1, front = true, open = false, hp = 100, stamina = 90, poise = 30, maxPoise = 30 }
	for k, v in over or {} do d[k] = v end
	return d
end

s.test("resolve: plain hit, poise, kill", function()
	local o = C.resolve(20, Moves.Light1, defence())
	s.equal(o.result, "Hit") s.equal(o.damage, 20) s.equal(o.poise, 16) s.equal(o.victimState, nil)
	o = C.resolve(20, Moves.Heavy, defence())
	s.equal(o.victimState, "Stagger") s.equal(o.poise, 30)
	o = C.resolve(20, Moves.Heavy, defence({ state = "Stagger" }))
	s.equal(o.victimState, nil, "no endless stagger")
	o = C.resolve(20, Moves.Heavy, defence({ hp = 5 }))
	s.equal(o.result, "Killed") s.equal(o.hp, 0) s.equal(o.victimState, "Dead")
end)
s.test("resolve: untouchable states", function()
	for _, state in { "Dead", "Scene", "Rest", "Yield" } do
		s.equal(C.resolve(20, Moves.Heavy, defence({ state = state })), nil)
	end
end)
s.test("resolve: dodge window opens at once and closes", function()
	s.equal(C.resolve(20, Moves.BossGrief, defence({ state = "Dodge", elapsed = 0 })).result, "Dodged")
	s.equal(C.resolve(20, Moves.BossGrief, defence({ state = "Dodge", elapsed = Config.DodgeInvulnerable })).result, "Hit")
end)
s.test("resolve: parry needs time, front and a blow that can be parried", function()
	local p = defence({ state = "Parry", elapsed = 0.1 })
	local o = C.resolve(20, Moves.DraugrSwipe, p)
	s.equal(o.result, "Parried") s.equal(o.attackerBroken, true) s.equal(o.damage, 0)
	s.equal(C.resolve(20, Moves.BossSlam, p).result, "Hit")
	s.equal(C.resolve(20, Moves.DraugrSwipe, defence({ state = "Parry", elapsed = 0.3 })).result, "Hit")
	s.equal(C.resolve(20, Moves.DraugrSwipe, defence({ state = "Parry", elapsed = 0.1, front = false })).result, "Hit")
end)
s.test("resolve: block, guard break, block from behind, radial", function()
	local o = C.resolve(20, Moves.DraugrSwipe, defence({ state = "Block" }))
	s.equal(o.result, "Blocked") s.near(o.damage, 6, 0.01) s.near(o.stamina, 72, 0.01)
	o = C.resolve(20, Moves.DraugrSwipe, defence({ state = "Block", stamina = 10 }))
	s.equal(o.result, "GuardBreak") s.equal(o.victimState, "Broken")
	s.equal(C.resolve(20, Moves.DraugrSwipe, defence({ state = "Block", front = false })).result, "Hit")
	s.equal(C.resolve(20, Moves.BossGrief, defence({ state = "Block" })).result, "Hit")
	s.equal(C.resolve(20, Moves.Heavy, defence({ state = "Block", stamina = 5, hp = 1 })).result, "Killed")
end)
s.test("resolve: riposte only when opened", function()
	local o = C.resolve(20, Moves.Light1, defence({ state = "Broken", open = true }))
	s.equal(o.result, "Riposte") s.equal(o.damage, 48) s.equal(o.victimState, "Stagger")
	s.equal(C.resolve(20, Moves.Light1, defence({ state = "Broken" })).result, "Hit")
end)
s.test("light chain", function()
	s.equal(C.nextLight(0, 0), 1) s.equal(C.nextLight(1, 0.1), 2) s.equal(C.nextLight(2, 0.1), 3)
	s.equal(C.nextLight(3, 0.1), 1) s.equal(C.nextLight(2, 5), 1)
end)
s.test("speed budget: honest play passes, teleport and NaN do not", function()
	local t = M.new(0, 5, 0)
	for i = 1, 200 do assert(M.check(t, i * 28 * 0.2, 5, 0, 0.2), "chained dodges") end
	t = M.new(0, 5, 0)
	for _ = 1, 10 do assert(M.check(t, 0, 5, 0, 0.2)) end
	assert(M.check(t, 0, 5, 19 * 2, 0.2), "two seconds of lag while running")
	assert(not M.check(t, 200, 5, 0, 0.2)) assert(not M.check(t, 0 / 0, 5, 0, 0.2)) assert(not M.check(t, t.x, 500, t.z, 0.2))
	t = M.new(0, 5, 0)
	local caught = false
	for i = 1, 50 do caught = caught or not M.check(t, i * 60 * 0.2, 5, 0, 0.2) end
	assert(caught, "running at 60 must be caught")
end)
s.test("rate limit", function()
	local l, n = RL.new(), 0
	for _ = 1, 100 do if RL.allow(l, "a", 0, 10, 5) then n += 1 end end
	s.equal(n, 5) assert(RL.allow(l, "a", 0.11, 10, 5)) assert(RL.allow(l, "b", 0, 10, 5))
end)
s.test("AI picks real moves that can reach, and always has an answer up close", function()
	for _, kind in { "Draugr", "Shieldman", "Guard" } do
		for d = 1, 20 do
			for r = 0, 0.99, 0.09 do
				local id = A.enemyMove(kind, d, 0, r)
				if id then assert(Moves[id] and Moves[id].range + Moves[id].lunge >= d, `{id} at {d}`) end
				if d <= 7 then assert(id) end
			end
			s.equal(A.enemyMove(kind, d, 170, 0.5), nil)
		end
	end
	for phase = 1, 2 do
		for d = 1, 30 do
			for angle = 0, 180, 15 do
				for r = 0, 0.99, 0.09 do
					local id = A.bossMove({ distance = d, angle = angle, phase = phase, last = "", sinceGrief = 99, forceGrief = false }, r)
					if id then
						assert(Moves[id].range + Moves[id].lunge >= d, `{id} at {d}`)
						assert(phase == 2 or id ~= "BossGrief")
					end
					if d <= 12 then assert(id) end
				end
			end
		end
	end
end)

s.test("Canvas picks real moves that can reach, and always has an answer up close", function()
	for phase = 1, 2 do for d = 1, 30 do for angle = 0, 180, 15 do for r = 0, 0.99, 0.09 do
		local id = A.canvasMove({ distance = d, angle = angle, phase = phase, last = "", sinceGrief = 99, forceGrief = false }, r)
		if id then
			assert(Moves[id].range + Moves[id].lunge >= d, `{id} at {d}`)
			assert(phase == 2 or id ~= "CanvasEmbers")
		end
		if d <= 15 then assert(id) end
		assert(Moves[A.canvasSearch(r)])
	end end end end
	s.equal(A.canvasMove({ distance = 99, angle = 180, phase = 2, last = "", sinceGrief = 0, forceGrief = true }, 0.5), "CanvasEmbers")
end)

-- The real thing ----------------------------------------------------------
local function body(x, z, yaw)
	local cf = CFrame.new(x, 3, z) * CFrame.Angles(0, math.rad(yaw), 0)
	local attributes = {}
	return {
		attributes = attributes,
		SetAttribute = function(_, k, v) attributes[k] = v end,
		GetAttribute = function(_, k) return attributes[k] end,
	}, { CFrame = cf, Position = cf.Position, AssemblyLinearVelocity = Vector3.new(0, 0, 0) }
end
local function clear() for _, f in table.clone(Combat.all()) do Combat.remove(f) end reset() end
local function run(seconds) for _ = 1, math.floor(seconds * 60 + 0.5) do clock += 1 / 60 Combat.step(1 / 60) end end
local function fight(ping)
	clear()
	blocked = false
	local causes = {}
	local pm, pr = body(0, 0, 0)
	local player = Combat.add({ model = pm, root = pr, humanoid = {}, player = { GetNetworkPing = function() return ping or 0 end }, team = "Living", kind = "Player", title = "Ylva", boss = false, hp = 1, stamina = 1, poise = 1, power = 1, killed = function(c) table.insert(causes, c) end })
	Combat.applyStats(player, { stats = Rules.newStats(), weapon = "Axe", weapons = { Axe = 0 }, drinks = 3 })
	Combat.restore(player)
	local em, er = body(0, -5, 180)
	local enemy = Combat.add({ model = em, root = er, humanoid = {}, team = "Dead", kind = "Draugr", title = "Rower", boss = false, hp = 70, stamina = 0, poise = 20, power = 16, killed = function(c) table.insert(causes, c) end })
	return player, enemy, causes
end

s.test("sim: one light hits once and costs stamina", function()
	local p, e = fight()
	Combat.request(p, "Light", 1)
	s.equal(p.state, "Attack") s.equal(p.model.attributes.MoveId, "Light1") s.equal(p.stamina, 76)
	run(1)
	s.equal(#hits, 1) s.equal(e.hp, 50) s.equal(p.state, "Idle")
end)
s.test("sim: buffered presses chain 1-2-3, early ones are refused", function()
	local p, e = fight()
	local seen = {}
	Combat.request(p, "Light", 1)
	Combat.request(p, "Light", 2)
	s.equal(rejects[1], 2)
	for i = 3, 4 do
		run(0.5)
		Combat.request(p, "Light", i)
		run(0.2)
		table.insert(seen, p.model.attributes.MoveId)
	end
	s.equal(seen[1], "Light2") s.equal(#rejects, 1)
	run(2)
	s.equal(p.state, "Idle") assert(e.hp < 30)
	Combat.request(p, "Light", 5)
	s.equal(p.model.attributes.MoveId, "Light1", "chain starts over")
end)
s.test("sim: a wall stops the blow, a friend is never hit", function()
	local p, e = fight()
	blocked = true
	Combat.request(p, "Heavy", 1) run(2)
	s.equal(#hits, 0)
	blocked = false
	e.team = "Living"
	Combat.request(p, "Heavy", 2) run(2)
	s.equal(#hits, 0)
end)
s.test("sim: parry opens the attacker, riposte lands, once", function()
	local p, e = fight()
	assert(Combat.startMove(e, "DraugrSwipe", 1))
	run(0.55)
	Combat.request(p, "Parry", 1)
	run(0.15)
	s.equal(hits[1].result, "Parried") s.equal(e.state, "Broken") s.equal(p.hp, p.maxHp)
	run(0.5)
	Combat.request(p, "Light", 2) run(0.35)
	s.equal(hits[2].result, "Riposte") s.equal(e.state, "Stagger") s.equal(e.hp, 22)
end)
s.test("sim: a late parry under ping still counts as it looked", function()
	local p, e = fight(0.05)
	Combat.startMove(e, "DraugrSwipe", 1)
	run(0.68) -- 0.06 s after the window opened on the server
	Combat.request(p, "Parry", 1)
	run(0.2)
	s.equal(hits[1].result, "Parried")
end)
s.test("sim: dodge passes through, and the blow does not come back", function()
	local p, e = fight()
	Combat.startMove(e, "DraugrLunge", 1)
	run(0.8)
	Combat.request(p, "Dodge", 1) run(1.5)
	s.equal(#hits, 1) s.equal(hits[1].result, "Dodged") s.equal(p.hp, p.maxHp)
end)
s.test("sim: block, wear down, break, recover", function()
	local p, e = fight()
	Combat.request(p, "BlockOn", 1)
	s.equal(p.state, "Block") s.equal(p.model.attributes.Blocking, true)
	p.stamina = 8
	Combat.startMove(e, "DraugrOverhead", 1) run(1.1)
	s.equal(hits[1].result, "GuardBreak") s.equal(p.state, "Broken")
	run(1.6)
	s.equal(p.state, "Block", "guard comes back while held")
	Combat.request(p, "BlockOff", 2)
	s.equal(p.state, "Idle")
end)
s.test("sim: drink heals at the end of its windup, a stagger spoils it unspent", function()
	local p = fight()
	p.hp = 40
	Combat.request(p, "Drink", 1) run(0.6) s.equal(p.hp, 40) run(0.2)
	s.equal(p.hp, 85) s.equal(p.drinks, 2)
	run(1)
	local p2, e2 = fight()
	p2.hp, p2.poise, p2.lastPoiseHit = 60, 5, clock
	Combat.startMove(e2, "DraugrSwipe", 1) run(0.3)
	Combat.request(p2, "Drink", 2) run(1)
	s.equal(p2.drinks, 3) s.equal(p2.hp, 44)
end)
s.test("sim: empty horn and empty lungs are refused", function()
	local p = fight()
	p.drinks = 0
	Combat.request(p, "Drink", 1)
	p.stamina = 0
	Combat.request(p, "Heavy", 2)
	s.equal(#rejects, 2) s.equal(p.state, "Idle")
	p.stamina = 1
	Combat.request(p, "Heavy", 3)
	s.equal(p.state, "Attack") s.equal(p.stamina, 0)
end)
s.test("sim: running tires and stops, then recovers", function()
	local p = fight()
	p.root.AssemblyLinearVelocity = Vector3.new(19, 0, 0)
	Combat.request(p, "RunOn", 1)
	s.equal(p.humanoid.WalkSpeed, Config.RunSpeed)
	run(1) s.near(p.stamina, 81, 0.5) s.equal(p.model.attributes.Running, true)
	run(9.2) s.equal(p.humanoid.WalkSpeed, Config.WalkSpeed)
	run(1.6) s.equal(p.humanoid.WalkSpeed, Config.RunSpeed)
end)
s.test("sim: death happens once and says who", function()
	local p, e, causes = fight()
	p.hp = 3
	Combat.startMove(e, "DraugrSwipe", 1) run(1)
	s.equal(p.state, "Dead") s.equal(hits[1].result, "Killed") s.equal(#causes, 1) s.equal(causes[1], "a Rower")
	Combat.kill(p, "the sea")
	s.equal(#causes, 1)
	Combat.request(p, "Light", 9) s.equal(rejects[1], 9) s.equal(p.state, "Dead")
end)
s.test("sim: a half-second freeze does not swallow a blow", function()
	local p, e = fight()
	Combat.request(p, "Light", 1)
	clock += 0.5 Combat.step(0.5) Combat.step(0)
	s.equal(#hits, 1) s.equal(e.hp, 50)
end)
s.done()
