--!strict
-- Feet for the dead: turning, walking, not falling off, finding a way round.
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Saltgrave.Config)
local Combat = require(script.Parent.Combat)
local CombatRules = require(script.Parent.CombatRules)
local WorldMap = require(script.Parent.WorldMap)

local Steering = {}

export type Mover = {
	f: Combat.Fighter,
	align: AlignOrientation,
	yaw: number,
	radius: number,
	height: number,
	path: { Vector3 }?,
	pathIndex: number,
	pathGoal: Vector3,
	nextPath: number,
	pathBusy: boolean,
	direct: boolean,
	nextLook: number,
	stuckFrom: Vector3,
	stuckAt: number,
	stuckCount: number, -- seconds in a row without getting anywhere
	detour: number, -- degrees added to the way for a moment after getting stuck
	detourUntil: number,
}

local MAX_DROP = 4.5

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end
Steering.flat = flat

local function yawOf(dir: Vector3): number
	return math.atan2(-dir.X, -dir.Z)
end

function Steering.new(f: Combat.Fighter): Mover
	local attachment = Instance.new("Attachment")
	attachment.Name = "SteerAttachment"
	attachment.Parent = f.root
	local align = Instance.new("AlignOrientation")
	align.Name = "Steer"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.RigidityEnabled = false
	align.MaxTorque = 1e7
	align.Responsiveness = 40
	local yaw = yawOf(f.root.CFrame.LookVector)
	align.CFrame = CFrame.Angles(0, yaw, 0)
	align.Parent = f.root
	return {
		f = f, align = align, yaw = yaw,
		radius = if f.boss then 3 else 2,
		height = if f.boss then 8.5 else 5.6,
		path = nil, pathIndex = 1, pathGoal = Vector3.zero, nextPath = 0, pathBusy = false,
		direct = true, nextLook = 0,
		stuckFrom = f.root.Position, stuckAt = Combat.now(), stuckCount = 0, detour = 0, detourUntil = 0,
	}
end

-- Turns toward a point at no more than rate radians per second.
function Steering.face(m: Mover, point: Vector3, rate: number, dt: number)
	local dir = flat(point - m.f.root.Position)
	if dir.Magnitude < 0.3 then
		return
	end
	local want = yawOf(dir)
	local diff = (want - m.yaw + math.pi) % (2 * math.pi) - math.pi
	m.yaw += math.clamp(diff, -rate * dt, rate * dt)
	m.align.CFrame = CFrame.Angles(0, m.yaw, 0)
end

-- Degrees between where the body looks and a point.
function Steering.angleTo(f: Combat.Fighter, point: Vector3): number
	local dir, look = flat(point - f.root.Position), flat(f.root.CFrame.LookVector)
	if dir.Magnitude < 0.1 or look.Magnitude < 0.1 then
		return 0
	end
	return math.deg(math.acos(math.clamp(dir.Unit:Dot(look.Unit), -1, 1)))
end

