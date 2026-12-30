--!strict
-- The eye and the light: exposure that adapts, focus that racks, shafts that thin when looked along,
-- fires that will not hold still, and colour that leaves when the blood does.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local FxFeel = require(script.Parent.FxFeel)
local FxPool = require(script.Parent.FxPool)
local LockPoint = require(script.Parent.LockOn)

local FxLight = {}

local playing = false
local target: Model? = nil

function FxLight.setPlaying(on: boolean)
	playing = on
end

function FxLight.setTarget(model: Model?)
	target = model
end

local function approach(from: number, to: number, rate: number, dt: number): number
	return from + (to - from) * (1 - math.exp(-rate * dt))
end

-- Exposure -----------------------------------------------------------------
local baseExposure, exposure = 0, 0
local sky, nextSky = 1, 0
local skyParams = RaycastParams.new()
skyParams.FilterType = Enum.RaycastFilterType.Exclude
skyParams.IgnoreWater = true
local SKY_RAYS = {
	Vector3.new(0, 90, 0), Vector3.new(50, 75, 0), Vector3.new(-50, 75, 0), Vector3.new(0, 75, 50), Vector3.new(0, 75, -50),
}

function FxLight.sky(): number
	return sky
end

local function stepExposure(at: Vector3, now: number, dt: number)
	if now >= nextSky then
		nextSky = now + 0.25
		local skip: { Instance } = CollectionService:GetTagged("Combatant")
		table.insert(skip, FxPool.folder())
		skyParams.FilterDescendantsInstances = skip
		local open = 0
		for _, ray in SKY_RAYS do
			if not Workspace:Raycast(at, ray, skyParams) then
				open += 1
			end
		end
		sky = open / #SKY_RAYS
	end
	-- Quick to flinch from light, slow to find its way in the dark.
	local want = baseExposure + (1 - sky) * 0.5
	exposure = approach(exposure, want, if want < exposure then 1.6 else 0.7, dt)
	if math.abs(Lighting.ExposureCompensation - exposure) > 0.004 then
		Lighting.ExposureCompensation = exposure
	end
end

-- Focus --------------------------------------------------------------------
local dof: DepthOfFieldEffect? = nil
local restFar, restNear = 0.16, 0
local focusAt, focusWide, farBlur, nearBlur = 36, 48, 0.16, 0
local shotDistance, nextShot = 30, 0
local shotParams = RaycastParams.new()
shotParams.FilterType = Enum.RaycastFilterType.Exclude

local function stepFocus(cf: CFrame, now: number, dt: number)
	local effect = dof
	if not effect then
		return
	end
	local at, wide, far, near, rate = 36, 48, restFar, restNear, 2.2
	if playing then
		local t = target
		if t and t.PrimaryPart then
			at = math.clamp((LockPoint.point(t) - cf.Position).Magnitude, 8, 80)
			wide = math.max(16, at * 0.8)
			far = restFar + 0.08
		end
	else
		-- In a scene the middle of the picture is what matters.
		if now >= nextShot then
			nextShot = now + 0.15
			shotParams.FilterDescendantsInstances = { FxPool.folder() }
			local hit = Workspace:Spherecast(cf.Position, 0.5, cf.LookVector * 160, shotParams)
			shotDistance = if hit then math.max(hit.Distance, 3) else 120
		end
		at = shotDistance
		wide = at * 0.45 + 5
		far, near, rate = 0.32, 0.12, 3
	end
	focusAt = approach(focusAt, at, rate, dt)
	focusWide = approach(focusWide, wide, rate, dt)
	farBlur = approach(farBlur, far, rate, dt)
	nearBlur = approach(nearBlur, near, rate, dt)
	effect.FocusDistance, effect.InFocusRadius = focusAt, focusWide
	effect.FarIntensity, effect.NearIntensity = farBlur, nearBlur
end

-- Shafts -------------------------------------------------------------------
type Shaft = { beam: Beam, base: NumberSequence, step: number, strength: number }
local shafts: { [Beam]: Shaft } = {}
local nextShaft = 0
local SHAFT_STEPS = 16

