--!strict
-- Writes a chapter's ground into Terrain from its generated data module. Safe to call twice.
-- A second chapter overwrites the first block by block, up to the higher of the two.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

type Layer = { material: Enum.Material, color: Color3 }
type Data = {
	columns: number,
	cell: number,
	origin: number,
	heightOffset: number,
	heightScale: number,
	materials: { Layer },
	chunks: { string },
}

type Grid<T> = { { { T } } }

local TerrainLoader = {}

local BLOCK = 32 -- columns per side in one write
local FLOOR = -40 -- lowest stud written, on the voxel grid
local SEA = 0
local FAR_SEA = 1280 -- the water goes on this far, past the map
local DONE = "SaltgraveTerrain"

local running = false
local tops: { [number]: number } = {} -- how high each block has been written

-- "A".."Z" "a".."z" "0".."9" "+" "/" -> 0..63
local SIXBIT: { [number]: number } = {}
do
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for i = 1, #alphabet do
		SIXBIT[string.byte(alphabet, i)] = i - 1
	end
end

-- Each chunk is whole base64 on its own; only the last one may be padded.
local function decode(chunks: { string }): buffer
	local total = 0
	for _, s in chunks do
		local pad = if string.sub(s, -2) == "==" then 2 elseif string.sub(s, -1) == "=" then 1 else 0
		total += #s // 4 * 3 - pad
	end
	local out = buffer.create(total)
	local at = 0
	for _, s in chunks do
		for i = 1, #s, 4 do
			local a, b, c, d = string.byte(s, i, i + 3)
			local n = bit32.bor(
				bit32.lshift(SIXBIT[a], 18),
				bit32.lshift(SIXBIT[b], 12),
				bit32.lshift(SIXBIT[c] or 0, 6),
				SIXBIT[d] or 0
			)
			for shift = 16, 0, -8 do
				if at < total then
					buffer.writeu8(out, at, bit32.band(bit32.rshift(n, shift), 255))
					at += 1
				end
			end
		end
	end
	return out
end

local function numbers(nx: number, ny: number, nz: number): Grid<number>
	local out: Grid<number> = {}
	for x = 1, nx do
		local plane: { { number } } = {}
		for y = 1, ny do
			plane[y] = table.create(nz, 0)
		end
		out[x] = plane
	end
	return out
end

local function air(nx: number, ny: number, nz: number): Grid<Enum.Material>
	local out: Grid<Enum.Material> = {}
	for x = 1, nx do
		local plane: { { Enum.Material } } = {}
		for y = 1, ny do
			plane[y] = table.create(nz, Enum.Material.Air)
		end
		out[x] = plane
	end
	return out
end

type Ready = { data: Data, raw: buffer }
local prepared: { [string]: Ready } = {}

local function writeGround(terrain: Terrain, ready: Ready)
	local raw, data = ready.raw, ready.data
	local n, cell = data.columns, data.cell
	local function heightAt(ix: number, iz: number): number
		return buffer.readu16(raw, (iz * n + ix) * 2) / data.heightScale - data.heightOffset
	end

	-- With channels a shore voxel can hold rock and water at once. If the engine refuses, the
	-- older call is used for every block: one material per voxel, water fills what is mostly empty.
	local channels = true

	for bx = 0, n - 1, BLOCK do
		for bz = 0, n - 1, BLOCK do
			local top = SEA
			for ix = bx, bx + BLOCK - 1 do
				for iz = bz, bz + BLOCK - 1 do
					top = math.max(top, heightAt(ix, iz))
				end
			end
			-- Air goes wherever the last chapter stood higher.
			local block = bz * n + bx
			local high = math.max(top, tops[block] or top)
			tops[block] = high
			local ny = math.ceil((high - FLOOR) / cell) + 1
			local solids = air(BLOCK, ny, BLOCK)
			local fill = numbers(BLOCK, ny, BLOCK)
			local water = numbers(BLOCK, ny, BLOCK)
			for x = 1, BLOCK do
				for z = 1, BLOCK do
					local ix, iz = bx + x - 1, bz + z - 1
					local h = heightAt(ix, iz)
					local material = data.materials[buffer.readu8(raw, n * n * 2 + iz * n + ix) + 1].material
					for y = 1, ny do
						local base = FLOOR + (y - 1) * cell
						local amount = math.clamp((h - base) / cell, 0, 1)
						if amount > 1 / 256 then
							solids[x][y][z] = material
							fill[x][y][z] = amount
						end
						if base < SEA and amount < 1 then
							water[x][y][z] = 1
						end
					end
				end
			end
			local from = Vector3.new(data.origin + bx * cell, FLOOR, data.origin + bz * cell)
			local region = Region3.new(from, from + Vector3.new(BLOCK, ny, BLOCK) * cell)
			if channels then
				local ok, why = pcall(function()
					terrain:WriteVoxelChannels(region, cell, { SolidMaterial = solids, SolidOccupancy = fill, LiquidOccupancy = water })
				end)
				if not ok then
					warn(`[Saltgrave] WriteVoxelChannels: {why}. Using WriteVoxels.`)
					channels = false
				end
			end
			if not channels then
				for x = 1, BLOCK do
					for y = 1, ny do
						for z = 1, BLOCK do
							if water[x][y][z] > 0 and fill[x][y][z] < 0.5 then
								solids[x][y][z] = Enum.Material.Water
								fill[x][y][z] = 1
							end
						end
					end
				end
				terrain:WriteVoxels(region, cell, solids, fill)
			end
			tops[block] = top
			task.wait()
		end
	end
