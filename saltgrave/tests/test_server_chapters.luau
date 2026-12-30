-- Chapter rules, the terrain swap voxel by voxel, and Stage with stand-in folders.
local loader = require("./loader")
local s = loader.suite("chapters")
local rbx = require("@lune/roblox")

local C = loader.new().require("ServerScriptService/Saltgrave/Chapters")
s.test("fires know their chapter; unknown ones wake in the first", function()
	s.equal(C.ofFire("Landing"), 1) s.equal(C.ofFire("Ternholt"), 2) s.equal(C.ofFire(""), 1) s.equal(C.ofFire("x"), 1)
	s.equal(C.homeFire(2, { "Landing", "Kaldvik", "Ternholt" }), "Ternholt")
	s.equal(C.homeFire(2, { "AudsFarm", "Ternholt" }), "AudsFarm") s.equal(C.homeFire(2, { "Landing" }), nil)
end)
s.test("a choice belongs to its talk, is made once and opens the right gate", function()
	local f = {}
	s.equal(C.finishTalk("Asgrim", nil, f), "Refused") s.equal(C.finishTalk("Asgrim", "burn", f), "Refused")
	s.equal(C.finishTalk("Signe", "keep", f), "Refused") s.equal(C.finishTalk("Aud", "carry", f), "Refused") s.equal(next(f), nil)
	s.equal(C.talkId("Asgrim", f), "Asgrim") s.equal(C.finishTalk("Asgrim", "carry", f), "Heard") s.equal(C.talkId("Asgrim", f), "AsgrimAgain")
	s.equal(C.finishTalk("Asgrim", "keep", f), "Refused") s.equal(C.finishTalk("Asgrim", nil, f), "Again")
	s.equal(table.concat(C.openHalls(f), ","), "Hollowness")
	C.finishTalk("Thyra", "keep", f) assert(not C.allHeard(f)) C.finishTalk("Orm", "carry", f) assert(C.allHeard(f))
	s.equal(table.concat(C.openHalls(f), ","), "Kaldvik,Hollowness")
	s.equal(C.finishTalk("Aud", nil, f), "Heard")
end)
s.test("the written talks offer exactly the choices the server takes", function()
	local fs = require("@lune/fs")
	if not fs.isFile(loader.root .. "/ReplicatedStorage/Saltgrave/Content/Talks.luau") then return end
	local T = loader.new().require("ReplicatedStorage/Saltgrave/Content/Talks")
	for _, name in { "Asgrim", "Thyra", "Orm", "Aud" } do
		local ids = T.choices(name)
		s.equal(#ids, if C.Jarls[name] then 2 else 0) s.equal(#T.choices(name .. "Again"), 0)
		for _, id in ids do s.equal(C.finishTalk(name, id, {}), "Heard") end
		assert(T.get(name, {}, 1) and T.get(name .. "Again", { [name:lower()] = true }, 1))
	end
end)
s.test("contradicting flags are settled", function()
	local f = { orm_kept = true, orm_carried = true, thyra = true, ending2 = true, redsocks = true }
	C.repair(f)
	s.equal(f.orm, true) s.equal(f.orm_carried, nil) s.equal(f.thyra, nil) s.equal(f.ending2, nil) s.equal(f.redsocks, nil)
end)

local function base64(text)
	local abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	local out = {}
	for i = 1, #text, 3 do
		local a, b, c = string.byte(text, i, i + 2)
		local n = a * 65536 + (b or 0) * 256 + (c or 0)
		for k = 3, 0, -1 do
			local v = n // 64 ^ k % 64
			table.insert(out, if (k == 0 and not c) or (k == 1 and not b) then "=" else string.sub(abc, v + 1, v + 1))
		end
	end
	return table.concat(out)
end
-- One block of 32 x 32 columns with a plain height.
local function ground(height)
	local n = 32
	local raw = buffer.create(n * n * 3)
	for i = 0, n * n - 1 do buffer.writeu16(raw, i * 2, (height + 40) * 100) end
	return {
		columns = n, cell = 4, origin = -64, heightOffset = 40, heightScale = 100,
		materials = { { material = rbx.Enum.Material.Snow, color = rbx.Color3.new() } }, chunks = { base64(buffer.tostring(raw)) },
	}
end

local function place(refuseChannels, low)
	local voxels, log = {}, { clears = 0, waits = 0 }
	local function folder(name, kids)
		local f = { Name = name, kids = kids or {}, attrs = {} }
		function f.FindFirstChild(_, n) return if f.kids[n] then f.kids[n] else (function() for _, k in f.kids do if k.Name == n and k.Parent == f then return k end end return nil end)() end
		function f.SetAttribute(_, k, v) f.attrs[k] = v end
		function f.GetAttribute(_, k) return f.attrs[k] end
		return f
	end
	local terrain = folder("Terrain")
	terrain.Clear = function() log.clears += 1 end
	terrain.SetMaterialColor = function() end
	terrain.FindFirstChildOfClass = function() return {} end
	terrain.FillBlock = function() end
	local function write(region, f)
		local from = region.CFrame.Position - region.Size / 2
		local size = region.Size / 4
		for x = 1, size.X do for y = 1, size.Y do for z = 1, size.Z do
			voxels[`{from.X / 4 + x},{from.Y / 4 + y},{from.Z / 4 + z}`] = f(x, y, z)
		end end end
	end
	terrain.WriteVoxelChannels = function(_, region, _, ch)
		if refuseChannels then error("no channels") end
		write(region, function(x, y, z) return if ch.SolidOccupancy[x][y][z] > 0 then "solid" elseif ch.LiquidOccupancy[x][y][z] > 0 then "water" else nil end)
	end
	terrain.WriteVoxels = function(_, region, _, mat, occ)
		write(region, function(x, y, z) return if occ[x][y][z] == 0 then nil elseif mat[x][y][z] == rbx.Enum.Material.Water then "water" else "solid" end)
	end
	local sources = { TerrainData = ground(20), TerrainDataHalls = low or ground(6) }
	local shared = folder("Saltgrave")
	for name in sources do shared.kids[name] = { Name = name, IsA = function() return true end } end
	local ws, storage = folder("Workspace"), folder("ServerStorage")
	local shore, halls, worlds = folder("World"), folder("Halls"), folder("Worlds")
	shore.Parent, halls.Parent = ws, worlds
	ws.kids = { shore, halls } storage.kids = { Worlds = worlds } worlds.kids = { shore, halls }
	ws.Terrain = terrain
	local resets = { n = 0 }
	local w = loader.new({
		services = { ReplicatedStorage = folder("ReplicatedStorage", { Saltgrave = shared }), ServerStorage = storage, Lighting = { GetAttribute = function() return nil end } },
		modules = { ["ServerScriptService/Saltgrave/WorldMap"] = { reset = function() resets.n += 1 end } },
		env = { workspace = ws, warn = function(m) table.insert(log, m) end, task = { wait = function() log.waits += 1 if log.onWait then log.onWait() end end },
			Region3 = { new = rbx.Region3.new }, Instance = { new = function() return folder("new") end } },
	})
	local inner = w.env.require
	w.env.require = function(t) return if t.Name and sources[t.Name] and t.IsA then sources[t.Name] else inner(t) end
	local function at(y) return voxels[`{1},{(y + 40) // 4 + 1 - 10},{1}`] end
	return { Stage = w.require("ServerScriptService/Saltgrave/World/Stage"), at = at, ws = ws, shore = shore, halls = halls, worlds = worlds, log = log, resets = resets }
end
for _, refuse in { false, true } do
	s.test(`swap: the old hill is gone, the sea is back ({if refuse then "WriteVoxels" else "channels"})`, function()
		local p = place(refuse)
		p.Stage.start()
		s.equal(p.ws.attrs.Chapter, 1) s.equal(p.at(17), "solid") s.equal(p.at(25), nil)
		local cleared = false
		assert(p.Stage.open(2, function() cleared = true return true end) and cleared)
		s.equal(p.at(17), nil, "old hill") s.equal(p.at(9), nil) s.equal(p.at(1), "solid")
		s.equal(p.ws.attrs.Chapter, 2) s.equal(p.halls.Parent, p.ws) s.equal(p.halls.Name, "World") s.equal(p.shore.Name, "Shore") s.equal(p.shore.Parent, p.worlds)
		s.equal(p.resets.n, 1) s.equal(p.log.clears, 1, "one clear at the start only")
		assert(p.Stage.open(1, function() return true end)) s.equal(p.at(17), "solid") s.equal(p.shore.Name, "World")
	end)
end
s.test("swap: called off, broken data, and no second swap inside the first", function()
	local p = place(false)
	p.Stage.start()
	assert(not p.Stage.open(2, function() return false end)) s.equal(p.shore.Parent, p.ws)
	local seen = nil
	p.log.onWait = function() seen = p.Stage.busy() end
	assert(p.Stage.open(2, function() return true end)) s.equal(seen, true) s.equal(p.Stage.busy(), false)
	local bad = ground(6)
	bad.chunks = { "AAAA" }
	p = place(false, bad)
	p.Stage.start()
	assert(not p.Stage.open(2, function() return true end))
	s.equal(p.shore.Parent, p.ws) s.equal(p.at(17), "solid") s.equal(p.Stage.current(), 1) s.equal(p.Stage.busy(), false)
	p.halls.Parent = nil
	assert(not p.Stage.has(2))
end)
s.done()