function Steering.distance(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

-- Is there dry, level enough ground this way?
function Steering.safe(m: Mover, dir: Vector3, reach: number): boolean
	local root = m.f.root
	local feet = root.Position.Y - m.f.humanoid.HipHeight - root.Size.Y / 2
	local ground = WorldMap.ground(Vector3.new(root.Position.X, feet + 1, root.Position.Z) + dir * reach, MAX_DROP + 2)
	return ground ~= nil and ground.Y > feet - MAX_DROP and ground.Y > Config.SeaLevel - 1.2
end

function Steering.stop(m: Mover)
	m.f.humanoid:Move(Vector3.zero)
	m.stuckFrom = m.f.root.Position
	m.stuckAt = Combat.now()
	m.stuckCount = 0
end

-- Walks one way for this frame, turning aside from edges and water. False when hemmed in.
function Steering.walk(m: Mover, dir: Vector3, speed: number): boolean
	if dir.Magnitude < 0.01 then
		Steering.stop(m)
		return false
	end
	local unit = dir.Unit
	for _, degrees in { 0, 40, -40, 80, -80 } do
		local try = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(unit)
		if Steering.safe(m, try, m.radius + 1.5) then
			m.f.humanoid.WalkSpeed = speed
			m.f.humanoid:Move(try)
			return true
		end
	end
	m.f.humanoid:Move(Vector3.zero)
	return false
end

-- Pushes neighbours apart so that they do not stand inside each other.
function Steering.separation(m: Mover): Vector3
	local push = Vector3.zero
	local here = m.f.root.Position
	for _, other in Combat.all() do
		if other ~= m.f and other.alive and other.team == m.f.team then
			local away = flat(here - other.root.Position)
			local d = away.Magnitude
			if d < 5.5 and d > 0.05 then
				push += away.Unit * (1 - d / 5.5)
			end
		end
	end
	return push
end

local function requestPath(m: Mover, goal: Vector3)
	m.pathBusy = true
	m.nextPath = Combat.now() + 1.2
	m.pathGoal = goal
	task.spawn(function()
		local path = PathfindingService:CreatePath({
			AgentRadius = m.radius, AgentHeight = m.height, AgentCanJump = false,
			WaypointSpacing = 6, Costs = { Water = 1e4 },
		})
		local ok = pcall(function()
			path:ComputeAsync(m.f.root.Position, goal)
		end)
		m.pathBusy = false
		if ok and path.Status == Enum.PathStatus.Success then
			local points: { Vector3 } = {}
			for _, w in path:GetWaypoints() do
				table.insert(points, w.Position)
			end
			m.path = points
			m.pathIndex = 2
		else
			m.path = nil
		end
	end)
end

local function wayIsClear(m: Mover, goal: Vector3): boolean
	local from = m.f.root.Position
	local dir = flat(goal - from)
	if dir.Magnitude < 1 then
		return true
	end
	local side = Vector3.new(-dir.Z, 0, dir.X).Unit * m.radius * 0.7
	local to = Vector3.new(goal.X, math.max(goal.Y, from.Y), goal.Z)
	if WorldMap.blocked(from + side, to + side) or WorldMap.blocked(from - side, to - side) then
		return false
	end
	return Steering.safe(m, dir.Unit, math.min(8, dir.Magnitude))
end

-- Walks toward a goal: straight when it can, along a path when it cannot.
function Steering.go(m: Mover, goal: Vector3, speed: number, dt: number, turnRate: number, look: Vector3?)
	local now = Combat.now()
	local here = m.f.root.Position
	if now >= m.nextLook then
		m.nextLook = now + 0.3
		m.direct = wayIsClear(m, goal)
		if m.direct then
			m.path = nil
		end
	end
	local target = goal
	if not m.direct then
		if not m.pathBusy and now >= m.nextPath and (not m.path or (m.pathGoal - goal).Magnitude > 6) then
			requestPath(m, goal)
		end
		local path = m.path
		if path then
			while path[m.pathIndex] and Steering.distance(path[m.pathIndex], here) < 2.5 do
				m.pathIndex += 1
			end
			target = path[m.pathIndex] or goal
			if not path[m.pathIndex] then
				m.path = nil
			end
		end
	end

	local dir = flat(target - here)
	if dir.Magnitude > 0.01 then
		dir = dir.Unit + Steering.separation(m) * 0.8
	end
	if now < m.detourUntil then
		dir = CFrame.Angles(0, math.rad(m.detour), 0):VectorToWorldSpace(dir)
	end
	Steering.walk(m, dir, speed)
	Steering.face(m, look or (here + dir * 5), turnRate, dt)

	if now - m.stuckAt >= 1 then
		if Steering.distance(here, m.stuckFrom) < math.min(1.2, speed * 0.2) then
			m.stuckCount += 1
			m.detour = if m.stuckCount % 2 == 1 then 80 else -80
			m.detourUntil = now + 0.6
			m.direct = false
			m.nextLook = now + 1.5
			m.nextPath = math.min(m.nextPath, now)
			m.path = nil
		else
			m.stuckCount = 0
		end
		m.stuckFrom = here
		m.stuckAt = now
	end
end

-- Turning and lunging while a blow is under way. After most of the windup the aim is fixed.
function Steering.attackStep(m: Mover, target: Vector3?, turnRate: number, dt: number)
	local f = m.f
	local move = f.move
	if not move then
		Steering.stop(m)
		return
	end
	local t = (Combat.now() - f.stateStart) * f.moveSpeed
	if target and t < move.windup * 0.75 then
		Steering.face(m, target, turnRate, dt)
	end
	local from = move.windup * 0.6
	local phase = CombatRules.phase(move, Combat.now() - f.stateStart, f.moveSpeed)
	local pushing = t >= from and (phase == "Windup" or phase == "Active") and move.lunge > 0
	if pushing and target and Steering.distance(target, f.root.Position) < m.radius + 2 then
		pushing = false
	end
	local ahead = flat(f.root.CFrame.LookVector)
	if pushing and ahead.Magnitude > 0.1 and Steering.safe(m, ahead.Unit, m.radius + 1.5) then
		f.humanoid.WalkSpeed = move.lunge / (move.windup - from + move.active) * f.moveSpeed
		f.humanoid:Move(ahead.Unit)
	else
		f.humanoid:Move(Vector3.zero)
	end
	m.stuckAt = Combat.now()
	m.stuckFrom = f.root.Position
end

return Steering