local function addShaft(inst: Instance)
	local found: { Instance } = if inst:IsA("Beam") then { inst } else inst:GetDescendants()
	for _, b in found do
		if b:IsA("Beam") and not shafts[b] then
			shafts[b] = { beam = b, base = b.Transparency, step = -1, strength = 0 }
			b.Destroying:Once(function()
				shafts[b] = nil
			end)
		end
	end
end

local function stepShafts(cf: CFrame, now: number, dt: number)
	if now < nextShaft then
		return
	end
	nextShaft = now + 0.07
	for _, s in shafts do
		local a, b = s.beam.Attachment0, s.beam.Attachment1
		if not a or not b then
			continue
		end
		local from, to = a.WorldPosition, b.WorldPosition
		local along = to - from
		if along.Magnitude < 0.1 then
			continue
		end
		-- Closest point of the shaft to the eye.
		local k = math.clamp((cf.Position - from):Dot(along) / along:Dot(along), 0, 1)
		local gap = from + along * k - cf.Position
		local distance = gap.Magnitude
		local want = 0
		if distance < 190 then
			local sight = if distance > 0.1 then gap.Unit else cf.LookVector
			-- Looking along a beam shows it is flat, so it goes. Standing in it shows its edge, so it goes too.
			local across = 1 - math.abs(sight:Dot(along.Unit)) ^ 2
			local into = 0.55 + 0.45 * math.clamp(sight:Dot(Vector3.new(0.345, 0, -0.894)), 0, 1)
			want = across * into * math.clamp((distance - 3) / 10, 0, 1) * math.clamp((190 - distance) / 60, 0, 1)
			want *= 0.88 + 0.12 * math.noise(now * 0.13, from.X * 0.1, from.Z * 0.1)
		end
		s.strength = approach(s.strength, want, 4, 0.07)
		local step = math.floor(s.strength * SHAFT_STEPS + 0.5)
		if step ~= s.step then
			s.step = step
			local keys = {}
			for _, key in s.base.Keypoints do
				table.insert(keys, NumberSequenceKeypoint.new(key.Time, 1 - (1 - key.Value) * step / SHAFT_STEPS))
			end
			s.beam.Transparency = NumberSequence.new(keys)
			s.beam.Enabled = step > 0
		end
	end
end

-- Fires --------------------------------------------------------------------
type Flame = { light: PointLight | SpotLight, brightness: number, range: number, seed: number }
local flames: { [Instance]: Flame } = {}
local embers: { [Instance]: ParticleEmitter } = {}
local nextScan = 0

local function scanFires()
	local world = Workspace:FindFirstChild("World")
	local places: { Instance } = {}
	for _, inst in CollectionService:GetTagged("Shorefire") do
		if inst:IsDescendantOf(Workspace) then
			table.insert(places, inst)
			-- Embers that leave the fire and ride the wind.
			local hearth = if inst:IsA("Model") then inst.PrimaryPart else nil
			if hearth and not embers[hearth] then
				local e = FxPool.emitter(hearth, FxPool.Speck)
				e.Name = "ClientEmbers"
				e.EmissionDirection = Enum.NormalId.Top
				e.Color = ColorSequence.new(Color3.fromRGB(255, 176, 98), Color3.fromRGB(150, 48, 22))
				e.Size = FxPool.fade({ { 0, 0.06 }, { 0.7, 0.045 }, { 1, 0 } })
				e.Transparency = FxPool.fade({ { 0, 1 }, { 0.08, 0 }, { 0.7, 0.25 }, { 1, 1 } })
				e.Lifetime, e.Speed = NumberRange.new(2.5, 5.5), NumberRange.new(2, 5)
				e.SpreadAngle, e.Drag, e.WindAffectsDrag = Vector2.new(26, 26), 0.6, true
				e.Acceleration = Vector3.new(0, 1.1, 0)
				e.LightEmission, e.LightInfluence, e.Brightness = 1, 0, 2.5
				e.Rate, e.Enabled = 7, true
				embers[hearth] = e
				hearth.Destroying:Once(function()
					embers[hearth] = nil
				end)
			end
		end
	end
	local lights = world and world:FindFirstChild("Lights")
	if lights then
		table.insert(places, lights)
	end
	local props = world and world:FindFirstChild("Props")
	if props then
		table.insert(places, props)
	end
	for _, place in places do
		for _, d in place:GetDescendants() do
			if (d:IsA("PointLight") or d:IsA("SpotLight")) and d.Name ~= "Fill" and not flames[d] then
				flames[d] = { light = d, brightness = d.Brightness, range = d.Range, seed = math.random() * 500 }
				d.Destroying:Once(function()
					flames[d] = nil
				end)
			end
		end
	end
