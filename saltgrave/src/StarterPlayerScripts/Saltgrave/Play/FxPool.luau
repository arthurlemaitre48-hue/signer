--!strict
-- Shared bursts. A few anchored specks carry the emitters and are moved to where they are needed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local AssetIds: { [string]: string } = require(ReplicatedStorage.Saltgrave.AssetIds)

local FxPool = {}

export type Burst = "Grit" | "Water" | "Drops" | "Iron" | "Flash" | "Frost" | "Shards" | "Powder" | "Splash" | "Embers" | "Steam"

local function texture(key: string, file: string): string
	return AssetIds["tex/" .. key] or ("rbxasset://textures/particles/" .. file)
end

FxPool.Smoke = texture("particle_smoke", "smoke_main.dds")
FxPool.Flame = texture("particle_fire", "fire_main.dds")
FxPool.Speck = texture("particle_snow", "SquareParticle.png")
FxPool.Glint = texture("particle_glint", "sparkles_main.dds")

local folder: Folder? = nil

function FxPool.folder(): Folder
	local f = folder
	if f and f.Parent then
		return f
	end
	local new = Instance.new("Folder")
	new.Name = "ClientFx"
	new.Parent = Workspace
	folder = new
	return new
end

function FxPool.speck(name: string, size: Vector3?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = size or Vector3.one * 0.05
	p.Parent = FxPool.folder()
	return p
end

function FxPool.fade(points: { { number } }): NumberSequence
	local keys = {}
	for _, p in points do
		table.insert(keys, NumberSequenceKeypoint.new(p[1], p[2]))
	end
	return NumberSequence.new(keys)
end
local seq = FxPool.fade

function FxPool.emitter(parent: Instance, image: string): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = image
	e.Enabled = false
	e.Rate = 0
	e.EmissionDirection = Enum.NormalId.Front
	e.Rotation = NumberRange.new(0, 360)
	e.Parent = parent
	return e
end

-- Quiet colours only: iron, salt water, old ice.
local function shape(kind: Burst, e: ParticleEmitter)
	if kind == "Grit" then
		e.Texture = FxPool.Speck
		e.Color = ColorSequence.new(Color3.fromRGB(134, 128, 118))
		e.Size = seq({ { 0, 0.09 }, { 1, 0.04 } })
		e.Transparency = seq({ { 0, 0.1 }, { 0.7, 0.3 }, { 1, 1 } })
		e.Lifetime, e.Speed = NumberRange.new(0.3, 0.6), NumberRange.new(5, 14)
		e.SpreadAngle, e.Acceleration = Vector2.new(50, 50), Vector3.new(0, -60, 0)
		e.RotSpeed, e.LightInfluence = NumberRange.new(-300, 300), 1
	elseif kind == "Water" then
		-- What the dead have in them: sea, gone dark.
		e.Texture = FxPool.Smoke
		e.Color = ColorSequence.new(Color3.fromRGB(38, 20, 20), Color3.fromRGB(20, 18, 21))
		e.Size = seq({ { 0, 0.25 }, { 0.4, 0.8 }, { 1, 1.25 } })
		e.Transparency = seq({ { 0, 0.45 }, { 0.4, 0.72 }, { 1, 1 } })
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.28, 0.5), NumberRange.new(4, 9), 3
		e.SpreadAngle, e.Acceleration = Vector2.new(32, 32), Vector3.new(0, -14, 0)
		e.LightInfluence = 1
	elseif kind == "Drops" then
		e.Texture = FxPool.Speck
		e.Color = ColorSequence.new(Color3.fromRGB(46, 20, 20))
		e.Size = seq({ { 0, 0.08 }, { 1, 0.05 } })
		e.Squash = seq({ { 0, 1.2 }, { 1, 0.4 } })
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Rotation = NumberRange.new(0)
		e.Transparency = seq({ { 0, 0.05 }, { 0.8, 0.2 }, { 1, 1 } })
		e.Lifetime, e.Speed = NumberRange.new(0.3, 0.55), NumberRange.new(7, 16)
		e.SpreadAngle, e.Acceleration = Vector2.new(34, 34), Vector3.new(0, -70, 0)
		e.LightInfluence = 1
	elseif kind == "Iron" then
		e.Texture = FxPool.Speck
		e.Color = ColorSequence.new(Color3.fromRGB(255, 214, 160), Color3.fromRGB(196, 98, 44))
		e.Size = seq({ { 0, 0.05 }, { 1, 0.015 } })
		e.Squash = seq({ { 0, 2.6 }, { 1, 1 } })
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Rotation = NumberRange.new(0)
		e.Transparency = seq({ { 0, 0 }, { 0.6, 0.2 }, { 1, 1 } })
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.1, 0.3), NumberRange.new(12, 30), 4
		e.SpreadAngle, e.Acceleration = Vector2.new(62, 62), Vector3.new(0, -40, 0)
		e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, 3
	elseif kind == "Flash" then
		e.Texture = FxPool.Glint
		e.Color = ColorSequence.new(Color3.fromRGB(255, 238, 214))
		e.Size = seq({ { 0, 0.7 }, { 0.3, 1.5 }, { 1, 0.2 } })
		e.Transparency = seq({ { 0, 0.25 }, { 1, 1 } })
		e.Lifetime, e.Speed = NumberRange.new(0.09), NumberRange.new(0)
		e.LightEmission, e.LightInfluence, e.Brightness, e.ZOffset = 1, 0, 2, 0.6
	elseif kind == "Frost" then
		e.Texture = FxPool.Smoke
		e.Color = ColorSequence.new(Color3.fromRGB(190, 206, 214))
		e.Size = seq({ { 0, 0.8 }, { 1, 3.4 } })
		e.Transparency = seq({ { 0, 0.8 }, { 0.25, 0.76 }, { 1, 1 } })
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.7, 1.4), NumberRange.new(2, 6), 2.5
		e.SpreadAngle, e.Acceleration = Vector2.new(40, 40), Vector3.new(0, 1, 0)
		e.RotSpeed, e.LightInfluence = NumberRange.new(-25, 25), 1
	elseif kind == "Shards" then
		e.Texture = FxPool.Speck
		e.Color = ColorSequence.new(Color3.fromRGB(202, 218, 226))
		e.Size = seq({ { 0, 0.13 }, { 1, 0.05 } })
		e.Transparency = seq({ { 0, 0.1 }, { 0.75, 0.3 }, { 1, 1 } })
		e.Lifetime, e.Speed = NumberRange.new(0.4, 0.9), NumberRange.new(8, 20)
		e.SpreadAngle, e.Acceleration = Vector2.new(28, 28), Vector3.new(0, -50, 0)
		e.RotSpeed, e.LightInfluence = NumberRange.new(-400, 400), 0.8
	elseif kind == "Powder" then
		e.Texture = FxPool.Smoke
		e.Color = ColorSequence.new(Color3.fromRGB(214, 220, 228))
		e.Size = seq({ { 0, 0.3 }, { 1, 1.1 } })
		e.Transparency = seq({ { 0, 0.72 }, { 1, 1 } })
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.3, 0.7), NumberRange.new(1, 3), 3
		e.SpreadAngle, e.Acceleration = Vector2.new(60, 60), Vector3.new(0, -3, 0)
		e.LightInfluence, e.WindAffectsDrag = 1, true
	elseif kind == "Embers" then
		e.Texture = FxPool.Speck
		e.Color = ColorSequence.new(Color3.fromRGB(255, 176, 98), Color3.fromRGB(150, 48, 22))
		e.Size = seq({ { 0, 0.1 }, { 0.7, 0.06 }, { 1, 0 } })
		e.Transparency = seq({ { 0, 0 }, { 0.7, 0.2 }, { 1, 1 } })
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.5, 1.4), NumberRange.new(4, 13), 1.6
		e.SpreadAngle, e.Acceleration = Vector2.new(34, 34), Vector3.new(0, -5, 0)
		e.LightEmission, e.LightInfluence, e.Brightness, e.WindAffectsDrag = 1, 0, 2.5, true
	elseif kind == "Steam" then
		e.Texture = FxPool.Smoke
		e.Color = ColorSequence.new(Color3.fromRGB(214, 220, 224))
		e.Size = seq({ { 0, 0.4 }, { 1, 2.4 } })
		e.Transparency = seq({ { 0, 0.62 }, { 0.3, 0.74 }, { 1, 1 } })
		e.Lifetime, e.Speed, e.Drag = NumberRange.new(0.7, 1.3), NumberRange.new(2, 5), 2
		e.SpreadAngle, e.Acceleration = Vector2.new(26, 26), Vector3.new(0, 2.5, 0)
		e.RotSpeed, e.LightInfluence, e.WindAffectsDrag = NumberRange.new(-20, 20), 1, true
	else
		e.Texture = FxPool.Smoke
		e.Color = ColorSequence.new(Color3.fromRGB(176, 188, 194))
		e.Size = seq({ { 0, 0.2 }, { 1, 0.9 } })
		e.Transparency = seq({ { 0, 0.5 }, { 1, 1 } })
		e.Lifetime, e.Speed = NumberRange.new(0.3, 0.6), NumberRange.new(4, 9)
		e.SpreadAngle, e.Acceleration = Vector2.new(24, 24), Vector3.new(0, -32, 0)
		e.LightInfluence = 1
	end
end
FxPool.shape = shape

type Slot = { part: Part, emitter: ParticleEmitter }
local slots: { [string]: { Slot } } = {}
local turn: { [string]: number } = {}
local PER_KIND = 5

function FxPool.burst(kind: Burst, at: Vector3, direction: Vector3, count: number)
	local list = slots[kind]
	if not list then
		list = {}
		slots[kind] = list
		turn[kind] = 0
	end
	local i = turn[kind] % PER_KIND + 1
	turn[kind] = i
	local slot = list[i]
	if not slot then
		local part = FxPool.speck("Burst" .. kind)
		local emitter = FxPool.emitter(part, FxPool.Speck)
		shape(kind, emitter)
		slot = { part = part, emitter = emitter }
		list[i] = slot
	end
	local d = if direction.Magnitude > 0.01 then direction.Unit else Vector3.yAxis
	-- lookAt has no answer for straight up.
	local up = if math.abs(d.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
	slot.part.CFrame = CFrame.lookAt(at, at + d, up)
	slot.emitter:Emit(count)
end

return FxPool
