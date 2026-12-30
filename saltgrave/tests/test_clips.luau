-- lune run tests/test_clips.luau   (from the saltgrave folder)
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local lib = require("../tools/luau_modules")()
local solver, clips = lib.solver, lib.clips

local made = process.exec("python3", { "tools/rig_preview.py", ".cache/rigs.json", "--dump" })
assert(made.ok, made.stderr)
local data = serde.decode("json", fs.readFile(".cache/rigs.json"))
local rigs = {}
for name, r in data do
	rigs[name] = lib.rig(r)
end

local fails, checks = 0, 0
local told = {} -- one line per kind of failure
local function check(ok: boolean, what: string)
	checks += 1
	if not ok then
		fails += 1
		local short = what:gsub("@[%d%.]+", ""):gsub("%-?%d+%.%d+", "#")
		if not told[short] then print("FAIL " .. what) end
		told[short] = true
	end
end
-- Joint frames sit in part centres; `at` gives a joint's own position.
local V = Vector3 or require("@lune/roblox").Vector3
local function lowest(cf, size)
	local low = math.huge
	for _, x in { -1, 1 } do for _, y in { -1, 1 } do for _, z in { -1, 1 } do
		low = math.min(low, (cf * V.new(x * size.X / 2, y * size.Y / 2, z * size.Z / 2)).Y)
	end end end
	return low
end
-- What hits: the end of the weapon, or the foot of the basket at the end of the chain.
local function tip(rig, w)
	return if rig.lengths then w.Basket * rig.end_ else w.Handle * rig.tip
end

-- 1. Types.MoveId, Moves and clips agree.
local types = fs.readFile("src/ReplicatedStorage/Saltgrave/Types.luau")
local block = assert(types:match("export type MoveId =(.-)\n\n"))
local ids = {}
for id in block:gmatch('"(%w+)"') do
	table.insert(ids, id)
