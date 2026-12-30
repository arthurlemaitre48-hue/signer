--!strict
-- Blows: what they leave in the air, and what they do to the eye. Strong, short, gone.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Saltgrave
local Moves = require(Shared.Moves)
local Net = require(Shared.Net)
local Types = require(Shared.Types)

local FxCanvas = require(script.Parent.FxCanvas)
local FxFeel = require(script.Parent.FxFeel)
local FxPool = require(script.Parent.FxPool)
local Ports = require(script.Parent.Ports)
local Sfx = require(script.Parent.Parent.Sound.Sfx)

local FxCombat = {}

type Swing = {
	model: Model,
	moveId: string,
	move: Types.Move,
	started: number, -- os.clock
	speed: number,
	trail: Trail?,
	swung: boolean,
	landed: boolean,
	pulse: number,
}

local swings: { [Model]: Swing } = {}
local trails: { [Instance]: Trail } = {} -- keyed by TrailA
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

local function isLocal(model: Model): boolean
	return Players.LocalPlayer.Character == model
end

function FxCombat.ground(at: Vector3): RaycastResult?
	local skip: { Instance } = CollectionService:GetTagged("Combatant")
	table.insert(skip, FxPool.folder())
	groundParams.FilterDescendantsInstances = skip
	return Workspace:Raycast(at + Vector3.new(0, 4, 0), Vector3.new(0, -16, 0), groundParams)
end

local function trailOf(model: Model): Trail?
	local a = model:FindFirstChild("TrailA", true)
	local b = model:FindFirstChild("TrailB", true)
	if not a or not b or not a:IsA("Attachment") or not b:IsA("Attachment") then
		return nil
	end
	local old = trails[a]
	if old and old.Parent then
		return old
	end
	local t = Instance.new("Trail")
	t.Name = "ClientTrail"
	t.Attachment0, t.Attachment1 = a, b
	t.Color = ColorSequence.new(Color3.fromRGB(196, 202, 206), Color3.fromRGB(120, 128, 134))
	t.Transparency = FxPool.fade({ { 0, 0.74 }, { 0.5, 0.88 }, { 1, 1 } })
	t.Lifetime = if model:GetAttribute("IsBoss") == true then 0.2 else 0.13
	t.LightEmission, t.LightInfluence = 0.1, 1
	t.WidthScale = FxPool.fade({ { 0, 1 }, { 1, 0.7 } })
	t.MinLength = 0.05
	t.Enabled = false
	t.Parent = a.Parent
	trails[a] = t
	a.Destroying:Once(function()
		trails[a] = nil
	end)
	return t
end

local function stop(model: Model)
	local s = swings[model]
	if s then
		if s.trail then
			s.trail.Enabled = false
		end
		swings[model] = nil
	end
end

local function start(model: Model, moveId: string, speed: number, elapsed: number)
	stop(model)
	local move = Moves[moveId]
	if not move or move.damage <= 0 then
		return
	end
	swings[model] = {
		model = model, moveId = moveId, move = move, started = os.clock() - elapsed, speed = speed,
		trail = trailOf(model), swung = false, landed = false, pulse = 0,
	}
end

-- The local body is shown from prediction, not from what the server sends back later.
function FxCombat.localMove(moveId: string?, speed: number)
	local model = Players.LocalPlayer.Character
	if model then
		if moveId then
			start(model, moveId, speed, 0)
			if moveId == "Drink" then
				Sfx.play("drink", model.PrimaryPart)
			end
		else
			stop(model)
		end
	end
end

-- Twenty points on a circle, laid on the ground, that breathe frost together.
type Ring = { points: { Attachment }, mist: { ParticleEmitter }, shards: { ParticleEmitter } }
local ring: Ring? = nil
local RING = 22

local function getRing(): Ring
	local r = ring
	if r then
		return r
	end
	local host = FxPool.speck("FrostRing")
	host.Position = Vector3.zero
	local new: Ring = { points = {}, mist = {}, shards = {} }
	for i = 1, RING do
		local at = Instance.new("Attachment")
		at.Parent = host
		table.insert(new.points, at)
		local mist = FxPool.emitter(at, FxPool.Smoke)
		FxPool.shape("Frost", mist)
		mist.EmissionDirection = Enum.NormalId.Top
		table.insert(new.mist, mist)
		local shards = FxPool.emitter(at, FxPool.Speck)
		FxPool.shape("Shards", shards)
		shards.EmissionDirection = Enum.NormalId.Top
		table.insert(new.shards, shards)
	end
	ring = new
	return new
end

