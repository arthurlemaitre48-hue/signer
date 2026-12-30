--!strict
-- The fog that closes a boss ground, the cold that comes off Hallvard once he stops holding it in,
-- and the timber gates of the halls.
local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local FxCanvas = require(script.Parent.FxCanvas)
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

-- Hall gates ---------------------------------------------------------------
-- The server takes the blocking part out of the way; the leaves follow it here.
type Leaf = { part: BasePart, shut: CFrame, hinge: CFrame, side: number, bits: { { part: BasePart, at: CFrame } } }
type Hall = { gate: Instance, model: Model, leaves: { Leaf }, amount: number, open: boolean }
local halls: { [string]: Hall } = {}
local HALLS = { "Kaldvik", "Hollowness", "Ternholt" }
local SWING, OPENED = 2.6, math.rad(104)

local function leafOf(model: Model, name: string, side: number, middle: Vector3): Leaf?
	local part = model:FindFirstChild(name, true)
	if not part or not part:IsA("BasePart") then
		return nil
	end
	-- The post is at the outer edge: the long side that lies away from the middle.
	local along = if part.Size.X >= part.Size.Z then Vector3.new(part.Size.X / 2, 0, 0) else Vector3.new(0, 0, part.Size.Z / 2)
	local a, b = part.CFrame * along, part.CFrame * -along
	local post: Vector3 = if (a - middle).Magnitude > (b - middle).Magnitude then along else -along
	local bits = {}
	for _, d in part:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(bits, { part = d, at = part.CFrame:ToObjectSpace(d.CFrame) })
		end
	end
	local pin = part:FindFirstChild("Hinge")
	if pin and pin:IsA("Attachment") then
		post = pin.Position
	end
	return { part = part, shut = part.CFrame, hinge = CFrame.new(post), side = side, bits = bits }
end

local function gateOpen(gate: Instance): boolean
	return not gate:IsDescendantOf(Workspace) or (gate:IsA("BasePart") and not gate.CanCollide)
end

local function pose(h: Hall)
	local k = h.amount
	-- Heavy at first, then its own weight carries it, and it settles against the post.
	local turned = OPENED * (k * k * (3 - 2 * k))
	for _, leaf in h.leaves do
		local at = leaf.shut * leaf.hinge * CFrame.Angles(0, turned * leaf.side, 0) * leaf.hinge:Inverse()
		leaf.part.CFrame = at
		for _, bit in leaf.bits do
			bit.part.CFrame = at * bit.at
		end
	end
end

local function findHalls()
	local world = Workspace:FindFirstChild("World")
	local markers, props = world and world:FindFirstChild("Markers"), world and world:FindFirstChild("Props")
	if not markers or not props then
		return
	end
	for _, name in HALLS do
		local gate = markers:FindFirstChild("Gate_" .. name)
		local model = props:FindFirstChild("HallGate_" .. name, true)
		if halls[name] or not gate or not model or not model:IsA("Model") then
			continue
		end
		local l, r = model:FindFirstChild("LeafL", true), model:FindFirstChild("LeafR", true)
		if l and r and l:IsA("BasePart") and r:IsA("BasePart") then
			local middle = (l.Position + r.Position) / 2
			local one, two = leafOf(model, "LeafL", 0, middle), leafOf(model, "LeafR", 0, middle)
			if one and two then
				-- Both leaves swing to the same side, square to the line between the two posts.
				local up = Vector3.yAxis
				local across = up:Cross((two.shut * two.hinge).Position - (one.shut * one.hinge).Position)
				for _, leaf in { one, two } do
					local arm = middle - (leaf.shut * leaf.hinge).Position
					leaf.side = if up:Cross(arm):Dot(across) >= 0 then 1 else -1
				end
				local open = gateOpen(gate)
				local h: Hall = { gate = gate, model = model, leaves = { one, two }, amount = if open then 1 else 0, open = open }
				halls[name] = h
				if open then
					pose(h)
				end
			end
		end
	end
end

local function swing(dt: number)
	for name, h in halls do
		if not h.model:IsDescendantOf(Workspace) then
			halls[name] = nil
			continue
		end
		local open = gateOpen(h.gate)
		if open ~= h.open then
			h.open = open
			Sfx.play("gate_timber", h.leaves[1].part)
		end
		local goal = if open then 1 else 0
		if h.amount ~= goal then
			local step = dt / SWING
			h.amount = if goal > h.amount then math.min(goal, h.amount + step) else math.max(goal, h.amount - step)
			pose(h)
		end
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

-- Another world: let go of everything that stood in the old one.
local function forget()
	gate = nil
	closed = false
	table.clear(layers)
	table.clear(halls)
	if wall then
		wall:Destroy()
		wall = nil
	end
end

function FxGate.start()
	Workspace:GetAttributeChangedSignal("Chapter"):Connect(forget)
	find()
end

function FxGate.update(dt: number)
	local now = os.clock()
	swing(dt)
	if now < nextLook then
		return
	end
	nextLook = now + 0.15
	findHalls()
	if gate and not gate:IsDescendantOf(Workspace) then
		forget()
	end
	if gate then
		follow()
	else
		find()
	end
	for _, inst in CollectionService:GetTagged("Combatant") do
		if inst:IsA("Model") and inst:GetAttribute("IsBoss") == true then
			if inst:GetAttribute("Rig") == "Canvas" then
				FxCanvas.kindle(inst, inst:GetAttribute("Phase") == 2 or inst:GetAttribute("Burning") == true)
			else
				chill(inst, inst:GetAttribute("Phase") == 2)
			end
		end
	end
end

return FxGate
