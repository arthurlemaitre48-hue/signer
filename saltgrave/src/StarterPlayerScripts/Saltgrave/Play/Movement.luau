--!strict
-- Moves the local body: walking, turning, dodge travel and attack lunges.
-- WalkSpeed belongs to the server. This file never writes it.
local Workspace = game:GetService("Workspace")

export type Burst = {
	direction: Vector3, -- flat unit vector
	distance: number,
	seconds: number,
	delay: number,
	slowOut: boolean, -- true: fast start (dodge). false: builds up (lunge)
	stopAtLedge: boolean,
	time: number,
}

local Movement = {}

local humanoid: Humanoid? = nil
local root: BasePart? = nil
local pushAttachment: Attachment? = nil
local push: LinearVelocity? = nil
local turn: AlignOrientation? = nil
local burst: Burst? = nil
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-3 then f.Unit else Vector3.zero
end
Movement.flat = flat

function Movement.unbind()
	burst = nil
	if push then
		push:Destroy()
	end
	if turn then
		turn:Destroy()
	end
	if pushAttachment then
		pushAttachment:Destroy()
	end
	push, turn, pushAttachment, humanoid, root = nil, nil, nil, nil, nil
end

function Movement.bind(model: Model, hum: Humanoid, rootPart: BasePart)
	Movement.unbind()
	humanoid, root = hum, rootPart
	params.FilterDescendantsInstances = { model }
	hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	hum:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)

	local at = Instance.new("Attachment")
	at.Name = "ClientMotion"
	at.Parent = rootPart
	pushAttachment = at

	local lv = Instance.new("LinearVelocity")
	lv.Name = "ClientBurst"
	lv.Attachment0 = at
	lv.RelativeTo = Enum.ActuatorRelativeTo.World
	lv.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
	lv.PrimaryTangentAxis = Vector3.xAxis
	lv.SecondaryTangentAxis = Vector3.zAxis
	lv.MaxForce = 1e6
	lv.Enabled = false
	lv.Parent = rootPart
	push = lv

	local ao = Instance.new("AlignOrientation")
	ao.Name = "ClientTurn"
	ao.Mode = Enum.OrientationAlignmentMode.OneAttachment
	ao.Attachment0 = at
	ao.MaxTorque = 1e7
	ao.Responsiveness = 38
	ao.Enabled = false
	ao.Parent = rootPart
	turn = ao
end

function Movement.facing(): Vector3
	local r = root
	return if r then flat(r.CFrame.LookVector) else -Vector3.zAxis
end

function Movement.grounded(): boolean
	local h = humanoid
	return h ~= nil and h.FloorMaterial ~= Enum.Material.Air
end

-- Length 0..1 scales the server's WalkSpeed.
function Movement.walk(direction: Vector3)
	local h = humanoid
	if h then
		h:Move(direction, false)
	end
end

-- nil hands turning back to the Humanoid.
function Movement.face(direction: Vector3?)
	local h, t = humanoid, turn
	if not h or not t then
		return
	end
	local d = if direction then flat(direction) else Vector3.zero
	if d == Vector3.zero then
		t.Enabled = false
		h.AutoRotate = true
	else
		h.AutoRotate = false
		t.CFrame = CFrame.lookAt(Vector3.zero, d)
		t.Enabled = true
	end
end

function Movement.burst(direction: Vector3, distance: number, seconds: number, delay: number, slowOut: boolean, stopAtLedge: boolean)
	local d = flat(direction)
	if d == Vector3.zero or distance <= 0 or seconds <= 0 or not Movement.grounded() then
		return
	end
	burst = {
		direction = d, distance = distance, seconds = seconds, delay = delay,
		slowOut = slowOut, stopAtLedge = stopAtLedge, time = 0,
	}
end

function Movement.stop()
	burst = nil
	if push then
		push.Enabled = false
	end
end

local function ease(b: Burst, t: number): number
	local x = math.clamp(t / b.seconds, 0, 1)
	return if b.slowOut then 1 - (1 - x) ^ 2.2 else x * x * (3 - 2 * x)
end

-- Runs before every physics step.
function Movement.step(dt: number)
	local b, r, lv = burst, root, push
	if not b or not r or not lv or dt <= 0 then
		return
	end
	local before = b.time - b.delay
	b.time += dt
	local after = b.time - b.delay
	if after <= 0 then
		return
	end
	if before >= b.seconds then
		Movement.stop()
		return
	end
	local velocity = b.direction * (b.distance * (ease(b, after) - ease(b, before)) / dt)
	local speed = velocity.Magnitude
	if speed > 0.01 then
		-- Slide along walls and stop against bodies instead of pushing through them.
		local hit = Workspace:Spherecast(r.Position, 0.9, velocity.Unit * (speed * dt + 1.1), params)
		if hit and hit.Normal.Y < 0.55 then
			local n = flat(hit.Normal)
			local into = velocity:Dot(n)
			if into < 0 then
				velocity -= n * into
			end
		end
	end
	if b.stopAtLedge and not Workspace:Raycast(r.Position + b.direction * 2.4, Vector3.new(0, -12, 0), params) then
		velocity = Vector3.zero
	end
	lv.PlaneVelocity = Vector2.new(velocity.X, velocity.Z)
	lv.Enabled = true
end

return Movement