local function layRing(centre: Vector3, radius: number, mist: number, shards: number)
	local r = getRing()
	local hit = FxCombat.ground(centre)
	local y = if hit then hit.Position.Y else centre.Y - 3
	for i, at in r.points do
		local a = (i + math.random() * 0.5) / RING * math.pi * 2
		at.WorldPosition = Vector3.new(centre.X + math.cos(a) * radius, y + 0.2, centre.Z + math.sin(a) * radius)
		if mist > 0 then
			r.mist[i]:Emit(mist)
		end
		if shards > 0 then
			r.shards[i]:Emit(shards)
		end
	end
end

local function distanceTo(at: Vector3): number
	local camera = Workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - at).Magnitude else 1000
end

local function grief(model: Model, root: BasePart, range: number)
	Sfx.play("frost_ring", root)
	FxFeel.shake(0.75 * math.clamp(1 - (distanceTo(root.Position) - 20) / 80, 0, 1))
	local centre = root.Position
	for step = 1, 5 do
		if not model.Parent then
			return
		end
		layRing(centre, range * step / 5, 1, 2)
		task.wait(0.055)
	end
end

function FxCombat.update()
	local now = os.clock()
	for model, s in swings do
		local root = model.PrimaryPart
		if not root or not model:IsDescendantOf(Workspace) then
			swings[model] = nil
			continue
		end
		local t = (now - s.started) * s.speed
		local move = s.move
		if s.trail then
			s.trail.Enabled = not move.radial and t >= move.windup - 0.05 and t <= move.windup + move.active + 0.02
		end
		if move.radial and t < move.windup and now - s.pulse > 0.22 then
			-- The cold draws a line in the snow first. It is fair warning.
			s.pulse = now
			if s.moveId == "CanvasEmbers" then
				FxCanvas.ring(root.Position, move.range, false)
			else
				layRing(root.Position, move.range, 1, 0)
			end
		end
		if not s.swung and t >= move.windup - 0.07 then
			s.swung = true
			local heavy = move.poise >= 26
			Sfx.play(if heavy then "swing_heavy" else "axe_swing", root)
			if string.find(s.moveId, "^Canvas") then
				Sfx.play(if s.moveId == "CanvasDrag" then "chain_drag" else "chain_swing", root)
			end
		end
		if not s.landed and t >= move.windup + move.active * 0.6 then
			s.landed = true
			if s.moveId == "CanvasEmbers" then
				FxCanvas.burst(model, root, move.range)
				FxFeel.shake(0.75 * math.clamp(1 - (distanceTo(root.Position) - 20) / 80, 0, 1))
			elseif s.moveId == "CanvasSlam" then
				local at = root.Position + root.CFrame.LookVector * (move.range - 4)
				local hit = FxCombat.ground(at)
				local place = if hit then hit.Position else at
				FxCanvas.slam(model, place)
				FxFeel.shake(0.6 * math.clamp(1 - (distanceTo(place) - 15) / 60, 0, 1))
			elseif move.radial then
				task.spawn(grief, model, root, move.range)
			elseif s.moveId == "BossSlam" then
				local at = root.Position + root.CFrame.LookVector * (move.range - 4)
				local hit = FxCombat.ground(at)
				local place = if hit then hit.Position else at
				FxPool.burst("Frost", place, Vector3.yAxis, 9)
				FxPool.burst("Shards", place, Vector3.yAxis, 16)
				FxPool.burst("Powder", place, Vector3.yAxis, 12)
				Sfx.playAt("slam", place)
				FxFeel.shake(0.6 * math.clamp(1 - (distanceTo(place) - 15) / 60, 0, 1))
			end
		end
		if t > move.windup + move.active + move.recover then
			stop(model)
		end
	end
end

local function numberOr(v: any, other: number): number
	return if typeof(v) == "number" then v else other
end

