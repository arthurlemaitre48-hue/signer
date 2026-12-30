--!strict
-- The cold: driven snow, layered mist, breath, prints that fill in, spray at the waterline.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Saltgrave.Config)
local FxCombat = require(script.Parent.FxCombat)
local FxFeel = require(script.Parent.FxFeel)
local FxPool = require(script.Parent.FxPool)
local Sfx = require(script.Parent.Parent.Sound.Sfx)

local FxWeather = {}

local seq = FxPool.fade
local snowBox: Part? = nil
local mistBox: Part? = nil
local seaBox: Part? = nil
local flakes: { [ParticleEmitter]: number } = {} -- emitter -> full rate
local nextPlace = 0

local function flake(parent: Part, size: number, rate: number, life: number, speed: number, clear: number): ParticleEmitter
	local e = FxPool.emitter(parent, FxPool.Speck)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Bottom
	e.Color = ColorSequence.new(Color3.fromRGB(226, 232, 240))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size, size * 0.4), NumberSequenceKeypoint.new(1, size, size * 0.4) })
	e.Transparency = seq({ { 0, 1 }, { 0.08, clear }, { 0.85, clear }, { 1, 1 } })
	e.Lifetime = NumberRange.new(life * 0.8, life)
	e.Speed = NumberRange.new(speed * 0.7, speed)
	e.SpreadAngle = Vector2.new(14, 14)
	e.RotSpeed = NumberRange.new(-90, 90)
	e.Drag, e.WindAffectsDrag = 0.35, true
	e.Acceleration = Vector3.new(0.6, -1.6, 0.25)
	e.LightInfluence = 0.85
	e.Rate, e.Enabled = rate, true
	flakes[e] = rate
	return e
end

local function mist(parent: Part, size: number, rate: number, life: number, clear: number, speed: number): ParticleEmitter
	local e = FxPool.emitter(parent, FxPool.Smoke)
	e.Shape = Enum.ParticleEmitterShape.Box
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	e.EmissionDirection = Enum.NormalId.Right
	e.Color = ColorSequence.new(Color3.fromRGB(184, 194, 206))
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.7, size * 0.2),
		NumberSequenceKeypoint.new(1, size * 1.3, size * 0.25),
	})
	e.Transparency = seq({ { 0, 1 }, { 0.3, clear }, { 0.65, clear }, { 1, 1 } })
	e.Lifetime = NumberRange.new(life * 0.75, life)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(8, 3)
	e.RotSpeed = NumberRange.new(-3, 3)
	e.LightInfluence, e.LightEmission = 1, 0
	e.Rate, e.Enabled = rate, true
	return e
end

-- Prints: shallow dark dishes that the snow slowly takes back.
type Print = { part: Part, born: number }
local prints: { Print } = {}
local nextPrint = 0
local PRINTS, PRINT_LIFE = 56, 24

local function getPrint(): Print
	nextPrint = nextPrint % PRINTS + 1
	local p = prints[nextPrint]
	if not p then
		local part = FxPool.speck("Print", Vector3.one)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		part.Material = Enum.Material.Snow
		p = { part = part, born = 0 }
		prints[nextPrint] = p
	end
	return p
end

function FxWeather.footstep(model: Model, side: string)
	local root = model.PrimaryPart
	local camera = Workspace.CurrentCamera
	if not root or not camera then
		return
	end
	local distance = (camera.CFrame.Position - root.Position).Magnitude
	if distance > 110 then
		return
	end
	local right = side == "Right" or side == "R" or side == "right"
	local foot = model:FindFirstChild(if right then "RightFoot" else "LeftFoot")
	local at = if foot and foot:IsA("BasePart") then foot.Position else root.Position
	local hit = FxCombat.ground(at)
	if not hit then
		return
	end
	local boss = model:GetAttribute("IsBoss") == true
	local running = model:GetAttribute("Running") == true
	local material = hit.Material
	local gain = (if running then 1.15 else 0.85) * (if model:GetAttribute("Team") == "Living" then 1 else 0.7)
	if boss then
		Sfx.play("step_giant", root)
		FxFeel.shake(0.2 * math.clamp(1 - distance / 45, 0, 1))
	end
	if material == Enum.Material.Water or hit.Position.Y < Config.SeaLevel - 0.1 then
		Sfx.play("step_water", root, gain)
		FxPool.burst("Splash", Vector3.new(at.X, math.max(hit.Position.Y, Config.SeaLevel) + 0.1, at.Z), Vector3.yAxis, if running then 6 else 3)
		return
	end
	local soft = material == Enum.Material.Snow or material == Enum.Material.Glacier or material == Enum.Material.Sand
	if material == Enum.Material.Wood or material == Enum.Material.WoodPlanks then
		Sfx.play("step_wood", root, gain)
	elseif soft or material == Enum.Material.Ground or material == Enum.Material.Mud then
		Sfx.play("step_snow", root, gain)
	else
		Sfx.play("step_stone", root, gain)
	end
	if soft and distance < 70 then
		local size = if boss then 1.6 else 1
		local p = getPrint()
		p.born = os.clock()
		p.part.Size = Vector3.new(0.62 * size, 0.09, 1.15 * size)
		p.part.Color = if material == Enum.Material.Sand then Color3.fromRGB(92, 88, 82) else Color3.fromRGB(150, 164, 184)
		local look = root.CFrame.LookVector
		local n = hit.Normal
		local along = look - n * look:Dot(n)
		p.part.CFrame = CFrame.lookAt(hit.Position, hit.Position + (if along.Magnitude > 0.05 then along else Vector3.zAxis), n)
		p.part.Transparency = 0.45
		if material ~= Enum.Material.Sand and (running or boss) then
			FxPool.burst("Powder", hit.Position, Vector3.yAxis - look * 0.5, if boss then 8 else 3)
		end
	end
