--!strict
--!native
--!optimize 2
-- Unpacks the sculpted meshes that builder/meshes.py wrote as text. No Roblox API here, so it runs in tests.
local MeshCodec = {}

export type Shape = {
	vertices: number,
	triangles: number,
	offset: number,
	center: { number },
	size: { number },
	tint: { number },
	long: number, -- axis (0 x, 1 y, 2 z) the texture's v follows
	scale: number, -- texture tiles per stud
}
-- Buffers of f32, except `triangles`: u16, three 0-based vertex numbers each.
export type Geometry = {
	positions: buffer, -- xyz, around the middle of the section
	normals: buffer, -- xyz
	uvs: buffer, -- uv
	colors: buffer, -- rgb, to be multiplied with the section's tint
	triangles: buffer,
	center: { number },
}
-- Called now and then during long loops; may yield.
export type Pace = () -> ()

local SIXTY_FOUR = buffer.create(256)
for i = 1, 64 do
	buffer.writeu8(SIXTY_FOUR, string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i), i - 1)
end

local function still() end

-- Joins base64 texts into one buffer. Every text but the last must be whole groups of three bytes.
function MeshCodec.decode(texts: { string }, pace: Pace?): buffer
	local wait_ = pace or still
	local total = 0
	for _, t in texts do
		assert(#t % 4 == 0, "mesh data is cut short")
		total += #t // 4 * 3
	end
	local last = texts[#texts]
	local tail = if last == nil then 0 elseif string.sub(last, -2) == "==" then 2 elseif string.sub(last, -1) == "=" then 1 else 0
	local out = buffer.create(total) -- `tail` spare bytes stay zero
	local at = 0
	for _, t in texts do
		local src = buffer.fromstring(t)
		for i = 0, #t - 4, 4 do
			local word = bit32.bor(
				bit32.lshift(buffer.readu8(SIXTY_FOUR, buffer.readu8(src, i)), 18),
				bit32.lshift(buffer.readu8(SIXTY_FOUR, buffer.readu8(src, i + 1)), 12),
				bit32.lshift(buffer.readu8(SIXTY_FOUR, buffer.readu8(src, i + 2)), 6),
				buffer.readu8(SIXTY_FOUR, buffer.readu8(src, i + 3))
			)
			buffer.writeu8(out, at, bit32.rshift(word, 16))
			buffer.writeu8(out, at + 1, bit32.band(bit32.rshift(word, 8), 255))
			buffer.writeu8(out, at + 2, bit32.band(word, 255))
			at += 3
			if i % 16384 == 0 then
				wait_()
			end
		end
	end
	if tail == 0 then
		return out
	end
	local exact = buffer.create(total - tail)
	buffer.copy(exact, 0, out, 0, total - tail)
	return exact
end

-- One section. `mirror` flips it left to right: x, normals, texture and winding.
function MeshCodec.unpack(data: buffer, shape: Shape, mirror: boolean?, pace: Pace?): Geometry
	local wait_ = pace or still
	local n = shape.vertices
	local octAt = shape.offset
	local chartAt = octAt + n * 2
	local colAt = chartAt + n
	local at = colAt + n * 2
	local positions, normals = buffer.create(n * 12), buffer.create(n * 12)
	local uvs, colors = buffer.create(n * 8), buffer.create(n * 12)
	local side = if mirror then -1 else 1
	-- Box mapping: for each of the six sides, which coordinate is u, which is v, and which way u runs.
	local uAxis, vAxis, uSign = {}, {}, {}
	for chart = 0, 5 do
		local axis = chart // 2
		local v = if shape.long ~= axis then shape.long elseif axis ~= 1 then 1 else 2
		local u = 3 - axis - v
		uAxis[chart + 1], vAxis[chart + 1] = u + 1, v + 1
		uSign[chart + 1] = (if (v - u) % 3 == 1 then 1 else -1) * (if chart % 2 == 1 then 1 else -1)
	end
	local step = { 0, 0, 0 }
	local place = { 0, 0, 0 }
	for i = 0, n - 1 do
		local q = i * 12
		for axis = 1, 3 do
			local code, shift = 0, 0
			repeat
				local byte = buffer.readu8(data, at)
				at += 1
				code += bit32.lshift(bit32.band(byte, 127), shift)
				shift += 7
			until byte < 128
			step[axis] += if code % 2 == 1 then -(code + 1) // 2 else code // 2
			place[axis] = (step[axis] / 4095 - 0.5) * shape.size[axis]
			buffer.writef32(positions, q + axis * 4 - 4, place[axis])
		end
		-- octahedron back to a sphere
		local x = buffer.readu8(data, octAt + i * 2) / 255 * 2 - 1
		local y = buffer.readu8(data, octAt + i * 2 + 1) / 255 * 2 - 1
		local z = 1 - math.abs(x) - math.abs(y)
		if z < 0 then
			x += if x >= 0 then z else -z
			y += if y >= 0 then z else -z
		end
		local k = 1 / math.sqrt(x * x + y * y + z * z)
		buffer.writef32(normals, q, side * x * k)
		buffer.writef32(normals, q + 4, y * k)
		buffer.writef32(normals, q + 8, z * k)
		local chart = buffer.readu8(data, chartAt + i) + 1
		local u, v = uAxis[chart], vAxis[chart]
		buffer.writef32(uvs, i * 8, side * uSign[chart] * (place[u] + shape.center[u]) * shape.scale)
		buffer.writef32(uvs, i * 8 + 4, -(place[v] + shape.center[v]) * shape.scale)
		if mirror then
			buffer.writef32(positions, q, -place[1])
		end
		local packed = buffer.readu16(data, colAt + i * 2)
		buffer.writef32(colors, q, bit32.rshift(packed, 11) / 31)
		buffer.writef32(colors, q + 4, bit32.band(bit32.rshift(packed, 5), 63) / 63)
		buffer.writef32(colors, q + 8, bit32.band(packed, 31) / 31)
		if i % 512 == 511 then
			wait_()
		end
	end
	local triangles = buffer.create(shape.triangles * 6)
	local high = 0
	for i = 0, shape.triangles * 3 - 1 do
		local code, shift = 0, 0
		repeat
			local byte = buffer.readu8(data, at)
			at += 1
			code += bit32.lshift(bit32.band(byte, 127), shift)
			shift += 7
		until byte < 128
		local v = high - code
		if code == 0 then
			high += 1
		end
		local corner = i % 3
		if mirror and corner > 0 then
			corner = 3 - corner
		end
		buffer.writeu16(triangles, (i - i % 3 + corner) * 2, v)
		if i % 4096 == 4095 then
			wait_()
		end
	end
	assert(high == n, "mesh data does not add up")
	return {
		positions = positions,
		normals = normals,
		uvs = uvs,
		colors = colors,
		triangles = triangles,
		center = { side * shape.center[1], shape.center[2], shape.center[3] },
	}
end

-- Height map (one byte a pixel, wraps) -> RGBA normal map (OpenGL style) and RGBA roughness map.
function MeshCodec.detail(height: buffer, n: number, bump: number, low: number, high: number, pace: Pace?): (buffer, buffer)
	local wait_ = pace or still
	local normal, rough = buffer.create(n * n * 4), buffer.create(n * n * 4)
	local half = bump / 255 / 2
	for y = 0, n - 1 do
		local row, up, down = y * n, ((y - 1) % n) * n, ((y + 1) % n) * n
		for x = 0, n - 1 do
			local dx = (buffer.readu8(height, row + (x + 1) % n) - buffer.readu8(height, row + (x - 1) % n)) * half
			local dy = (buffer.readu8(height, down + x) - buffer.readu8(height, up + x)) * half
			local k = 127 / math.sqrt(dx * dx + dy * dy + 1)
			local at = (row + x) * 4
			buffer.writeu8(normal, at, math.floor(127.5 - dx * k))
			buffer.writeu8(normal, at + 1, math.floor(127.5 + dy * k))
			buffer.writeu8(normal, at + 2, math.floor(127.5 + k))
			buffer.writeu8(normal, at + 3, 255)
			local r = math.floor((low + (high - low) * buffer.readu8(height, row + x) / 255) * 255 + 0.5)
			buffer.writeu8(rough, at, r)
			buffer.writeu8(rough, at + 1, r)
			buffer.writeu8(rough, at + 2, r)
			buffer.writeu8(rough, at + 3, 255)
		end
		if y % 16 == 15 then
			wait_()
		end
	end
	return normal, rough
end

return MeshCodec
