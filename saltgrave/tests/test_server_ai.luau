-- EnemyAI, BossAI, Steering and Combat for real, on a flat shore with simple walking bodies.
local loader = require("./loader")
local s = loader.suite("ai")

local function world(markers)
	local clock = 50
	local seed = 3
	local w
	local bodies = {}
	local hits = {}
	local wall = nil -- function(from, to): boolean
	local water = nil -- function(position): boolean
	local parts = {}
	local fakeRandom = { new = function()
		return { NextNumber = function(_, a, b)
			seed = (seed * 48271) % 2147483647
			local r = seed / 2147483647
			return if a then a + (b - a) * r else r
		end }
	end }
	local env = {
		workspace = { GetServerTimeNow = function() return clock end },
		Random = fakeRandom,
		Instance = { new = function(class) return { ClassName = class } end },
		Enum = { OrientationAlignmentMode = { OneAttachment = 1 }, PathStatus = { Success = 1 } },
		task = { spawn = function(f, ...) f(...) end },
	}
	local spawner = {}
	w = loader.new({
		services = { PathfindingService = { CreatePath = function()
			return { ComputeAsync = function() error("no path") end }
		end } },
		modules = {
			["ReplicatedStorage/Saltgrave/Net"] = { event = function()
				return { FireAllClients = function(_, i) table.insert(hits, i) end, FireClient = function() end }
			end },
			["ServerScriptService/Saltgrave/Spawner"] = spawner,
			["ServerScriptService/Saltgrave/WorldMap"] = {
				shielded = function(a, b) return wall ~= nil and wall(a, b) end,
				blocked = function(a, b) return wall ~= nil and wall(a, b) end,
				ground = function(p) return if water and water(p) then nil else w.env.Vector3.new(p.X, 0, p.Z) end,
				markerPart = function(n) return parts[n] end,
				marker = function(n) return parts[n].CFrame end,
				enemyMarkers = function() return markers end,
				hallOf = function() return "Ternholt" end,
			},
		},
		env = env,
	})
	local V, CF = w.env.Vector3, w.env.CFrame
	local Combat = w.require("ServerScriptService/Saltgrave/Combat")
	local function body(x, z, setup)
		local attributes = {}
		local b = { yaw = 0, dir = V.new(0, 0, 0) }
		local model = { SetAttribute = function(_, k, v) attributes[k] = v end, GetAttribute = function(_, k) return attributes[k] end, FindFirstChild = function() return nil end, attributes = attributes }
		local at = CF.new(x, 3, z)
		local root = setmetatable({ Size = V.new(2, 2, 1), AssemblyLinearVelocity = V.new(0, 0, 0) }, {
			__index = function(_, k)
				if k == "CFrame" then return at elseif k == "Position" then return at.Position end
				return nil
			end,
			__newindex = function(_, k, v)
				assert(k == "CFrame", k)
				at = v
			end,
		})
		local humanoid = { HipHeight = 2, WalkSpeed = 0, Move = function(_, d) assert(d.X == d.X); b.dir = d end }
		setup.model, setup.root, setup.humanoid = model, root, humanoid
		b.f = Combat.add(setup)
		b.root, b.humanoid = root, humanoid
		table.insert(bodies, b)
		return b
	end
	spawner.enemy = function(kind, cf, killed)
		local e = w.require("ReplicatedStorage/Saltgrave/Config").Enemies[kind]
		return body(cf.Position.X, cf.Position.Z, { team = "Dead", kind = kind, title = e.title, boss = kind == "Hallvard" or kind == "Canvas", hp = e.health, stamina = kind == "Shieldman" and 70 or 0, poise = e.poise, power = e.power, killed = killed, yields = e.yields }).f
	end
	spawner.despawn = function(f)
		Combat.remove(f)
		for i, b in bodies do if b.f == f then table.remove(bodies, i) break end end
	end
	spawner.layDown = function() end
	spawner.kneel = function() end
	w.Combat, w.bodies, w.hits, w.parts = Combat, bodies, hits, parts
	w.EnemyAI = w.require("ServerScriptService/Saltgrave/EnemyAI")
	w.BossAI = w.require("ServerScriptService/Saltgrave/BossAI")
	w.Steering = w.require("ServerScriptService/Saltgrave/Steering")
	function w.player(x, z, hp)
		return body(x, z, { team = "Living", kind = "Player", title = "Ylva", boss = false, hp = hp or 1e6, stamina = 90, poise = 1e6, power = 20, player = { GetNetworkPing = function() return 0 end }, killed = function() end }).f
	end
	function w.setWall(f) wall = f end
	function w.setWater(f) water = f end
	function w.run(seconds, each)
		local dt = 1 / 30
		for _ = 1, math.floor(seconds / dt + 0.5) do
			clock += dt
			w.EnemyAI.update(dt)
			w.BossAI.update(dt)
			w.Combat.step(dt)
			for _, b in bodies do
				local align = nil
				local p = b.root.Position + b.dir * b.humanoid.WalkSpeed * dt
				if b.f.team == "Dead" and b.f.alive then
					align = b.aim
				end
				b.root.CFrame = CF.new(p.X, p.Y, p.Z) * (if align then align.CFrame else (b.root.CFrame - b.root.CFrame.Position))
			end
			if each then each() end
		end
	end
	-- Catch the AlignOrientation each body is given.
	local make = w.Steering.new
	w.Steering.new = function(f)
		local m = make(f)
		for _, b in bodies do if b.f == f then b.aim = m.align end end
		return m
	end
	return w
