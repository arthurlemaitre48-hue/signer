--!strict
-- Turns packed mesh data into MeshPart templates with EditableMesh. One template per id and side; HeroMeshes clones them.
-- Everything may fail (the owner has not allowed the Mesh / Image APIs, memory is short): then `build` returns nil.
local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MeshCodec = require(ReplicatedStorage.Saltgrave.MeshCodec)

export type Piece = { part: MeshPart, center: Vector3, size: Vector3, tint: Color3, plain: boolean }
type Section = MeshCodec.Shape & { material: string }
type Entry = { modules: { string }, sections: { Section } }
type Detail = { bump: number, low: number, high: number, metal: number, size: number, module: string? }
type Index = { meshes: { [string]: Entry }, details: { [string]: Detail } }

local HeroForge = {}

local BUDGET = 0.004 -- seconds of work per frame
local MATERIAL: { [string]: Enum.Material } = {
	skin = Enum.Material.SmoothPlastic,
	eye = Enum.Material.SmoothPlastic,
	hair = Enum.Material.Fabric,
	wool = Enum.Material.Fabric,
	leather = Enum.Material.Leather,
	iron = Enum.Material.CorrodedMetal,
	mail = Enum.Material.CorrodedMetal,
	wood = Enum.Material.Wood,
	bark = Enum.Material.Wood,
	stone = Enum.Material.Rock,
	snow = Enum.Material.Snow,
	needle = Enum.Material.LeafyGrass,
	bone = Enum.Material.Limestone,
}

-- Set when the first refusal shows that nothing more can be built.
HeroForge.reason = nil :: string?

local folder: Instance? = nil
local index: Index? = nil
local sliceStart = 0

local function pace()
	if os.clock() - sliceStart > BUDGET then
		task.wait()
		sliceStart = os.clock()
	end
end

local function load(name: string): any
	local home = folder
	local module = if home then home:FindFirstChild(name) else nil
	assert(module and module:IsA("ModuleScript"), `no mesh data called {name}`)
	return (require :: any)(module)
end

function HeroForge.ready(): boolean
	if index then
		return true
	end
	folder = ReplicatedStorage.Saltgrave:FindFirstChild("MeshData")
	if not folder then
		return false
	end
	index = load("Index") :: Index
	return true
end

function HeroForge.knows(id: string): boolean
	return index ~= nil and index.meshes[id] ~= nil
end

-- Frozen content costs far less of the editable memory budget than a live object.
local function freeze(object: EditableMesh | EditableImage): Content
	local live = Content.fromObject(object)
	local ok, result, frozen = pcall(function(): (any, any)
		return AssetService:CreateDataModelContentAsync(live)
	end)
	if ok and result == Enum.CreateContentResult.Success and typeof(frozen) == "Content" then
		local spent: any = object
		spent:Destroy()
		return frozen
	end
	return live
end

-- Surfaces ----------------------------------------------------------------
type Look = { normal: Content?, rough: Content, metal: Content? }
local looks: { [string]: Look | false } = {}
local flats: { [number]: Content } = {}
local surfaces: { [string]: SurfaceAppearance } = {}

local function image(size: number, pixels: buffer): Content
	local made = AssetService:CreateEditableImage({ Size = Vector2.new(size, size) }) :: EditableImage?
	assert(made, "no memory left for images")
	made:WritePixelsBuffer(Vector2.zero, Vector2.new(size, size), pixels)
	return freeze(made)
end

local function flat(level: number): Content
	local byte = math.floor(level * 255 + 0.5)
	local have = flats[byte]
	if have then
		return have
	end
	local pixels = buffer.create(8 * 8 * 4)
	buffer.fill(pixels, 0, byte)
	for i = 3, 255, 4 do
		buffer.writeu8(pixels, i, 255)
	end
	local content = image(8, pixels)
	flats[byte] = content
	return content
end

local function lookOf(kind: string): Look?
	local have = looks[kind]
	if have ~= nil then
		return have or nil
	end
	local ok, look = pcall(function(): Look
		local detail = (index :: Index).details[kind]
		local metal = if detail.metal > 0 then flat(detail.metal) else nil
		if not detail.module then
			return { normal = nil, rough = flat(detail.low), metal = metal }
		end
		local height = MeshCodec.decode({ load(detail.module) }, pace)
		local normal, rough = MeshCodec.detail(height, detail.size, detail.bump, detail.low, detail.high, pace)
		return { normal = image(detail.size, normal), rough = image(detail.size, rough), metal = metal }
	end)
	looks[kind] = if ok then look else false
	return if ok then look else nil
end