end

local function stepFires(at: Vector3, now: number)
	for _, f in flames do
		local host = f.light.Parent
		local place = if host and host:IsA("BasePart") then host.Position elseif host and host:IsA("Attachment") then host.WorldPosition else at
		if (place - at).Magnitude < 130 then
			local slow, fast = math.noise(now * 1.7, f.seed), math.noise(now * 7.3, f.seed + 40)
			local k = 1 + slow * 0.22 + fast * 0.16
			f.light.Brightness = f.brightness * k
			f.light.Range = f.range * (1 + slow * 0.06)
		end
	end
end

-- Grade --------------------------------------------------------------------
local grade: ColorCorrectionEffect? = nil
local baseSaturation, baseContrast, baseBrightness, baseTint = 0, 0, 0, Color3.new(1, 1, 1)
local weak = 0
local graded = false

local function stepGrade(now: number, dt: number)
	local g = grade
	if not g then
		return
	end
	local body = Players.LocalPlayer.Character
	local want = 0
	if body and playing then
		local hp, most = body:GetAttribute("HP"), body:GetAttribute("MaxHP")
		if typeof(hp) == "number" and typeof(most) == "number" and most > 0 then
			want = math.clamp((0.38 - hp / most) / 0.38, 0, 1)
		end
	end
	weak = approach(weak, want, 2.5, dt)
	local pain = FxFeel.pain()
	if weak < 0.004 and pain < 0.01 then
		if graded then
			graded = false
			g.Saturation, g.Contrast, g.Brightness, g.TintColor = baseSaturation, baseContrast, baseBrightness, baseTint
		end
		return
	end
	graded = true
	local beat = math.max(0, math.sin(now * 5.2)) ^ 6 * weak
	g.Saturation = baseSaturation - weak * 0.5 - pain * 0.22
	g.Contrast = baseContrast + weak * 0.1 + beat * 0.03
	g.Brightness = baseBrightness - weak * 0.035 - pain * 0.05 - beat * 0.012
	g.TintColor = baseTint:Lerp(Color3.fromRGB(222, 196, 192), math.clamp(weak * 0.6 + pain * 0.35, 0, 1))
end

function FxLight.start()
	baseExposure = Lighting.ExposureCompensation
	exposure = baseExposure

	local effect = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if effect then
		restFar, restNear = effect.FarIntensity, effect.NearIntensity
	else
		effect = Instance.new("DepthOfFieldEffect")
		effect.Name = "DoF"
		effect.Parent = Lighting
	end
	dof = effect

	local g = Lighting:FindFirstChild("Grade")
	if not g or not g:IsA("ColorCorrectionEffect") then
		local new = Instance.new("ColorCorrectionEffect")
		new.Name = "Grade"
		new.Parent = Lighting
		g = new
	end
	if g and g:IsA("ColorCorrectionEffect") then
		grade = g
		baseSaturation, baseContrast, baseBrightness, baseTint = g.Saturation, g.Contrast, g.Brightness, g.TintColor
	end

	Workspace:GetAttributeChangedSignal("Chapter"):Connect(function()
		-- The old world's lights are gone from here. Find the new ones at once, and again as more arrive.
		table.clear(shafts)
		table.clear(flames)
		table.clear(embers)
		for _, inst in CollectionService:GetTagged("LightShaft") do
			addShaft(inst)
		end
		nextScan = 0
	end)
	CollectionService:GetInstanceAddedSignal("LightShaft"):Connect(addShaft)
	for _, inst in CollectionService:GetTagged("LightShaft") do
		addShaft(inst)
	end
end

function FxLight.update(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local cf, now = camera.CFrame, os.clock()
	if now >= nextScan then
		nextScan = now + 5
		scanFires()
	end
	stepExposure(cf.Position, now, dt)
	stepFocus(cf, now, dt)
	stepShafts(cf, now, dt)
	stepFires(cf.Position, now)
	stepGrade(now, dt)
end

return FxLight