local function watch(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	local model: Model = inst
	local links: { RBXScriptConnection } = {}
	table.insert(links, model:GetAttributeChangedSignal("MoveStart"):Connect(function()
		task.defer(function()
			local id = model:GetAttribute("MoveId")
			if not isLocal(model) and typeof(id) == "string" and Moves[id] then
				local elapsed = Workspace:GetServerTimeNow() - numberOr(model:GetAttribute("MoveStart"), 0)
				start(model, id, numberOr(model:GetAttribute("MoveSpeed"), 1), math.clamp(elapsed, 0, 1))
			end
		end)
	end))
	table.insert(links, model:GetAttributeChangedSignal("State"):Connect(function()
		local state = model:GetAttribute("State")
		if state == "Stagger" or state == "Broken" or state == "Dead" or state == "Yield" then
			stop(model)
			if state ~= "Dead" and state ~= "Yield" then
				Sfx.play("stagger", model.PrimaryPart)
			end
		end
	end))
	table.insert(links, model.Destroying:Connect(function()
		swings[model] = nil
		for _, l in links do
			l:Disconnect()
		end
	end))
end

-- One lamp, moved to each parry.
local lamp: PointLight? = nil
local lampLeft = 0

local function spark(at: Vector3)
	local l = lamp
	if not l then
		local host = FxPool.speck("ParryLamp")
		local new = Instance.new("PointLight")
		new.Color = Color3.fromRGB(255, 214, 168)
		new.Range = 14
		new.Shadows = false
		new.Enabled = false
		new.Parent = host
		lamp, l = new, new
	end
	if l and l.Parent and l.Parent:IsA("BasePart") then
		l.Parent.Position = at
		l.Enabled = true
		lampLeft = 0.12
	end
end

function FxCombat.lights(dt: number)
	local l = lamp
	if l and lampLeft > 0 then
		lampLeft -= dt
		l.Brightness = 5 * math.max(lampLeft, 0) / 0.12
		if lampLeft <= 0 then
			l.Enabled = false
		end
	end
end

local function struck(info: Types.HitInfo)
	local victim, attacker = info.victim, info.attacker
	-- Something far away or already gone can arrive as nil.
	if not victim or typeof(info.position) ~= "Vector3" then
		return
	end
	local at = info.position
	local hurt, dealt = isLocal(victim), attacker ~= nil and isLocal(attacker)
	local close = math.clamp(1 - (distanceTo(at) - 12) / 40, 0, 1)
	local from = attacker and attacker.PrimaryPart
	local root = victim.PrimaryPart
	local away = Vector3.yAxis
	if from and root then
		local d = root.Position - from.Position
		if d.Magnitude > 0.1 then
			away = d.Unit
		end
	end
	local spray = away + Vector3.new(0, 0.45, 0)
	local r = info.result

	if r == "Dodged" then
		return
	elseif r == "Parried" then
		Sfx.play("parry", root)
		FxPool.burst("Flash", at, Vector3.yAxis, 1)
		FxPool.burst("Iron", at, -away, 16)
		spark(at)
		if attacker then
			Ports.flinch(attacker, 1)
		end
		if hurt or dealt then
			FxFeel.punch(1)
			FxFeel.shake(0.34)
		end
		return
	elseif r == "Blocked" then
		Sfx.play("block", root)
		FxPool.burst("Grit", at, -away, 7)
		FxPool.burst("Iron", at, -away, 4)
		Ports.flinch(victim, if info.heavy then 0.6 else 0.35)
		if hurt or dealt then
			FxFeel.shake((if info.heavy then 0.42 else 0.24) * close)
		end
		return
	elseif r == "GuardBreak" then
		Sfx.play("guard_break", root)
		FxPool.burst("Grit", at, -away, 16)
		FxPool.burst("Iron", at, -away, 8)
		Ports.flinch(victim, 1)
		if hurt or dealt then
			FxFeel.shake(0.6 * close)
			FxFeel.punch(0.6)
		end
		if hurt then
			FxFeel.hurt(0.7)
		end
		return
	end

	if victim:GetAttribute("Enemy") == "Guard" then
		-- The living are not here to be cut down. Wool, iron, and the wind knocked out of him.
		local last = r == "Killed" or victim:GetAttribute("State") == "Yield"
		Sfx.play(if last then "guard_break" else "block", root)
		FxPool.burst("Grit", at, spray, 8)
		FxPool.burst("Powder", at, Vector3.yAxis, if last then 8 else 4)
		if not last then
			Ports.flinch(victim, if info.heavy then 0.75 else 0.45)
		end
		if dealt then
			FxFeel.punch(0.35)
			FxFeel.shake(0.2)
		end
		return
	end

	local weight = if r == "Killed" or r == "Riposte" then 1 elseif info.heavy then 0.75 else 0.45
	Sfx.play(if weight > 0.6 then "hit_heavy" else "axe_hit", root)
	FxPool.burst("Water", at, spray, math.floor(3 + weight * 5))
	FxPool.burst("Drops", at, spray, math.floor(6 + weight * 12))
	if victim:GetAttribute("Team") == "Dead" then
		FxPool.burst("Shards", at, spray, math.floor(3 + weight * 5))
		if r == "Killed" then
			FxPool.burst("Frost", at, Vector3.yAxis, 5)
		end
	end
	if victim:GetAttribute("Rig") == "Canvas" then
		FxCanvas.steam(at)
	end
	Ports.flinch(victim, weight)
	if hurt then
		FxFeel.shake(0.4 + weight * 0.35)
		FxFeel.hurt(weight)
	elseif dealt then
		FxFeel.punch(0.35 + weight * 0.5)
		FxFeel.shake(0.12 + weight * 0.28)
	end
end

function FxCombat.start()
	CollectionService:GetInstanceAddedSignal("Combatant"):Connect(watch)
	for _, inst in CollectionService:GetTagged("Combatant") do
		watch(inst)
	end
	Net.event("Hit").OnClientEvent:Connect(struck)
end

return FxCombat
