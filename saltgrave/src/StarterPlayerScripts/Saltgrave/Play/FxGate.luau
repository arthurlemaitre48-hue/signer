--!strict
-- The fog that closes the shipgrave, and the cold that comes off Hallvard once he stops holding it in.
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local FxFeel = require(script.Parent.FxFeel)
local FxPool = require(script.Parent.FxPool)
local Sfx = require(script.Parent.Parent.Sound.Sfx)

local FxGate = {}

local gate: BasePart? = nil
local wall: Part? = nil
local layers: { ParticleEmitter } = {}
local closed = false
local nextLook = 0
local colds: { [Model]: ParticleEmitter } = {}

local function layer(host: Part, size: number, rate: number, life: number, clear: number, speed: number, side: Enum.NormalId)
	local e = FxPool.emitter(host, FxPool.Smoke)
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = side
	e.Color = ColorSequence.new(Color3.fromRGB(176, 190, 202), Color3.fromRGB(150, 164, 180))
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.6, size * 0.15), NumberSequenceKeypoint.new(1, size * 1.2, size * 0.2),
	})
	e.Transparency = FxPool.fade({ { 0, 1 }, { 0.25, clear }, { 0.7, clear }, { 1, 1 } })
	e.Lifetime, e.Speed = NumberRange.new(life * 0.7, life), NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle, e.RotSpeed = Vector2.new(10, 10), NumberRange.new(-6, 6)
	e.LightInfluence, e.LightEmission = 0.9, 0.05
	e.Rate = rate
	table.insert(layers, e)
end

local function dress(part: BasePart)
	local host = FxPool.speck("GateFog", part.Size)
	host.CFrame = part.CFrame
	-- Two sheets sliding past each other, and one that climbs.
	layer(host, 5, 9, 5, 0.8, 1.6, Enum.NormalId.Right)
	layer(host, 7, 6, 7, 0.84, 1.1, Enum.NormalId.Left)
	layer(host, 4, 5, 4, 0.86, 1.8, Enum.NormalId.Top)
	wall = host
end

local function follow()
	local part = gate
	if not part then
		return
	end
	local now = part:GetAttribute("Closed") == true
	if now == closed then
		return
	end
	closed = now
	if now and not wall then
		dress(part)
	end
	for _, e in layers do
		e.Enabled = now
		if now then
			e:Emit(math.ceil(e.Rate * 1.5)) -- it should be there when she turns around
		end
	end
	if now and wall then
		Sfx.play("dodge", wall, 0.9)
	end
end

local function chill(model: Model, second: boolean)
	local e = colds[model]
	local root = model.PrimaryPart
	if second and not e and root then
		e = FxPool.emitter(root, FxPool.Smoke)
		e.Name = "ClientCold"
		e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Color = ColorSequence.new(Color3.fromRGB(184, 202, 212))
		e.Size = FxPool.fade({ { 0, 1 }, { 1, 3.2 } })
		e.Transparency = FxPool.fade({ { 0, 1 }, { 0.2, 0.84 }, { 1, 1 } })
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(1.2, 2.2), NumberRange.new(1, 2.5), 1
		e.SpreadAngle, e.RotSpeed = Vector2.new(50, 50), NumberRange.new(-15, 15)
		e.LightInfluence, e.WindAffectsDrag, e.Rate = 1, true, 12
		colds[model] = e
		model.Destroying:Once(function()
			colds[model] = nil
		end)
		FxPool.burst("Frost", root.Position, Vector3.yAxis, 12)
		FxFeel.shake(0.35)
	end
	if e then
		e.Enabled = second and model:GetAttribute("State") ~= "Dead"
	end
end

local function find()
	local world = Workspace:FindFirstChild("World")
	local markers = world and world:FindFirstChild("Markers")
	local part = markers and markers:FindFirstChild("BossGate")
	if part and part:IsA("BasePart") then
		gate = part
	end
end

function FxGate.start()
	find()
end

function FxGate.update(_dt: number)
	local now = os.clock()
	if now < nextLook then
		return
	end
	nextLook = now + 0.15
	if gate then
		follow()
	else
		find()
	end
	for _, inst in CollectionService:GetTagged("Combatant") do
		if inst:IsA("Model") and inst:GetAttribute("IsBoss") == true then
			chill(inst, inst:GetAttribute("Phase") == 2)
		end
	end
end

return FxGate
