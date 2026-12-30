--!strict
-- The toll someone lost, lying where they fell. Only its owner can take it.
local CollectionService = game:GetService("CollectionService")
local Types = require(game:GetService("ReplicatedStorage").Saltgrave.Types)
local WorldMap = require(script.Parent.WorldMap)

local DropToll = {}

local heaps: { [number]: BasePart } = {}

function DropToll.hide(userId: number)
	local heap = heaps[userId]
	heaps[userId] = nil
	if heap then
		heap:Destroy()
	end
end

-- Shows what the profile says: one heap or none.
function DropToll.show(userId: number, c: Types.Character?)
	DropToll.hide(userId)
	local d = if c then c.dropped else nil
	if not d then
		return
	end
	local at = Vector3.new(d.x, d.y, d.z)
	local ground = WorldMap.ground(at, 20)
	local part = Instance.new("Part")
	part.Name = "DroppedToll"
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(0.7, 0.7, 0.7)
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(196, 170, 112)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Position = (if ground then ground else at) + Vector3.new(0, 1.1, 0)
	part:SetAttribute("Owner", userId)
	part:SetAttribute("Toll", d.toll)
	part:SetAttribute("InteractId", "toll")
	local light = Instance.new("PointLight")
	light.Color = part.Color
	light.Range = 12
	light.Brightness = 1.4
	light.Shadows = true
	light.Parent = part
	CollectionService:AddTag(part, "DroppedToll")
	part.Parent = workspace
	heaps[userId] = part
end

function DropToll.position(userId: number): Vector3?
	local heap = heaps[userId]
	return if heap then heap.Position else nil
end

return DropToll