end

-- Breath. Only the living have it.
type Breather = { emitter: ParticleEmitter, next: number }
local LIVING: { [string]: boolean } = { Ylva = true, Asgrim = true, Thyra = true, Orm = true, Aud = true, Guard = true }
local breathers: { [Model]: Breather } = {}

local function breathe(model: Model, now: number)
	local b = breathers[model]
	if not b then
		local head = model:FindFirstChild("Head")
		if not head or not head:IsA("BasePart") then
			return
		end
		local mouth = Instance.new("Attachment")
		mouth.Name = "ClientBreath"
		mouth.Position = Vector3.new(0, -head.Size.Y * 0.18, -head.Size.Z * 0.55)
		mouth.Parent = head
		local e = FxPool.emitter(mouth, FxPool.Smoke)
		e.Color = ColorSequence.new(Color3.fromRGB(222, 228, 236))
		e.Size = seq({ { 0, 0.12 }, { 0.4, 0.55 }, { 1, 1.1 } })
		e.Transparency = seq({ { 0, 0.9 }, { 0.2, 0.8 }, { 1, 1 } })
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.8, 1.5), NumberRange.new(1.2, 2.2), 2.2
		e.SpreadAngle = Vector2.new(9, 9)
		e.Acceleration = Vector3.new(0, 0.5, 0)
		e.LightInfluence, e.WindAffectsDrag = 1, true
		b = { emitter = e, next = now + math.random() }
		breathers[model] = b
		model.Destroying:Once(function()
			breathers[model] = nil
		end)
	end
	if now >= b.next then
		local stamina, most = model:GetAttribute("Stamina"), model:GetAttribute("MaxStamina")
		local tired = if typeof(stamina) == "number" and typeof(most) == "number" and most > 0 then 1 - stamina / most else 0
		b.next = now + 3.4 - math.clamp(tired, 0, 1) * 2.3
		b.emitter:Emit(3 + math.floor(tired * 4))
	end
end

function FxWeather.setShelter(open: number)
	-- open is how much sky there is overhead, 0..1.
	for e, rate in flakes do
		local want = rate * math.clamp(open * 1.3, 0, 1)
		if math.abs(e.Rate - want) > rate * 0.1 then
			e.Rate = want
		end
	end
end

function FxWeather.start()
	local snow = FxPool.speck("Snowfall", Vector3.new(84, 1, 84))
	flake(snow, 0.075, 260, 5.5, 9, 0.25)
	flake(snow, 0.15, 60, 5, 11, 0.45)
	snowBox = snow
	-- Mist in layers: a low one between the feet, a tall slow one behind it, a bank over the sea.
	local low = FxPool.speck("LowMist", Vector3.new(110, 1.5, 110))
	mist(low, 11, 4, 13, 0.945, 2.4)
	mist(low, 24, 2, 18, 0.955, 1.4)
	mistBox = low
	local sea = FxPool.speck("SeaMist", Vector3.new(240, 5, 60))
	mist(sea, 34, 3, 22, 0.93, 2)
	seaBox = sea
end

function FxWeather.update()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local cf = camera.CFrame
	local now = os.clock()
	if snowBox then
		-- Ahead of the eye and a little upwind, so it drives past and not away.
		local ahead = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z) * 20
		snowBox.Position = cf.Position + ahead + Vector3.new(-9, 24, -4)
	end
	if now < nextPlace then
		return
	end
	nextPlace = now + 0.4
	if mistBox then
		local flat = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z) * 34
		local hit = FxCombat.ground(cf.Position + flat)
		local y = if hit then math.max(hit.Position.Y, Config.SeaLevel) else math.max(cf.Position.Y - 6, Config.SeaLevel)
		mistBox.Position = Vector3.new(cf.Position.X + flat.X, y + 1.2, cf.Position.Z + flat.Z)
	end
	if seaBox then
		-- The sea lies toward -Z.
		seaBox.Position = Vector3.new(cf.Position.X, Config.SeaLevel + 4, math.min(cf.Position.Z - 95, -120))
	end
	for _, tag in { "Combatant", "Actor" } do
		for _, inst in CollectionService:GetTagged(tag) do
			local root = if inst:IsA("Model") then inst.PrimaryPart else nil
			if inst:IsA("Model") and root and inst:IsDescendantOf(Workspace) then
				local living = inst:GetAttribute("Team") == "Living" or inst:GetAttribute("Rig") == "Ylva" or LIVING[string.gsub(inst.Name, "^Actor_", "")] or inst:GetAttribute("Enemy") == "Guard"
				if living and inst:GetAttribute("State") ~= "Dead" and (root.Position - cf.Position).Magnitude < 60 then
					breathe(inst, now)
				end
			end
		end
	end
	for _, p in prints do
		if p.part.Transparency < 1 then
			local age = (now - p.born) / PRINT_LIFE
			p.part.Transparency = if age >= 1 then 1 else 0.45 + 0.55 * age * age
		end
	end
end

return FxWeather
