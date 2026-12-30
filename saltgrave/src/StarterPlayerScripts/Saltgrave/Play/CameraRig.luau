--!strict
-- A heavy camera. It follows half a step late, turns with weight, and shortens its arm against stone.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Saltgrave.Config)
local Fx = require(script.Parent.Fx)
local LockOn = require(script.Parent.LockOn)

local CameraRig = {}

local DISTANCE = 11
local SHOULDER = 1.7
local BASE_FOV = 62
local FOLLOW = 9.5 -- lower is lazier
local TURN = 20 -- how fast owed turning is paid out
local MIN_PITCH, MAX_PITCH = math.rad(-62), math.rad(48)

local taken = false
local yaw, pitch = 0, math.rad(-10)
local focus = Vector3.zero
local arm = DISTANCE
local reach = DISTANCE
local fov = BASE_FOV
local lockBlend = 0
local lockRotation = CFrame.identity
local recenter: number? = nil
local still = 0
local owed = Vector2.zero
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true
params.IgnoreWater = true

local function smooth(rate: number, dt: number): number
	return 1 - math.exp(-rate * dt)
end

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

local function yawOf(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

function CameraRig.yaw(): number
	return yaw
end

function CameraRig.isTaken(): boolean
	return taken
end

-- Take the camera cleanly, behind the body.
function CameraRig.take(root: BasePart)
	taken = true
	yaw = yawOf(root.CFrame.LookVector)
	pitch = math.rad(-9)
	focus = root.Position + Vector3.new(0, 1.9, 0)
	arm, reach, fov = DISTANCE, DISTANCE, BASE_FOV
	lockBlend, recenter, still, owed = 0, nil, 0, Vector2.zero
end

-- Let go. Nothing here touches the camera again until take().
function CameraRig.release()
	taken = false
	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = BASE_FOV
	end
end

-- Behind the menu, while nobody has a body: the shore from MenuCamera, breathing slowly.
-- A scene writes the camera later in the frame and wins.
function CameraRig.vista()
	local camera = Workspace.CurrentCamera
	local world = Workspace:FindFirstChild("World")
	local markers = world and world:FindFirstChild("Markers")
	local marker = markers and markers:FindFirstChild("MenuCamera")
	if not camera or not marker or not marker:IsA("BasePart") then
		return
	end
	local t = os.clock()
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 46
	camera.CFrame = marker.CFrame
		* CFrame.new(math.sin(t * 0.05) * 2.2, math.sin(t * 0.037) * 0.5, 0)
		* CFrame.Angles(math.noise(t * 0.12, 1) * 0.012, math.noise(t * 0.1, 5) * 0.018, math.noise(t * 0.09, 9) * 0.006)
	camera.Focus = marker.CFrame * CFrame.new(0, 0, -60)
end

function CameraRig.recenter(root: BasePart)
	recenter = yawOf(root.CFrame.LookVector)
end

function CameraRig.update(dt: number, root: BasePart, look: Vector2, running: boolean, moving: boolean)
	local camera = Workspace.CurrentCamera
	if not taken or not camera then
		return
	end
	dt = math.min(dt, 0.1)
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end

	local head = root.Position + Vector3.new(0, 1.9, 0)
	if (head - focus).Magnitude > 25 then
		focus = head
	end
	focus = Vector3.new(
		focus.X + (head.X - focus.X) * smooth(FOLLOW, dt),
		focus.Y + (head.Y - focus.Y) * smooth(FOLLOW * 0.7, dt),
		focus.Z + (head.Z - focus.Z) * smooth(FOLLOW, dt)
	)

	local target = LockOn.get()
	local there = target and target.PrimaryPart
	local wantDistance = DISTANCE
	local shoulder = SHOULDER
	local aim: Vector3? = nil
	if target and there then
		local point = LockOn.point(target)
		local gap = Vector3.new(point.X - focus.X, 0, point.Z - focus.Z)
		local tall = math.clamp((target:GetExtentsSize().Y - 6) / 4, 0, 1)
		local near = 1 - math.clamp(gap.Magnitude / 14, 0, 1)
		if gap.Magnitude > 1 then
			yaw += wrap(yawOf(gap) - yaw) * smooth(5.5, dt)
		end
		-- Close to something tall: step back, sink a little, look up at it.
		wantDistance += tall * 3.5 + near * 1.5
		shoulder += near * 0.8
		local wantPitch = math.rad(-13 + tall * near * 9)
		pitch += (wantPitch - pitch) * smooth(5, dt)
		owed = Vector2.zero
		aim = focus:Lerp(point + Vector3.new(0, tall * 1.2, 0), 0.52 - near * 0.12)
		recenter = nil
	else
		if look.Magnitude > 1e-4 then
			recenter = nil
		end
		owed += look
		local paid = owed * smooth(TURN, dt)
		owed -= paid
		yaw -= paid.X
		pitch = math.clamp(pitch - paid.Y, MIN_PITCH, MAX_PITCH)
		local back = recenter
		if back then
			local d = wrap(back - yaw)
			yaw += d * smooth(9, dt)
			if math.abs(d) < 0.02 then
				recenter = nil
			end
		end
	end
	yaw = wrap(yaw)

	local rotation = CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
	arm += (wantDistance - arm) * smooth(5, dt)
	local offset = rotation:VectorToWorldSpace(Vector3.new(shoulder, 0.5, arm))

	-- Shorten the arm against walls at once, let it out slowly.
	local ignore: { Instance } = CollectionService:GetTagged("Combatant")
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Spherecast(focus, 0.55, offset, params)
	local full = offset.Magnitude
	local free = if hit then math.max(hit.Distance - 0.1, 0.8) else full
	if free < reach then
		reach = free
	else
		reach += (free - reach) * smooth(4.5, dt)
	end
	reach = math.min(reach, full)
	local position = focus + offset.Unit * reach
	if position.Y < Config.SeaLevel + 1 then
		position = Vector3.new(position.X, Config.SeaLevel + 1, position.Z)
	end

	-- The lock turns the head without snapping it, on the way in and on the way out.
	if aim then
		lockRotation = CFrame.lookAt(position, aim).Rotation
		lockBlend += (1 - lockBlend) * smooth(8, dt)
	elseif lockBlend > 0 then
		lockBlend = if lockBlend < 0.01 then 0 else lockBlend * (1 - smooth(8, dt))
	end
	rotation = rotation:Lerp(lockRotation, lockBlend)

	still = if moving or look.Magnitude > 1e-4 then 0 else still + dt
	local sway = math.rad(0.35) * math.clamp((still - 0.6) / 2, 0, 1)
	local t = os.clock() * 0.22
	local idle = CFrame.Angles(math.noise(t, 3) * sway, math.noise(t, 9) * sway, 0)

	fov += (BASE_FOV + (if running then 5 else 0) - fov) * smooth(2.6, dt)
	camera.FieldOfView = fov - Fx.punchAmount() * 3.5
	camera.CFrame = CFrame.new(position) * rotation * idle * Fx.shakeCFrame()
	camera.Focus = CFrame.new(focus)
end

return CameraRig