end
local function marker(w0, kind, x, z)
	return { Name = "Enemy_x", GetAttribute = function() return kind end, CFrame = require("@lune/roblox").CFrame.new(x, 0, z), w = w0 }
end
local function attacking(w)
	local n = 0
	for _, b in w.bodies do if b.f.team == "Dead" and b.f.alive and b.f.state == "Attack" then n += 1 end end
	return n
end

s.test("alone they idle near home", function()
	local w = world({ marker(nil, "Draugr", 0, 0) })
	w.EnemyAI.reset()
	w.run(60)
	assert(w.bodies[1].root.Position.Magnitude < 9, tostring(w.bodies[1].root.Position))
end)
s.test("one rower comes, strikes with pauses, and hits someone standing still", function()
	local w = world({ marker(nil, "Draugr", 0, 0) })
	w.player(0, -25)
	w.EnemyAI.reset()
	w.run(30)
	assert(#w.hits >= 4 and #w.hits <= 16, `hits in 30 s: {#w.hits}`)
	print(`    one rower: {#w.hits} hits in 30 s`)
end)
s.test("five at once: never more than two strike, none share a spot", function()
	local w = world({ marker(nil, "Draugr", 0, 0), marker(nil, "Draugr", 4, 0), marker(nil, "Shieldman", -4, 0), marker(nil, "Draugr", 0, 5), marker(nil, "Shieldman", 5, 5) })
	w.player(0, -20)
	w.EnemyAI.reset()
	local most, tight = 0, 0
	w.run(40, function()
		most = math.max(most, attacking(w))
		for i, a in w.bodies do for j, b in w.bodies do
			if i < j and a.f.team == "Dead" and b.f.team == "Dead" and w.Steering.distance(a.root.Position, b.root.Position) < 1 then tight += 1 end
		end end
	end)
	s.equal(most, 2)
	assert(tight < 60, `frames inside each other: {tight}`)
end)
s.test("too far from home they give up, walk back and heal", function()
	local w = world({ marker(nil, "Draugr", 0, 0) })
	local p = w.player(0, -20)
	w.EnemyAI.reset()
	local e = w.bodies[2]
	w.run(3)
	e.f.hp = 10
	local far = 0
	w.run(25, function()
		p.root.CFrame = p.root.CFrame + w.env.Vector3.new(0, 0, -8.5 / 30)
		far = math.max(far, e.root.Position.Magnitude)
	end)
	w.run(30)
	assert(far > 60 and far < 78, `went {far}`)
	assert(e.root.Position.Magnitude < 10, `ended {e.root.Position}`)
	s.equal(e.f.hp, 70)
end)
s.test("they do not see through walls and do not walk into the sea", function()
	local w = world({ marker(nil, "Draugr", 0, 0) })
	w.player(0, -25)
	w.setWall(function(a, b) return (a.Z > -12) ~= (b.Z > -12) end)
	w.EnemyAI.reset()
	w.run(10)
	s.equal(#w.hits, 0)
	w = world({ marker(nil, "Draugr", 0, 0) })
	w.player(0, -20)
	w.setWater(function(p) return p.Z < -9 end)
	w.EnemyAI.reset()
	local deepest = 0
	w.run(20, function() deepest = math.min(deepest, w.bodies[2].root.Position.Z) end)
	assert(deepest > -9.5, `reached {deepest}`)
end)
s.test("shield-rower raises the shield against lights, never heavies", function()
	local function tries(kind)
		local w = world({ marker(nil, "Shieldman", 0, 0) })
		local p = w.player(0, -7)
		p.power = 0.01
		p.root.CFrame = w.env.CFrame.new(0, 3, -7) * w.env.CFrame.Angles(0, math.pi, 0)
		w.EnemyAI.reset()
		local raised, was = 0, false
		w.run(60, function()
			if p.state == "Idle" then p.stamina = 90 w.Combat.request(p, kind, 1) end
			local now = w.bodies[2].f.state == "Block"
			if now and not was then raised += 1 end
			was = now
		end)
		return raised
	end
	local light, heavy = tries("Light"), tries("Heavy")
	assert(light > 3, `raised {light}`) s.equal(heavy, 0)
end)
s.test("a dead rower pays toll once and its body is cleared", function()
	local w = world({ marker(nil, "Draugr", 0, 0) })
	local paid = {}
	w.EnemyAI.onSlain = function(_, toll, by) table.insert(paid, { toll, by }) end
	local p = w.player(0, -5)
	p.root.CFrame = w.env.CFrame.new(0, 3, -5) * w.env.CFrame.Angles(0, math.pi, 0)
	p.power = 500
	w.EnemyAI.reset()
	w.Combat.request(p, "Light", 1)
	w.run(1)
	s.equal(#paid, 1) s.equal(paid[1][1], 28) s.equal(paid[1][2], p.player)
	w.run(8)
	s.equal(#w.bodies, 1)
end)

s.test("a guard keeps the spear's length, thrusts and cuts, and yields instead of dying", function()
	local w = world({ marker(nil, "Guard", 0, 0) })
	local paid = {}
	w.EnemyAI.onSlain = function(_, toll) table.insert(paid, toll) end
	local p = w.player(0, -20)
	w.EnemyAI.reset()
	local g = w.bodies[2]
	local near, seen, frames, sum = math.huge, {}, 0, 0
	w.run(40, function()
		if g.f.state == "Attack" then seen[g.f.moveId] = true end
		if #w.hits > 0 then
			frames += 1
			sum += w.Steering.distance(g.root.Position, p.root.Position)
			near = math.min(near, w.Steering.distance(g.root.Position, p.root.Position))
		end
	end)
	assert(seen.GuardThrust and seen.GuardCut, `thrust {seen.GuardThrust} cut {seen.GuardCut} hits {#w.hits} at {sum / frames}`) assert(#w.hits >= 4, #w.hits)
	assert(sum / frames > 6.5 and near > 3, `stood at {sum / frames}, nearest {near}`)
	print(`    guard: {#w.hits} hits in 40 s, {math.floor(sum / frames * 10) / 10} studs away on average`)
	w.Combat.startMove(g.f, "GuardThrust", 1, true)
	local before = #w.hits
	p.power = 1e5
	p.root.CFrame = w.env.CFrame.lookAt(p.root.Position, g.root.Position)
	g.root.CFrame = w.env.CFrame.new(p.root.Position + p.root.CFrame.LookVector * 6)
	w.Combat.request(p, "Heavy", 1)
	w.run(1)
	s.equal(g.f.state, "Yield") s.equal(g.f.hp, 0) s.equal(g.f.model.attributes.Blocking, false) s.equal(#paid, 1) s.equal(paid[1], 60)
	for _, h in w.hits do assert(h.result ~= "Killed", "nobody is killed") end
	before = #w.hits
	for i = 1, 6 do w.Combat.request(p, "Light", i) w.run(1.2) end
	w.Combat.kill(g.f, "again")
	s.equal(#w.hits, before, "no blow to or from them") s.equal(#paid, 1) s.equal(g.f.state, "Yield")
	w.run(20)
	s.equal(#w.bodies, 2, "still kneeling")
	w.EnemyAI.reset()
	s.equal(w.bodies[2].f.state, "Idle") s.equal(w.bodies[2].f.hp, 120)
end)
s.test("a guard the sea takes comes home alive", function()
	local w = world({ marker(nil, "Guard", 0, 0) })
	w.EnemyAI.reset()
	w.bodies[1].root.CFrame = w.env.CFrame.new(40, -9, 0)
	w.run(0.2)
	assert(w.bodies[1].f.alive and w.bodies[1].root.Position.Magnitude < 5)
end)

local function bossWorld()
	local w = world({})
	local CF, V = w.env.CFrame, w.env.Vector3
	w.parts.BossSpawn = { CFrame = CF.new(0, 0, 0), Position = V.new(0, 0, 0) }
	w.parts.BossArena = { CFrame = CF.new(0, 0, 0), Position = V.new(0, 0, 0), GetAttribute = function() return 45 end }
	w.parts.BossGate = { CFrame = CF.new(-45, 0, 0), Position = V.new(-45, 0, 0), Size = V.new(2, 20, 14), Transparency = 1, SetAttribute = function() end }
	return w
end
s.test("Hallvard: sleeps, wakes, fights in two phases, leaves openings", function()
	local w = bossWorld()
	local p = w.player(-20, 0)
	w.BossAI.reset()
	assert(w.BossAI.waiting()) assert(w.BossAI.inside(p.root.Position))
	assert(not w.BossAI.inside(w.env.Vector3.new(-43, 0, 0)), "not inside the gate itself")
	w.run(5)
	s.equal(#w.hits, 0)
	w.BossAI.engage()
	s.equal(w.parts.BossGate.CanCollide, true)
	local boss = w.bodies[2].f
	local seen, busy, frames = {}, 0, 0
	local function watch()
		frames += 1
		if boss.state == "Attack" then
			seen[boss.moveId] = true
			busy += 1
		end
	end
	w.run(60, watch)
	s.equal(seen.BossGrief, nil) assert(seen.BossSweep and seen.BossReturn and seen.BossSlam, "phase one moves")
	print(`    phase 1: {#w.hits} hits a minute, attacking {math.floor(busy / frames * 100)}% of the time`)
	local before = #w.hits
	boss.hp = 400
	busy, frames = 0, 0
	w.run(60, watch)
	s.equal(boss.model.attributes.Phase, 2) assert(seen.BossGrief, "grief")
	print(`    phase 2: {#w.hits - before} hits a minute, attacking {math.floor(busy / frames * 100)}% of the time`)
end)
s.test("Hallvard: death opens the gate and is told once; reset makes him whole", function()
	local w = bossWorld()
	local told = 0
	w.BossAI.onSlain = function() told += 1 end
	w.player(-20, 0)
	w.BossAI.reset() w.BossAI.engage()
	w.run(5)
	w.BossAI.reset()
	assert(w.BossAI.waiting()) s.equal(w.parts.BossGate.CanCollide, false)
	s.equal(w.bodies[2].f.hp, w.require("ReplicatedStorage/Saltgrave/Config").Enemies.Hallvard.health) s.equal(w.bodies[2].f.model.attributes.Phase, 1)
	w.BossAI.engage()
	w.Combat.kill(w.bodies[2].f, "x")
	s.equal(told, 1) s.equal(w.parts.BossGate.CanCollide, false) assert(not w.BossAI.waiting() and not w.BossAI.engaged())
	w.run(14)
	s.equal(#w.bodies, 1)
end)

local function canvasWorld(x, z)
	local w = bossWorld()
	local p = w.player(x, z)
	w.BossAI.reset("Canvas") w.BossAI.engage()
	return w, p, w.bodies[2]
end
s.test("Canvas: a quiet player is lost after two seconds and he searches; a loud one is found", function()
	local w, p, b = canvasWorld(-24, 0)
	w.run(1.5)
	s.equal(b.f.model.attributes.Searching, nil, "he heard the gate")
	w.run(3)
	s.equal(b.f.model.attributes.Searching, true)
	-- walking is quiet
	p.root.AssemblyLinearVelocity = w.env.Vector3.new(11, 0, 0)
	w.run(2)
	s.equal(b.f.model.attributes.Searching, true)
	for _, act in { "Light", "Dodge", "Drink", "Run" } do
		p.root.AssemblyLinearVelocity = w.env.Vector3.new(0, 0, 0)
		p.stamina, p.drinks = 90, 3
		w.run(6)
		s.equal(b.f.model.attributes.Searching, true, "quiet before " .. act)
		if act == "Run" then p.root.AssemblyLinearVelocity = w.env.Vector3.new(19, 0, 0) else w.Combat.request(p, act, 1) end
		local found = false
		w.run(2.5, function() found = found or b.f.model.attributes.Searching == false end)
		assert(found, act .. " was not heard")
	end
end)
s.test("Canvas: he turns to where the sound was, not to where they went", function()
	local w, p, b = canvasWorld(-20, 0)
	w.run(8)
	b.root.CFrame = w.env.CFrame.new(0, 3, 0)
	p.root.CFrame = w.env.CFrame.new(0, 3, 18)
	w.Combat.request(p, "Dodge", 1)
	w.run(0.1)
	p.root.CFrame = w.env.CFrame.new(18, 3, 0)
	w.run(1.7)
	local look = b.root.CFrame.LookVector
	assert(look.Z > 0.6, `looks along {look}`)
end)
s.test("Canvas: fights in two phases, searches without wandering off, and the sealed gate holds", function()
	local w, p, b = canvasWorld(-20, 0)
	local seen, far, n = {}, 0, 0
	local function watch()
		n += 1
		if b.f.state == "Attack" then seen[b.f.moveId] = true end
		far = math.max(far, b.root.Position.Magnitude)
	end
	local function loud() watch() if n % 45 == 0 then p.stamina = 90 w.Combat.request(p, "Light", n) end end
	w.run(60, loud)
	assert(seen.CanvasSwing and seen.CanvasBack and seen.CanvasSlam and not seen.CanvasEmbers, "phase one moves")
	print(`    Canvas, loud player: {#w.hits} blows landed a minute`)
	b.f.hp = 480
	w.run(5, loud)
	s.equal(b.f.model.attributes.Phase, 2) s.equal(b.f.model.attributes.Burning, true) assert(seen.CanvasEmbers, "embers open phase two")
	local before = #w.hits
	w.run(60, watch)
	print(`    Canvas, silent player: {#w.hits - before} blows landed a minute`)
	assert(far < 45, `went {far}`) assert(seen.CanvasDrag)
	local told = nil
	w.BossAI.onSlain = function(kind) told = kind end
	w.Combat.kill(b.f, "x")
	s.equal(told, "Canvas") s.equal(w.parts.BossGate.CanCollide, false)
	w.BossAI.remove() w.BossAI.seal(true)
	s.equal(w.parts.BossGate.CanCollide, true)
	w.BossAI.seal(false)
	s.equal(w.parts.BossGate.CanCollide, false) s.equal(w.parts.BossGate.Transparency, 1)
end)
s.done()
