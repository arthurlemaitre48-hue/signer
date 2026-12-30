--!strict
-- Finds places in Workspace.World and answers questions about its geometry.
local CollectionService = game:GetService("CollectionService")
local Chapters = require(script.Parent.Chapters)

local WorldMap = {}

local function world(): Instance?
	return workspace:FindFirstChild("World")
end

local function child(name: string): Instance?
	local w = world()
	return if w then w:FindFirstChild(name) else nil
end

function WorldMap.markerPart(name: string): BasePart?
	local markers = child("Markers")
	local part = if markers then markers:FindFirstChild(name) else nil
	if part and part:IsA("BasePart") then
		return part
	end
	return nil
end

function WorldMap.marker(name: string): CFrame
	local part = WorldMap.markerPart(name)
	if part then
		return part.CFrame
	end
	warn(`[Saltgrave] marker {name} is missing`)
	return CFrame.new(0, 12, 0)
end

-- halls: the halls whose road has its extra guards.
function WorldMap.enemyMarkers(halls: { string }?): { BasePart }
	local out: { BasePart } = {}
	local markers = child("Markers")
	if markers then
		for _, m in markers:GetChildren() do
			if m:IsA("BasePart") and (m.Name:match("^Enemy_") or (halls and table.find(halls, m.Name:match("^Extra_(.+)_%d+$") or ""))) then
				table.insert(out, m)
			end
		end
	end
	return out
end

export type Fire = { id: string, title: string, position: Vector3, stand: CFrame }

function WorldMap.fire(id: string): Fire?
	for _, model in CollectionService:GetTagged("Shorefire") do
		if model:GetAttribute("FireId") == id and model:IsA("Model") and model:IsDescendantOf(workspace) then
			local hearth = model.PrimaryPart
			local stand = model:FindFirstChild("Stand", true)
			local pivot = if hearth then hearth.CFrame else model:GetPivot()
			local title = model:GetAttribute("Title")
			return {
				id = id,
				title = if type(title) == "string" then title else id,
				position = pivot.Position,
				stand = if stand and stand:IsA("BasePart") then stand.CFrame else pivot + Vector3.new(0, 1, 5),
			}
		end
	end
	return nil
end

-- Whose colours are worn here: what the marker says, else the hall whose fire is nearest.
function WorldMap.hallOf(marker: BasePart): string
	local said = marker:GetAttribute("Hall")
	if type(said) == "string" and table.find(Chapters.Halls, said) then
		return said
	end
	local best, nearest = Chapters.Halls[1], math.huge
	for _, hall in Chapters.Halls do
		local fire = WorldMap.fire(hall)
		if fire then
			local away = fire.position - marker.Position
			local d = math.sqrt(away.X * away.X + away.Z * away.Z)
			if d < nearest then
				best, nearest = hall, d
			end
		end
	end
	return best
end

local solid: RaycastParams? = nil

-- Another world is open: forget the old one.
function WorldMap.reset()
	solid = nil
end

-- World geometry only: never characters, markers or loose effects.
local function params(): RaycastParams
	local cached = solid
	if cached then
		return cached
	end
	local p = RaycastParams.new()
	p.FilterType = Enum.RaycastFilterType.Include
	p.IgnoreWater = true
	p.RespectCanCollide = true
	local list: { Instance } = { workspace.Terrain }
	local markers = child("Markers")
	for _, hall in Chapters.Halls do
		-- A shut hall gate stops sight, blows and feet. An open one does not collide and is ignored.
		local gate = if markers then markers:FindFirstChild(`Gate_{hall}`) else nil
		if gate then
			table.insert(list, gate)
		end
	end
	local found = 0
	for _, name in { "Props", "Fires" } do
		local folder = child(name)
		if folder then
			table.insert(list, folder)
			found += 1
		end
	end
	p.FilterDescendantsInstances = list
	if found == 2 then
		solid = p
	end
	return p
end

function WorldMap.blocked(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, params()) ~= nil
end

-- A low rock should not stop a blow: blocked only when both lines are.
function WorldMap.shielded(from: Vector3, to: Vector3): boolean
	local up = Vector3.new(0, 2.2, 0)
	return WorldMap.blocked(from, to) and WorldMap.blocked(from + up, to + up)
end

-- Ground below a point, up to depth studs down.
function WorldMap.ground(at: Vector3, depth: number): Vector3?
	local hit = workspace:Raycast(at + Vector3.new(0, 3, 0), Vector3.new(0, -depth - 3, 0), params())
	return if hit then hit.Position else nil
end

-- Lifts a spawn CFrame so that a root with this clearance stands on the ground, upright.
function WorldMap.standing(cf: CFrame, clearance: number): CFrame
	local ground = WorldMap.ground(cf.Position, 24)
	local y = if ground then ground.Y + clearance + 0.1 else cf.Position.Y + clearance
	local look = cf.LookVector
	local at = Vector3.new(cf.Position.X, y, cf.Position.Z)
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 0.01 then CFrame.lookAt(at, at + flat) else CFrame.new(at)
end

return WorldMap
