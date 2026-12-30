--!strict
-- The One in Canvas: wet sailcloth that steams where it is struck, and a basket that catches fire late.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Saltgrave.Config)
local FxFeel = require(script.Parent.FxFeel)
local FxPool = require(script.Parent.FxPool)
local Sfx = require(script.Parent.Parent.Sound.Sfx)

local FxCanvas = {}

-- The iron basket: the biggest part of the weapon that is not its handle or chain.
local function basketOf(model: Model): BasePart?
	local weapon = model:FindFirstChild("Weapon")
	if not weapon then
		return nil
	end
	local named = weapon:FindFirstChild("Basket", true)
	if named and named:IsA("BasePart") then
		return named
	end
	local best: BasePart? = nil
	local size = 0
	for _, d in weapon:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Shaft" and not string.find(d.Name, "^Link") and not string.find(d.Name, "Chain") then
			local volume = d.Size.X * d.Size.Y * d.Size.Z
			if volume > size then
				best, size = d, volume
			end
		end
	end
	local shaft = weapon:FindFirstChild("Shaft")
	return best or (if shaft and shaft:IsA("BasePart") then shaft else nil)
end

type Fire = { at: Attachment,  flame: ParticleEmitter, embers: ParticleEmitter, light: PointLight, seed: number }
local fires: { [Model]: Fire } = {}

local function build(model: Model, basket: BasePart): Fire
	local at = Instance.new("Attachment")
	at.Name = "ClientBasketFire"
	at.Parent = basket
	local reach = math.clamp(math.max(basket.Size.X, basket.Size.Z), 1.2, 3.5)
	local flame = FxPool.emitter(at, FxPool.Flame)
	flame.EmissionDirection = Enum.NormalId.Top
	flame.Color = ColorSequence.new(Color3.fromRGB(255, 196, 120), Color3.fromRGB(206, 84, 34))
	flame.Size = FxPool.fade({ { 0, reach * 0.55 }, { 0.3, reach * 0.8 }, { 1, 0.1 } })
	flame.Transparency = FxPool.fade({ { 0, 0.8 }, { 0.15, 0.25 }, { 0.6, 0.5 }, { 1, 1 } })
	flame.Lifetime, flame.Speed = NumberRange.new(0.35, 0.75), NumberRange.new(3, 6)
	flame.SpreadAngle, flame.Acceleration = Vector2.new(16, 16), Vector3.new(0, 7, 0)
	flame.LightEmission, flame.LightInfluence, flame.Rate = 0.9, 0, 46
	local embers = FxPool.emitter(at, FxPool.Speck)
	FxPool.shape("Embers", embers)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Rate = 18
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 148, 72)
	light.Range, light.Brightness, light.Shadows = 26, 0, true
	light.Parent = at
	model.Destroying:Once(function()
		fires[model] = nil
	end)
	return { at = at, flame = flame, embers = embers, light = light, seed = math.random() * 500 }
end

-- Called a few times a second for as long as he is about.
function FxCanvas.kindle(model: Model, second: boolean)
	local f = fires[model]
	local lit = second and model:GetAttribute("State") ~= "Dead"
	if lit and not f then
		local basket = basketOf(model)
		if not basket then
			return
		end
		f = build(model, basket)
		fires[model] = f
		Sfx.play("basket_catch", basket)
		FxPool.burst("Embers", basket.Position, Vector3.yAxis, 40)
		FxFeel.shake(0.35)
	end
	if f then
		f.flame.Enabled, f.embers.Enabled = lit, lit
	end
end

-- Every frame: fire does not hold still, and it stretches when it is swung.
function FxCanvas.update(dt: number)
	local now = os.clock()
	for model, f in fires do
		if not model:IsDescendantOf(Workspace) then
			fires[model] = nil
			continue
		end
		-- However the basket hangs, fire goes up, from the coals and not from the ring.
		local basket = f.at.Parent
		if basket and basket:IsA("BasePart") then
			f.at.WorldCFrame = CFrame.new(basket.Position)
		end
		local want = if f.flame.Enabled then 3.4 * (1 + math.noise(now * 6, f.seed) * 0.35 + math.noise(now * 1.7, f.seed + 9) * 0.25) else 0
		f.light.Brightness += (want - f.light.Brightness) * (1 - math.exp(-9 * dt))
		f.light.Enabled = f.light.Brightness > 0.03
	end
end

local ringParts: { ParticleEmitter } = {}
local ringPoints: { Attachment } = {}
local RING = 24

local function ringHost()
	if #ringPoints > 0 then
		return
	end
	local host = FxPool.speck("EmberRing")
	host.Position = Vector3.zero
	for _ = 1, RING do
		local at = Instance.new("Attachment")
		at.Parent = host
		local e = FxPool.emitter(at, FxPool.Speck)
		FxPool.shape("Embers", e)
		e.EmissionDirection = Enum.NormalId.Top
		table.insert(ringPoints, at)
		table.insert(ringParts, e)
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = true

-- One circle of sparks on the ground. Before the blow it is a warning, during it the blow itself.
function FxCanvas.ring(centre: Vector3, radius: number, strong: boolean)
	ringHost()
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local hit = Workspace:Raycast(centre + Vector3.new(0, 3, 0), Vector3.new(0, -16, 0), params)
	local y = math.max(if hit then hit.Position.Y else centre.Y - 4, Config.SeaLevel)
	for i, at in ringPoints do
		local a = (i + math.random() * 0.6) / RING * math.pi * 2
		at.WorldPosition = Vector3.new(centre.X + math.cos(a) * radius, y + 0.25, centre.Z + math.sin(a) * radius)
		ringParts[i]:Emit(if strong then 4 else 1)
	end
end

function FxCanvas.burst(model: Model, root: BasePart, range: number)
	Sfx.play("ember_ring", root)
	local centre = root.Position
	task.spawn(function()
		for step = 1, 5 do
			if not model.Parent then
				return
			end
			FxCanvas.ring(centre, range * step / 5, true)
			task.wait(0.055)
		end
	end)
end

function FxCanvas.slam(model: Model, place: Vector3)
	Sfx.playAt("slam", place)
	FxPool.burst("Powder", place, Vector3.yAxis, 14)
	FxPool.burst("Grit", place, Vector3.yAxis, 14)
	FxPool.burst("Iron", place, Vector3.yAxis, 10)
	if model:GetAttribute("Phase") == 2 then
		FxPool.burst("Embers", place, Vector3.yAxis, 34)
	end
end

-- Cold cloth, warm hand: it breathes where it is struck.
function FxCanvas.steam(at: Vector3)
	FxPool.burst("Steam", at, Vector3.yAxis, 7)
	Sfx.play("steam", nil, 0.7)
end

return FxCanvas