end
check(#ids >= 17, "MoveId list not found")
local moves = fs.readFile("src/ReplicatedStorage/Saltgrave/Moves.luau")
local owner = function(id: string): { { string } }
	if id:sub(1, 6) == "Draugr" then return { { "Draugr", "Axe" } } end
	if id:sub(1, 6) == "Shield" then return { { "Shieldman", "Axe" } } end
	if id:sub(1, 5) == "Guard" then return { { "Guard", "Spear" } } end
	if id:sub(1, 6) == "Canvas" then return { { "Canvas", "Chain" } } end
	if id:sub(1, 4) == "Boss" then return { { "Hallvard", "Oar" } } end
	return { { "Ylva", "Axe" }, { "YlvaOar", "Oar" } }
end
local JOINTS = { "Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist", "RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle" }

for _, id in ids do
	local a, b, c0 = moves:match(`{id} = move%("%w+", ([%d%.]+), ([%d%.]+), ([%d%.]+)`)
	local times = { tonumber(a), tonumber(b), tonumber(c0) }
	check(moves:find(`{id} = move%("{id}"`) ~= nil, `{id}: Moves.clip has another name`)
	for _, who in owner(id) do
		local rig = rigs[who[1]]
		local rigName = if who[1] == "YlvaOar" then "Ylva" else who[1]
		local c = clips.get(id, rigName, who[2])
		check(c ~= nil and c.kind == "move", `{id}: no move clip for {who[1]}`)
		if not c then continue end
		check(c.times[#c.times] == 3, `{id}: must end at phase 3`)
		local attack = id ~= "Dodge" and id ~= "Parry" and id ~= "Drink"
		local prevTip
		for i = 0, 60 do
			local t = i / 20
			local pose, p = lib.live(rig, rigName, id, t, times)
			local w = lib.world(rig, pose)
			for _, j in JOINTS do
				check(rig.map[j] ~= nil and pose[j] ~= nil and pose[j].X == pose[j].X, `{id}@{t}: joint {j}`)
			end
			-- Nobody sinks into the shore.
			local floor = if id == "Dodge" then -0.42 else -0.12
			for _, side in { "RightFoot", "LeftFoot" } do
				check(lowest(w[side], rig.foot) > floor * rig.dims.k, `{id}@{t} {who[1]}: {side} at {lowest(w[side], rig.foot)}`)
			end
			check(w.Head.Y > 0.25 * rig.dims.k, `{id}@{t}: head at {w.Head.Y}`)
			local e = tip(rig, w)
			if math.abs(p[42]) < 1 then
				check(e.Y > -0.15 * rig.dims.k, `{id}@{t} {who[1]}: weapon at {e.Y}`)
			end
			-- Knees bend back, elbows bend forward.
			for _, k in { "RightKnee", "LeftKnee" } do
				check(pose[k].LookVector.Y < 0.02, `{id}@{t}: {k} bends the wrong way`)
			end
			if attack and t > 1 and t <= 2 and prevTip then
				check((e - prevTip).Magnitude > 0, `{id}: weapon stands still in the hit window`)
			end
			prevTip = e
		end
		if attack and id ~= "BossGrief" and id ~= "CanvasEmbers" then
			local w = lib.world(rig, (lib.live(rig, rigName, id, 1.5, times)))
			local point = if id == "ShieldBash" then w.LeftHand.Position else tip(rig, w)
			check(point.Z < -1.6 * rig.dims.k, `{id} {who[1]}: not in front at mid active, z {point.Z}`)
			check(math.abs(point.X) < -point.Z * 0.75, `{id} {who[1]}: off to the side at mid active, x {point.X} z {point.Z}`)
			-- Readable: the weapon is up or drawn back at the end of the wait.
			local back = lib.world(rig, (lib.live(rig, rigName, id, 0.88, times)))
			if id ~= "ShieldBash" then
				check(tip(rig, back).Z > point.Z + 2 * rig.dims.k, `{id} {who[1]}: no anticipation`)
			end
		end
	end
end

-- 2. States every rig needs.
local STATES = { "Idle", "CombatIdle", "Walk", "Jog", "Block", "BlockWalk", "BlockHit", "Flinch", "Stagger", "Broken", "Dead", "Rest", "Row", "Stand", "Kneel", "LieDown", "Offer", "Talk", "Listen" }
for name, rig in rigs do
	local rigName = if name == "YlvaOar" then "Ylva" else name
	for _, s in STATES do
		local c = clips.get(s, rigName, rig.weapon)
		check(c ~= nil, `{name}: no clip {s}`)
		if not c or s == "BlockHit" or s == "Flinch" then continue end
		for i = 0, 20 do
			local t = i / 20
			local pose = lib.pose(rig, rigName, s, t)
			local w = lib.world(rig, pose)
			for _, side in { "RightFoot", "LeftFoot" } do
				local y = lowest(w[side], rig.foot)
				check(y > -0.14 * rig.dims.k, `{name} {s}@{t}: {side} sinks, {y}`)
				if c.stride == 0 and s ~= "Dead" and s ~= "Row" and s ~= "LieDown" and s ~= "Stagger" and s ~= "Broken" then
					check(y < 0.12 * rig.dims.k, `{name} {s}@{t}: {side} floats, {y}`)
				end
			end
			for _, part in { "Head", "UpperTorso", "LowerTorso" } do
				check(w[part].Y > 0.2 * rig.dims.k, `{name} {s}@{t}: {part} in the ground, {w[part].Y}`)
			end
		end
		if c.kind == "loop" then
			local a, b = solver.new(), solver.new()
			clips.sample(c, 0, a)
			clips.sample(c, 0.99999, b)
			for ch = 1, solver.Size do
				check(math.abs(a[ch] - b[ch]) < 0.05, `{name} {s}: loop jumps on channel {ch}`)
			end
		end
	end
	for _, s in { "Dead", "LieDown" } do
		if s == "Dead" and (name == "Hallvard" or name == "Canvas") then continue end -- these two kneel
		local w = lib.world(rig, (lib.pose(rig, rigName, s, 0.9999)))
		check(w.Head.Y < 1.0 * rig.dims.k and w.LowerTorso.Y < 0.8 * rig.dims.k, `{name} {s}: not lying down`)
	end
end

-- 3. A planted foot moves back exactly as fast as the body moves on: no skating, in any direction.
for name, rig in rigs do
	local rigName = if name == "YlvaOar" then "Ylva" else name
	for _, s in { "Walk", "Jog", "Run", "BlockWalk" } do
		local c = clips.get(s, rigName, rig.weapon)
		if not c then continue end
		for _, dir in { { 0, -1 }, { 1, 0 }, { -0.7071, 0.7071 } } do
			local worst, planted, reachMiss = 0, 0, 0
			local a, b = solver.new(), solver.new()
			for i = 0, 47 do
				local t, dt = i / 48, 1 / 96
				clips.sample(c, t, a)
				clips.sample(c, t + dt, b)
				solver.steer(a, dir[1], dir[2], 1)
				solver.steer(b, dir[1], dir[2], 1)
				for _, f in { 29, 35 } do
					if a[f + 1] < 0.005 and b[f + 1] < 0.005 then
						planted += 1
						local dx, dz = b[f] - a[f] + dir[1] * dt * c.stride, b[f + 2] - a[f + 2] + dir[2] * dt * c.stride
						worst = math.max(worst, math.sqrt(dx * dx + dz * dz))
					end
				end
				-- The leg really reaches the place the clip asks for.
				local out = {}
				solver.solve(a, rig.dims, out)
				local w = lib.world(rig, out)
				for n, f in { RightFoot = 29, LeftFoot = 35 } do
					if a[f + 1] < 0.005 and math.abs(a[f + 3]) < 1 then
						reachMiss = math.max(reachMiss, math.abs(lowest(w[n], rig.foot)))
					end
				end
			end
			check(planted > 10, `{name} {s}: feet never touch down`)
			check(worst < 0.06, `{name} {s} dir {dir[1]},{dir[2]}: foot skates {worst}`)
			check(reachMiss < 0.1 * rig.dims.k, `{name} {s}: leg too short for the step by {reachMiss}`)
		end
	end
end

-- 3b. Each body carries what the clips think it carries.
for name, rig in rigs do
	if name ~= "YlvaOar" then
		check(clips.weaponOf(name) == rig.weapon, `{name}: Clips.weaponOf says {clips.weaponOf(name)}`)
	end
end

-- 3c. Yielding: down on a knee, spear flat on the ground and out of the hand, head low, then the breathing loop takes over.
do
	local rig = rigs.Guard
	local w = lib.world(rig, (lib.pose(rig, "Guard", "Yield", 1)))
	local grip = w.Handle
	check(math.abs(grip.LookVector.Y) < 0.05 and grip.Y > 0 and grip.Y < 0.3, `Yield: spear not on the ground, {grip.Y}`)
	check((w.RightHand.Position - grip.Position).Magnitude > 0.8, "Yield: hand still on the spear")
	check(w.LowerTorso.Y < 1.8 and w.Head.LookVector.Y < -0.5, `Yield: not kneeling with the head low, {w.LowerTorso.Y} {w.Head.LookVector.Y}`)
	local a, b = solver.new(), solver.new()
	clips.sample(clips.get("Yield", "Guard", "Spear"), 1, a)
	clips.sample(clips.get("Yielded", "Guard", "Spear"), 0, b)
	for ch = 1, solver.Size do
		check(math.abs(a[ch] - b[ch]) < 0.01, `Yielded does not start where Yield ends, channel {ch}`)
	end
	-- Laid down slowly: the weapon never jumps.
	local last
	for i = 0, 120 do
		local at = lib.world(rig, (lib.pose(rig, "Guard", "Yield", i / 120))).Handle.Position
		check(not last or (at - last).Magnitude < 0.6, `Yield@{i / 120}: spear jumps`)
		last = at
	end
end

-- 3d. The chain: links stay joined, nothing under the ground, it comes to rest, and it survives bad frames.
do
	local rig = rigs.Canvas
	local C = require("@lune/roblox").CFrame
	local out = lib.pose(rig, "Canvas", "Stand", 0)
	local chain = solver.newChain(rig.dims.k, rig.chainRoot, rig.lengths)
	local total = 0
	for _, l in rig.lengths do total += l end
	check(total > 5 and total < 9, `chain length {total}`)
	local x = 0
	for frame = 1, 600 do
		local dt = if frame == 200 then 0.35 elseif frame % 50 == 0 then 0.1 else 1 / 60
		if frame < 300 then x += dt * 14 end
		local body = C.new(x, rig.root, 0) * C.Angles(0, math.sin(frame / 20) * (if frame < 300 then 2 else 0), 0)
		local grip = body * solver.grip(out, rig.dims)
		solver.chain(chain, grip, body.Position, 0, if frame % 90 < 20 and frame < 300 then 1 else 0, dt, out)
		local above = grip * rig.chainRoot
		for i, p in chain.at do
			check(p.X == p.X and math.abs((p - above).Magnitude - rig.lengths[i]) < 0.02, `chain frame {frame}: link {i} came apart`)
			check(p.Y > -0.35, `chain frame {frame}: link {i} at {p.Y}`)
			above = p
		end
	end
	local fast = 0
	for _, v in chain.speed do fast = math.max(fast, v.Magnitude) end
	check(fast < 3, `chain never comes to rest, {fast}`)
end

-- 4. Phases follow the move timing.
check(clips.phase(0.3, 0.6, 0.2, 0.8) == 0.5, "phase windup")
check(math.abs(clips.phase(0.7, 0.6, 0.2, 0.8) - 1.5) < 1e-6, "phase active")
check(math.abs(clips.phase(1.2, 0.6, 0.2, 0.8) - 2.5) < 1e-6, "phase recover")
check(clips.phase(0, 0, 0.36, 0.16) == 1, "phase without windup")

print(`{checks} checks, {fails} failed`)
process.exit(if fails > 0 then 1 else 0)