end

-- Open water beyond the map, so the horizon is sea and not an edge.
local function writeFarSea(terrain: Terrain, half: number)
	local size = 256
	for x = -FAR_SEA, FAR_SEA - size, size do
		for z = -FAR_SEA, -size, size do
			local onMap = x >= -half and x < half and z >= -half
			if not onMap then
				local mid = Vector3.new(x + size / 2, 0, z + size / 2)
				terrain:FillBlock(CFrame.new(mid.X, SEA - 8, mid.Z), Vector3.new(size, 16, size), Enum.Material.Water)
				terrain:FillBlock(CFrame.new(mid.X, SEA - 20, mid.Z), Vector3.new(size, 8, size), Enum.Material.Mud)
				task.wait()
			end
		end
	end
end

local function dress(terrain: Terrain, data: Data)
	for _, layer in data.materials do
		terrain:SetMaterialColor(layer.material, layer.color)
	end
	terrain.WaterColor = Color3.fromRGB(26, 44, 54)
	terrain.WaterReflectance = 0.85
	terrain.WaterTransparency = 0.35
	terrain.WaterWaveSize = 0.22
	terrain.WaterWaveSpeed = 9
	terrain.Decoration = false
	local clouds = terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.62
	clouds.Density = 0.5
	clouds.Color = Color3.fromRGB(168, 176, 190)
	clouds.Parent = terrain
end

-- The build says where the sun should stand. Clock and latitude are searched for if it does not.
local function alignSun()
	local wanted = Lighting:GetAttribute("SunDirection")
	if typeof(wanted) ~= "Vector3" then
		return
	end
	local want = wanted.Unit
	local function score(): number
		return Lighting:GetSunDirection():Dot(want)
	end
	local clock, latitude, best = Lighting.ClockTime, Lighting.GeographicLatitude, score()
	if best > 0.995 then
		return
	end
	local function try(c: number, l: number)
		Lighting.ClockTime = c
		Lighting.GeographicLatitude = l
		local s = score()
		if s > best then
			clock, latitude, best = c, l, s
		end
	end
	for c = 5, 19, 0.5 do
		for l = -88, 88, 4 do
			try(c, l)
		end
	end
	local c0, l0 = clock, latitude
	for c = c0 - 0.5, c0 + 0.5, 0.1 do
		for l = l0 - 4, l0 + 4, 1 do
			try(c, l)
		end
	end
	Lighting.ClockTime = clock
	Lighting.GeographicLatitude = latitude
end

-- Reads and checks a data module without touching the ground. Errors when it is missing or damaged.
function TerrainLoader.prepare(name: string): Ready
	local known = prepared[name]
	if known then
		return known
	end
	local shared = ReplicatedStorage:FindFirstChild("Saltgrave")
	local module = if shared then shared:FindFirstChild(name) else nil
	if not (module and module:IsA("ModuleScript")) then
		error(`[Saltgrave] {name} is missing. Build the place with build.py.`, 0)
	end
	local data = (require :: any)(module) :: Data
	local raw = decode(data.chunks)
	assert(buffer.len(raw) == data.columns * data.columns * 3, `{name} has the wrong size`)
	local ready = { data = data, raw = raw }
	prepared[name] = ready
	return ready
end

-- Yields until this ground stands. The caller keeps everyone off it meanwhile.
function TerrainLoader.load(name: string)
	local terrain = workspace.Terrain
	while running do
		task.wait()
	end
	if terrain:GetAttribute(DONE) == name then
		return
	end
	local ready = TerrainLoader.prepare(name)
	local first = terrain:GetAttribute(DONE) == nil
	running = true
	local ok, why = pcall(function()
		-- Unset until it is whole, so that a failed write is done again.
		terrain:SetAttribute(DONE, "")
		if first then
			alignSun()
			terrain:Clear()
		end
		dress(terrain, ready.data)
		writeGround(terrain, ready)
		if first then
			writeFarSea(terrain, -ready.data.origin)
		end
	end)
	running = false
	if not ok then
		error(`[Saltgrave] terrain failed: {why}`, 0)
	end
	terrain:SetAttribute(DONE, name)
end

return TerrainLoader
