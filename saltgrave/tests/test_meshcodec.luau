-- lune run tests/test_meshcodec.luau   (from the saltgrave folder)
-- Decodes the shipped mesh modules with the real MeshCodec and compares with what Python packed.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local serde = require("@lune/serde")

local function run(source: string, name: string): any
	return luau.load(source, { debugName = name })()
end

local made = process.exec("python3", { "tests/test_meshes.py", "--dump" })
assert(made.ok, made.stderr)
local want = serde.decode("json", fs.readFile(".cache/mesh_fixture.json"))
local Codec = run(fs.readFile("src/ReplicatedStorage/Saltgrave/MeshCodec.luau"), "MeshCodec")
local index = run(want.index, "Index")

local checks, fails = 0, 0
local function check(ok: boolean, what: string)
	checks += 1
	if not ok then
		fails += 1
		if fails < 20 then
			print("FAIL " .. what)
		end
	end
end
local function near(a: number, b: number, slack: number): boolean
	return math.abs(a - b) <= slack
end

local tail = Codec.decode({ "TWFu", "TWE=" })
check(buffer.tostring(tail) == "ManMa", "base64 with padding")
check(buffer.len(Codec.decode({})) == 0, "base64 of nothing")

local paced = 0
local function pace()
	paced += 1
end
local started = os.clock()
local meshes = 0
for id, entry in index.meshes do
	meshes += 1
	local texts = {}
	for _, name in entry.modules do
		table.insert(texts, run(want.modules[name], name))
	end
	local data = Codec.decode(texts, pace)
	for s, section in entry.sections do
		local g = Codec.unpack(data, section, false, pace)
		local m = Codec.unpack(data, section, true, pace)
		local w = want.meshes[id][s]
		for k, v in w.pick do
			for axis = 1, 3 do
				local at = v * 12 + axis * 4 - 4
				check(near(buffer.readf32(g.positions, at), w.pos[k][axis], 2e-4 * math.max(1, section.size[axis])), `{id} position`)
				check(near(buffer.readf32(g.normals, at), w.nrm[k][axis], 1e-4), `{id} normal`)
				check(near(buffer.readf32(g.colors, at), w.col[k][axis], 0.02), `{id} colour`)
				local flip = if axis == 1 then -1 else 1
				check(near(buffer.readf32(m.positions, at), flip * buffer.readf32(g.positions, at), 1e-6), `{id} mirrored position`)
				check(near(buffer.readf32(m.normals, at), flip * buffer.readf32(g.normals, at), 1e-6), `{id} mirrored normal`)
			end
			check(near(buffer.readf32(g.uvs, v * 8), w.uv[k][1], 2e-3) and near(buffer.readf32(g.uvs, v * 8 + 4), w.uv[k][2], 2e-3), `{id} uv`)
		end
		local sum = 0
		for t = 0, section.triangles - 1 do
			local a, b, c = buffer.readu16(g.triangles, t * 6), buffer.readu16(g.triangles, t * 6 + 2), buffer.readu16(g.triangles, t * 6 + 4)
			sum += a + 2 * b + 3 * c
			if buffer.readu16(m.triangles, t * 6 + 2) ~= c or buffer.readu16(m.triangles, t * 6 + 4) ~= b then
				check(false, `{id} mirrored winding`)
			end
		end
		check(sum == w.sum, `{id} triangles`)
	end
end
local seconds = os.clock() - started
check(paced > 100, "long loops never pause")

local d = want.detail
local height = Codec.decode({ run(want.modules.detail_wood, "detail_wood") })
local normal, rough = Codec.detail(height, d.n, d.bump, d.low, d.high)
for y, row in d.normal do
	for x, pixel in row do
		local at = ((y - 1) * 17 * d.n + (x - 1) * 13) * 4
		for c = 1, 3 do
			check(near(buffer.readu8(normal, at + c - 1), pixel[c], 1), "detail normal")
		end
		check(near(buffer.readu8(rough, at), d.rough[y][x], 1), "detail roughness")
	end
end

print(`{meshes} meshes, {checks} checks, {fails} failures, decoded twice in {string.format("%.2f", seconds)} s`)
if fails > 0 then
	process.exit(1)
end
