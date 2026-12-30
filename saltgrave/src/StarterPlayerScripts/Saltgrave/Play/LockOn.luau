--!strict
-- Chooses who the eye rests on.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Saltgrave.Config)
local Ports = require(script.Parent.Ports)

local LockOn = {}

local target: Model? = nil
local hiddenFor = 0
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

function LockOn.alive(model: Model?): boolean
	if not model or not model:IsDescendantOf(Workspace) then
		return false
	end
	local hp = model:GetAttribute("HP")
	return typeof(hp) == "number" and hp > 0 and model:GetAttribute("State") ~= "Dead" and model:GetAttribute("State") ~= "Yield" and model.PrimaryPart ~= nil
end

local function foes(me: Model): { Model }
	local team = me:GetAttribute("Team")
	local out: { Model } = {}
	for _, inst in CollectionService:GetTagged("Combatant") do
		if inst:IsA("Model") and inst ~= me and inst:GetAttribute("Team") ~= team and LockOn.alive(inst) then
			table.insert(out, inst)
		end
	end
	return out
end

local function visible(from: Vector3, model: Model): boolean
	local part = model.PrimaryPart
	if not part then
		return false
	end
	params.FilterDescendantsInstances = CollectionService:GetTagged("Combatant")
	local head = part.Position + Vector3.new(0, 1.5, 0)
	return Workspace:Raycast(from, head - from, params) == nil
end

-- Where the eye goes on a body: a little above the middle.
function LockOn.point(model: Model): Vector3
	local part = model.PrimaryPart
	if not part then
		return model:GetPivot().Position
	end
	return part.Position + Vector3.new(0, part.Size.Y * 0.45, 0)
end

function LockOn.get(): Model?
	return target
end

function LockOn.set(model: Model?)
	if model == target then
		return
	end
	target = model
	hiddenFor = 0
	Ports.setLockTarget(model)
end

type Seen = { model: Model, x: number, angle: number, distance: number }

local function look(me: Model, range: number, maxAngle: number): { Seen }
	local camera = Workspace.CurrentCamera
	local part = me.PrimaryPart
	local out: { Seen } = {}
	if not camera or not part then
		return out
	end
	local eye = part.Position + Vector3.new(0, 1.8, 0)
	for _, foe in foes(me) do
		local at = LockOn.point(foe)
		local distance = (at - part.Position).Magnitude
		if distance <= range then
			local rel = camera.CFrame:PointToObjectSpace(at)
			local angle = math.deg(math.acos(math.clamp(-rel.Z / math.max(rel.Magnitude, 1e-3), -1, 1)))
			if angle <= maxAngle and visible(eye, foe) then
				table.insert(out, { model = foe, x = math.deg(math.atan2(rel.X, -rel.Z)), angle = angle, distance = distance })
			end
		end
	end
	return out
end

local function best(seen: { Seen }): Model?
	local pick: Model? = nil
	local score = math.huge
	for _, s in seen do
		local v = s.angle + s.distance * 0.7
		if v < score then
			pick, score = s.model, v
		end
	end
	return pick
end

-- Returns false when there was nobody to look at.
function LockOn.toggle(me: Model): boolean
	if target then
		LockOn.set(nil)
		return true
	end
	local pick = best(look(me, Config.LockOnRange, 52))
	LockOn.set(pick)
	return pick ~= nil
end

function LockOn.switch(me: Model, side: number)
	local now = target
	local camera = Workspace.CurrentCamera
	if not now or not camera then
		return
	end
	local rel = camera.CFrame:PointToObjectSpace(LockOn.point(now))
	local from = math.deg(math.atan2(rel.X, -rel.Z))
	local pick: Model? = nil
	local score = math.huge
	for _, s in look(me, Config.LockOnRange, 75) do
		local step = (s.x - from) * side
		if s.model ~= now and step > 0.5 then
			local v = step + s.distance * 0.25
			if v < score then
				pick, score = s.model, v
			end
		end
	end
	if pick then
		LockOn.set(pick)
	end
end

-- Without a lock, an attack still leans toward someone close and nearly ahead.
function LockOn.assist(me: Model, direction: Vector3): Model?
	local part = me.PrimaryPart
	if not part then
		return nil
	end
	local pick: Model? = nil
	local nearest = 11
	for _, foe in foes(me) do
		local d = LockOn.point(foe) - part.Position
		local f = Vector3.new(d.X, 0, d.Z)
		if f.Magnitude < nearest and f.Magnitude > 0.1 and f.Unit:Dot(direction) > 0.7 then
			pick, nearest = foe, f.Magnitude
		end
	end
	return pick
end

function LockOn.update(me: Model, dt: number)
	local now = target
	if not now then
		return
	end
	local part, there = me.PrimaryPart, now.PrimaryPart
	if not LockOn.alive(now) or not there then
		-- The next one steps forward, if there is one close by.
		LockOn.set(nil)
		if LockOn.alive(me) then
			LockOn.set(best(look(me, 26, 60)))
		end
		return
	end
	if not part or not LockOn.alive(me) or (there.Position - part.Position).Magnitude > Config.LockOnRange * 1.15 then
		LockOn.set(nil)
		return
	end
	if visible(part.Position + Vector3.new(0, 1.8, 0), now) then
		hiddenFor = 0
	else
		hiddenFor += dt
		if hiddenFor > 2.5 then
			LockOn.set(nil)
		end
	end
end

return LockOn