-- A plain white colour map lets the tint and the vertex colours carry the picture.
local function surfaceOf(kind: string, tint: Color3): SurfaceAppearance?
	local key = `{kind}/{tint:ToHex()}`
	if surfaces[key] then
		return surfaces[key]
	end
	local look = lookOf(kind)
	if not look then
		return nil
	end
	local ok, made = pcall(function(): SurfaceAppearance
		local surface = AssetService:CreateSurfaceAppearanceAsync({
			ColorMap = flat(1),
			NormalMap = look.normal,
			RoughnessMap = look.rough,
			MetalnessMap = look.metal,
		})
		surface.Color = tint
		return surface
	end)
	if not ok then
		looks[kind] = false -- the ordinary material has to do
		return nil
	end
	surfaces[key] = made
	return made
end

-- Meshes ------------------------------------------------------------------
local function forge(data: buffer, section: Section, mirror: boolean): Piece
	local g = MeshCodec.unpack(data, section, mirror, pace)
	local n = section.vertices
	local positions: { Vector3 }, normals: { Vector3 } = {}, {}
	local uvs: { Vector2 }, colors: { Color3 }, alphas: { number } = {}, {}, table.create(n, 1)
	for i = 1, n do
		local at = (i - 1) * 12
		positions[i] = Vector3.new(buffer.readf32(g.positions, at), buffer.readf32(g.positions, at + 4), buffer.readf32(g.positions, at + 8))
		normals[i] = Vector3.new(buffer.readf32(g.normals, at), buffer.readf32(g.normals, at + 4), buffer.readf32(g.normals, at + 8))
		uvs[i] = Vector2.new(buffer.readf32(g.uvs, (i - 1) * 8), buffer.readf32(g.uvs, (i - 1) * 8 + 4))
		colors[i] = Color3.new(buffer.readf32(g.colors, at), buffer.readf32(g.colors, at + 4), buffer.readf32(g.colors, at + 8))
		if i % 1024 == 0 then
			pace()
		end
	end
	local mesh = AssetService:CreateEditableMesh() :: EditableMesh?
	assert(mesh, "no memory left for meshes")
	local ok, part = pcall(function(): MeshPart
		local vertexIds = mesh:BatchAdd(Enum.MeshAttribute.Vertex, positions)
		pace()
		local normalIds = mesh:BatchAdd(Enum.MeshAttribute.Normal, normals)
		pace()
		local uvIds = mesh:BatchAdd(Enum.MeshAttribute.UV, uvs)
		pace()
		-- Colours take a second array, the alphas; the type file does not know it yet.
		local loose: any = mesh
		local colorIds: { any } = loose:BatchAdd(Enum.MeshAttribute.Color, colors, alphas)
		pace()
		local function corners(ids: { any }): { { any } }
			local out: { { any } } = {}
			for t = 0, section.triangles - 1 do
				local at = t * 6
				out[t + 1] = {
					ids[buffer.readu16(g.triangles, at) + 1],
					ids[buffer.readu16(g.triangles, at + 2) + 1],
					ids[buffer.readu16(g.triangles, at + 4) + 1],
				}
				if t % 2048 == 2047 then
					pace()
				end
			end
			return out
		end
		local faceIds = mesh:BatchAdd(Enum.MeshAttribute.Face, corners(vertexIds))
		pace()
		for _, ids in { normalIds, uvIds, colorIds } do
			mesh:BatchSetFaceAttributes(faceIds, corners(ids))
			pace()
		end
		mesh:RemoveUnused() -- the attributes every new face was given by itself
		pace()
		local made = AssetService:CreateMeshPartAsync(freeze(mesh), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
		sliceStart = os.clock()
		return made
	end)
	if not ok then
		mesh:Destroy()
		error(part, 0)
	end
	local tint = Color3.new(section.tint[1], section.tint[2], section.tint[3])
	part.Name = "HeroPiece"
	part.Color = tint
	part.Material = MATERIAL[section.material] or Enum.Material.SmoothPlastic
	part.Massless = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	-- Needles are flat blades; thin snow folds over at its rim.
	part.DoubleSided = section.material == "needle" or section.material == "snow"
	local surface = surfaceOf(section.material, tint)
	if surface then
		surface:Clone().Parent = part
	end
	return {
		part = part,
		center = Vector3.new(g.center[1], g.center[2], g.center[3]),
		size = Vector3.new(section.size[1], section.size[2], section.size[3]),
		tint = tint,
		plain = surface == nil,
	}
end

-- Yields over several frames. nil when it cannot be done; `reason` then says why.
function HeroForge.build(id: string, mirror: boolean): { Piece }?
	sliceStart = os.clock()
	local pieces: { Piece } = {}
	local ok, err = pcall(function()
		local entry = (index :: Index).meshes[id]
		local texts: { string } = {}
		for _, name in entry.modules do
			table.insert(texts, load(name))
		end
		local data = MeshCodec.decode(texts, pace)
		for _, section in entry.sections do
			table.insert(pieces, forge(data, section, mirror))
			task.wait()
			sliceStart = os.clock()
		end
	end)
	if ok then
		return pieces
	end
	for _, piece in pieces do
		piece.part:Destroy()
	end
	HeroForge.reason = tostring(err)
	return nil
end

return HeroForge
