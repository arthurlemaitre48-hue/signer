--!strict
-- Turns a flat pose (numbers) into Motor6D.Transform values. Pure maths, no Instances:
-- tests and tools/clip_dump.luau run this file as is.
--
-- Legs are never keyed as angles. A clip says where each foot is on the ground and the
-- solver bends hip, knee and ankle to reach it, so planted feet stay planted whatever the
-- hips do. The left hand can be asked to hold the weapon haft the same way.
--
-- Signs: figures face -Z, +X is their right. Rotation about X by +90 lifts a hanging arm
-- forward; a torso with negative X leans forward; positive Y turns left; positive Z leans left.

export type Pose = { number }

local PoseSolver = {}

-- Channel index of the first value of each group.
PoseSolver.Channels = {
	Root = 1, -- pelvis turn x y z
	Move = 4, -- pelvis shift x y z, studs on a 5.6 stud person
	Waist = 7,
	Neck = 10,
	RS = 13, -- right shoulder x y z
	RE = 16, -- right elbow bend, forearm twist
	RW = 18, -- right wrist x y z
	LS = 21,
	LE = 24,
	LW = 26,
	RF = 29, -- right foot: x, height, z from its rest place, pitch (+ toe up), yaw, knee turn
	LF = 35,
	Off = 41, -- 0..1 left hand holds the haft
	Tumble = 42, -- whole body roll, degrees
	Spin = 43, -- 0..1 how far the body turns to face the roll
	Taut = 44, -- 0..1 a chain weapon is flung out along its shaft; 0 lets it hang
	Lay = 45, -- 0..1 the weapon lies on the ground in front instead of in the hand
}
PoseSolver.Size = 45
local SIZE = 45

-- Which channels stay with the legs when the upper body does something else.
local lower = table.create(SIZE, 0)
for i = 1, 6 do
	lower[i] = 1
end
for i = 29, 40 do
	lower[i] = 1
end
PoseSolver.LowerMask = lower

-- Everything the solver needs to know about one rig, in studs.
export type Dims = {
	k: number, -- size against a 5.6 stud person
	ground: number, -- ground height in HumanoidRootPart space (negative)
	rootAt: Vector3, -- Root joint in HumanoidRootPart space
	waistAt: Vector3, -- Waist joint from the Root joint
	hipR: Vector3, -- from the Root joint
	hipL: Vector3,
	thigh: number,
	shin: number,
	ankle: number, -- ankle joint above the sole
	heel: number, -- heel behind the ankle
	toe: number, -- toe tip ahead of the ankle
	shoulderR: Vector3, -- from the Waist joint
	shoulderL: Vector3,
	upperArm: number,
	foreArm: number,
	gripR: Vector3, -- from the wrist joint
	gripL: Vector3,
	off: Vector3?, -- the left hand's place on the weapon, from its grip
	tip: Vector3?, -- the far end of the weapon, from its grip
}

export type Offsets = { [string]: { c0: Vector3, c1: Vector3 } }

function PoseSolver.dims(j: Offsets, rootHeight: number, footSize: Vector3, gripR: Vector3, gripL: Vector3, off: Vector3?, tip: Vector3?): Dims
	local k = rootHeight / 3
	return {
		k = k,
		ground = -rootHeight,
		rootAt = j.Root.c0,
		waistAt = j.Waist.c0 - j.Root.c1,
		hipR = j.RightHip.c0 - j.Root.c1,
		hipL = j.LeftHip.c0 - j.Root.c1,
		thigh = math.abs(j.RightHip.c1.Y - j.RightKnee.c0.Y),
		shin = math.abs(j.RightKnee.c1.Y - j.RightAnkle.c0.Y),
		ankle = j.RightAnkle.c1.Y + footSize.Y / 2,
		heel = footSize.Z / 2 - j.RightAnkle.c1.Z,
		toe = footSize.Z / 2 + j.RightAnkle.c1.Z,
		shoulderR = j.RightShoulder.c0 - j.Waist.c1,
		shoulderL = j.LeftShoulder.c0 - j.Waist.c1,
		upperArm = math.abs(j.RightShoulder.c1.Y - j.RightElbow.c0.Y),
		foreArm = math.abs(j.RightElbow.c1.Y - j.RightWrist.c0.Y),
		gripR = gripR - j.RightWrist.c1,
		gripL = gripL - j.LeftWrist.c1,
		off = off,
		tip = tip,
	}
end

local rad, cos, sin, sqrt = math.rad, math.cos, math.sin, math.sqrt

local function angles(p: Pose, i: number): CFrame
	return CFrame.Angles(rad(p[i]), rad(p[i + 1]), rad(p[i + 2]))
end

local function safeAcos(v: number): number
	return math.acos(math.clamp(v, -1, 1))
end

-- Rotation with the given X and Y axes (both unit, square to each other).
local function basis(x: Vector3, y: Vector3): CFrame
	local z = x:Cross(y)
	return CFrame.new(0, 0, 0, x.X, y.X, z.X, x.Y, y.Y, z.Y, x.Z, y.Z, z.Z)
end

-- Two bones hanging along -Y, bending about X. `to` runs from the first joint to the target,
-- `hinge` is the wanted bend axis, `way` is +1 when the middle joint moves to hinge x to (knee).
local function twoBone(to: Vector3, a: number, b: number, hinge: Vector3, way: number): (CFrame, number)
	local dist = math.clamp(to.Magnitude, math.abs(a - b) + 0.02, (a + b) * 0.9985)
	local n = if to.Magnitude > 1e-4 then to.Unit else Vector3.new(0, -1, 0)
	local x = hinge - n * hinge:Dot(n)
	x = if x.Magnitude > 1e-3 then x.Unit else Vector3.new(1, 0, 0)
	local side = x:Cross(n) -- where the knee goes
	local open = safeAcos((a * a + dist * dist - b * b) / (2 * a * dist))
	local dir = n * cos(open) + side * (sin(open) * way)
	local bend = math.pi - safeAcos((a * a + b * b - dist * dist) / (2 * a * b))
	return basis(x, -dir), -way * bend
end

local function leg(p: Pose, i: number, d: Dims, pelvis: CFrame, hip: Vector3): (CFrame, CFrame, CFrame)
	local pitch, yaw = p[i + 3], p[i + 4]
	local foot = CFrame.Angles(0, rad(yaw), 0) * CFrame.Angles(rad(pitch), 0, 0)
	-- The sole stays on the ground: the foot rolls over ball, toes or heel, not over the ankle.
	local pivot = Vector3.new(0, -d.ankle, if pitch < 0 then -d.toe * math.min(0.98, 0.62 - pitch * 0.012) else d.heel)
	local rest = d.rootAt + hip
	local ankle = Vector3.new(rest.X + p[i] * d.k, d.ground + d.ankle + p[i + 1] * d.k, p[i + 2] * d.k)
	ankle += CFrame.Angles(0, rad(yaw), 0) * pivot - foot * pivot
	local to = pelvis:PointToObjectSpace(ankle) - hip
	local turn = rad(p[i + 5] + yaw * 0.6)
	local thigh, bend = twoBone(to, d.thigh, d.shin, Vector3.new(cos(turn), 0, -sin(turn)), 1)
	local knee = CFrame.Angles(bend, 0, 0)
	local shin = pelvis.Rotation * thigh * knee
	return thigh, knee, shin:Inverse() * foot
end

-- Writes joint transforms into `out`, keyed by joint name. `dirX, dirZ` is the roll direction
-- in root space, only used while Tumble or Spin is not zero.
function PoseSolver.solve(p: Pose, d: Dims, out: { [string]: CFrame }, dirX: number?, dirZ: number?)
	local move = Vector3.new(p[4], p[5], p[6]) * d.k
	local root = CFrame.new(move) * angles(p, 1)
	local waist, neck = angles(p, 7), angles(p, 10)
	local rs = angles(p, 13)
	local re = CFrame.Angles(rad(p[16]), rad(p[17]), 0)
	local rw = angles(p, 18)
	local ls = angles(p, 21)
	local le = CFrame.Angles(rad(p[24]), rad(p[25]), 0)
	local lw = angles(p, 26)

	local pelvis = CFrame.new(d.rootAt) * root
	out.RightHip, out.RightKnee, out.RightAnkle = leg(p, 29, d, pelvis, d.hipR)
	out.LeftHip, out.LeftKnee, out.LeftAnkle = leg(p, 35, d, pelvis, d.hipL)

	-- Iron does not go through the shore. A tip that would sink is laid on the ground by the wrist.
	local arm = CFrame.new(d.shoulderR) * rs * CFrame.new(0, -d.upperArm, 0) * re * CFrame.new(0, -d.foreArm, 0)
	local reach = d.tip
	if reach and math.abs(p[42]) < 1 and p[45] < 0.5 then
		local chest = pelvis * CFrame.new(d.waistAt) * waist
		local hand = chest * arm * rw * CFrame.new(d.gripR)
		local line = hand:VectorToWorldSpace(reach)
		local len = line.Magnitude
		local want = (d.ground + 0.03 * d.k - hand.Position.Y) / len -- sine of the lowest pitch allowed
		if len > 0.1 and line.Y / len < want and want < 0.2 then
			local lift = math.asin(math.max(want, -1)) - math.asin(math.clamp(line.Y / len, -1, 1))
			local axis = line:Cross(Vector3.new(0, 1, 0))
			if axis.Magnitude > 0.05 then
				local frame = (chest * arm).Rotation
				rw = frame:Inverse() * CFrame.fromAxisAngle(axis.Unit, lift) * frame * rw
			end
		end
	end

	local hold = p[41]
	local off = d.off
	if hold > 0.01 and off then
		-- Work in the chest: where is the haft, and can the left hand get there?
		local hand = arm * rw
		local haft = hand * CFrame.new(d.gripR + off)
		-- Fist: Z along the haft, back of the hand away from the elbow.
		local z = haft.ZVector
		local toHaft = haft.Position - d.shoulderL
		local along = if toHaft.Magnitude > 1e-3 then toHaft.Unit else Vector3.new(0, -1, 0)
		local y = -along - z * (-along):Dot(z)
		y = if y.Magnitude > 0.05 then y.Unit else haft.YVector
		local fist = basis(y:Cross(z), y)
		local wrist = haft.Position - fist * d.gripL
		local to = wrist - d.shoulderL
		-- Elbow hangs down, a little out and back.
		local n = to.Unit
		local elbow = Vector3.new(-0.55, -1, 0.35)
		elbow -= n * elbow:Dot(n)
		local hinge = -n:Cross(elbow)
		local s2, bend = twoBone(to, d.upperArm, d.foreArm, hinge, -1)
		local e2 = CFrame.Angles(bend, 0, 0)
		local w2 = (s2 * e2):Inverse() * fist
		if hold > 0.99 then
			ls, le, lw = s2, e2, w2
		else
			ls, le, lw = ls:Lerp(s2, hold), le:Lerp(e2, hold), lw:Lerp(w2, hold)
		end
	end

	local tumble, spin = p[42], p[43]
	if math.abs(tumble) > 0.01 or spin > 0.001 then
		local dx, dz = dirX or 0, dirZ or -1
		local len = sqrt(dx * dx + dz * dz)
		if len < 1e-3 then
			dx, dz, len = 0, -1, 1
		end
		dx, dz = dx / len, dz / len
		local face = math.atan2(-dx, -dz) -- turn that would face the roll
		if math.abs(face) > 1.92 then
			face -= math.sign(face) * math.pi -- backwards: keep facing the danger
		end
		local k = d.k
		local pivot = CFrame.new(0, d.ground + 1.12 * k, 0)
		local roll = CFrame.fromAxisAngle(Vector3.new(dz, 0, -dx), rad(tumble)) * CFrame.Angles(0, face * spin, 0)
		local turn = pivot * roll * pivot:Inverse()
		-- Whatever part is lowest rests on the ground, so the roll stays in touch with it.
		local chest = pelvis * CFrame.new(d.waistAt) * waist
		local sole = d.ground + d.ankle
		local lift = math.max(
			0.8 * k - (turn * (chest * Vector3.new(0, 1.95 * k, 0))).Y, -- the square head is large
			0.5 * k - (turn * (chest * Vector3.new(0, 1.0 * k, 0.12 * k))).Y,
			0.45 * k - (turn * pelvis.Position).Y,
			0.34 * k - (turn * Vector3.new(d.hipR.X, sole + p[30] * k, p[31] * k)).Y,
			0.34 * k - (turn * Vector3.new(d.hipL.X, sole + p[36] * k, p[37] * k)).Y
		) + d.ground
		local at = CFrame.new(d.rootAt)
		root = at:Inverse() * CFrame.new(0, lift, 0) * turn * at * root
	end

	out.Root, out.Waist, out.Neck = root, waist, neck
	out.RightShoulder, out.RightElbow, out.RightWrist = rs, re, rw
	out.LeftShoulder, out.LeftElbow, out.LeftWrist = ls, le, lw
	if p[45] > 0.001 then
		-- Laid across the ground in front of the knee. It stays there while the hand goes back.
		local held = PoseSolver.grip(out, d)
		local laid = CFrame.new(1.0 * d.k, d.ground + 0.1 * d.k, -1.75 * d.k) * CFrame.Angles(0, rad(66), 0)
		out.WeaponGrip = held:Inverse() * held:Lerp(laid, p[45])
	else
		out.WeaponGrip = CFrame.identity
	end
end

-- Where the weapon's grip is in HumanoidRootPart space, for joints solved above. The hand's own place, not a laid weapon's.
function PoseSolver.grip(out: { [string]: CFrame }, d: Dims): CFrame
	return CFrame.new(d.rootAt) * out.Root * CFrame.new(d.waistAt) * out.Waist * CFrame.new(d.shoulderR) * out.RightShoulder
		* CFrame.new(0, -d.upperArm, 0) * out.RightElbow * CFrame.new(0, -d.foreArm, 0) * out.RightWrist * CFrame.new(d.gripR)
end

------------------------------------------------------------------ chain
-- A weight on a chain: a few points in world space with gravity, a floor and fixed distances.
-- It trails and swings by itself; Taut pulls it out along the shaft when a blow is meant to land.
export type Chain = {
	k: number,
	root: Vector3, -- chain's first joint, from the weapon grip
	lengths: { number }, -- joint to joint; the last one is the basket down to its foot
	at: { Vector3 },
	speed: { Vector3 },
	hand: Vector3, -- first joint last time
	dir: Vector3, -- shaft direction last time
	still: boolean, -- not placed yet
}

-- Distances from joint to joint, given Chain1.. as { c0, c1 } positions along -Z. The basket's foot is half as far again as its joint.
function PoseSolver.chainLengths(joint: (n: number) -> { c0: Vector3, c1: Vector3 }?): { number }
	local lengths: { number } = {}
	local n = 1
	local this = joint(n)
	while this do
		local after = joint(n + 1)
		lengths[n] = if after then this.c1.Z - after.c0.Z else this.c1.Z * 1.45
		n += 1
		this = after
	end
	return lengths
end

local STEP = 1 / 120
local GRAVITY = 130
local PULL = 46 -- how hard Taut holds the line, 1/s

function PoseSolver.newChain(k: number, root: Vector3, lengths: { number }): Chain
	return { k = k, root = root, lengths = lengths, at = {}, speed = {}, hand = Vector3.zero, dir = Vector3.new(0, 0, -1), still = true }
end

-- `grip` and `body` (the HumanoidRootPart) in world space, `floor` the ground height there. Writes Chain1..n.
function PoseSolver.chain(c: Chain, grip: CFrame, body: Vector3, floor: number, taut: number, dt: number, out: { [string]: CFrame })
	local k, n = c.k, #c.lengths
	local hand, dir = grip * c.root, grip.LookVector
	if c.still or (hand - c.hand).Magnitude > 12 * k or dt > 0.4 then
		-- Hangs straight down, and what is too long lies on the ground ahead.
		c.still = false
		local reach = 0
		local flat = Vector3.new(dir.X, 0, dir.Z)
		flat = if flat.Magnitude > 0.05 then flat.Unit else Vector3.new(0, 0, -1)
		local down = math.max(0.3 * k, hand.Y - floor - 0.4 * k)
		for i, len in c.lengths do
			reach += len
			c.at[i] = hand + Vector3.new(0, -math.min(reach, down), 0) + flat * math.max(0, reach - down)
			c.speed[i] = Vector3.zero
		end
		c.hand, c.dir = hand, dir
	end
	local steps = math.clamp(math.ceil(dt / STEP), 1, 24)
	local h = math.min(dt, 24 * STEP) / steps
	local h0, d0 = c.hand, c.dir
	if h > 1e-6 then
		for s = 1, steps do
			local u = s / steps
			local from = h0:Lerp(hand, u)
			local line = d0:Lerp(dir, u)
			line = if line.Magnitude > 0.01 then line.Unit else dir
			local before = table.clone(c.at)
			local reach = 0
			for i, len in c.lengths do
				reach += len
				local v = c.speed[i] + Vector3.new(0, -GRAVITY * k * 0.7 * (1 - taut) * h, 0)
				v += (from + line * reach - c.at[i]) * (PULL * PULL * taut * h)
				v *= math.exp(-(1.1 + PULL * 1.1 * taut) * h)
				c.at[i] += v * h
			end
			for _ = 1, 6 do
				local above, weight = from, 0 -- the hand does not give way
				for i, len in c.lengths do
					local mine = if i == n then 0.12 else 1 -- the iron basket is far heavier than a link
					local gap = c.at[i] - above
					local dist = math.max(1e-4, gap.Magnitude)
					local fix = gap * ((dist - len) / dist / (mine + weight))
					c.at[i] -= fix * mine
					if i > 1 then
						c.at[i - 1] += fix * weight
					end
					above, weight = c.at[i], mine
				end
				for i in c.lengths do
					local q = c.at[i]
					local low = floor + (if i >= n - 1 then 0.36 else 0.08) * k
					if q.Y < low then
						q = Vector3.new(q.X, low, q.Z)
					end
					-- Round the legs, not through them.
					local dx, dz = q.X - body.X, q.Z - body.Z
					local away = sqrt(dx * dx + dz * dz)
					local room = (if i >= n - 1 then 1.45 else 0.9) * k
					if i > 1 and away < room and away > 1e-3 and q.Y < body.Y + 1.2 * k then
						q = Vector3.new(body.X + dx / away * room, q.Y, body.Z + dz / away * room)
					end
					c.at[i] = q
				end
			end
			-- Last word to the links: no gaps.
			local above = from
			for i, len in c.lengths do
				local gap = c.at[i] - above
				c.at[i] = above + (if gap.Magnitude > 1e-4 then gap.Unit else line) * len
				above = c.at[i]
				local v = (c.at[i] - before[i]) / h
				if c.at[i].Y < floor + 0.45 * k then
					v *= math.exp(-5 * h) -- iron dragging over stones
				end
				local most = 90 * k
				c.speed[i] = if v.Magnitude > most then v.Unit * most else v
			end
		end
	end
	c.hand, c.dir = hand, dir
	local frame = grip.Rotation
	local above = hand
	for i = 1, n do
		local back = -(c.at[i] - above).Unit
		above = c.at[i]
		local y = frame.YVector - back * frame.YVector:Dot(back)
		if y.Magnitude < 0.05 then
			y = frame.ZVector - back * frame.ZVector:Dot(back)
		end
		y = y.Unit
		local turned = basis(y:Cross(back), y)
		out["Chain" .. i] = frame:Inverse() * turned
		frame = turned
	end
end

-- The cloak lies on the back and hangs straight below the hips. `blow` lifts it behind
-- (degrees, + is back), `side` swings it (+ to the right).
function PoseSolver.cloak(p: Pose, out: { [string]: CFrame }, blow: number, side: number)
	local lean = math.clamp(-(p[1] + p[7]), -25, 80) * (1 - math.min(1, math.abs(p[42] % 360) / 40))
	local a, b, c = blow * 0.35, blow * 0.75, blow * 0.6
	local curl = math.sin(math.min(math.pi, rad(math.abs(p[42] % 360)) / 2)) -- wrapped round the body in a roll
	lean += 170 * curl
	out.Cloak1 = CFrame.Angles(rad(math.min(0, -a)), 0, rad(side * 0.3))
	out.Cloak2 = CFrame.Angles(rad(math.clamp(lean * 0.42 - b, -60, 72)), 0, rad(side * 0.5))
	out.Cloak3 = CFrame.Angles(rad(math.clamp(lean * 0.4 - c, -55, 78)), 0, rad(side * 0.6))
end

function PoseSolver.new(): Pose
	return table.create(SIZE, 0)
end

function PoseSolver.copy(from: Pose, to: Pose)
	for i = 1, SIZE do
		to[i] = from[i]
	end
end

-- to = to + (target - to) * w, optionally weighted per channel.
function PoseSolver.blend(to: Pose, target: Pose, w: number, mask: Pose?)
	if mask then
		for i = 1, SIZE do
			to[i] += (target[i] - to[i]) * w * mask[i]
		end
	else
		for i = 1, SIZE do
			to[i] += (target[i] - to[i]) * w
		end
	end
end

-- A finished roll is no roll. Keeps a crossfade from unwinding it.
function PoseSolver.settle(p: Pose)
	local t = p[42] % 360
	p[42] = if t > 180 then t - 360 else t
end

-- Gaits are drawn walking forward. This points the steps along the real travel direction
-- (unit, root space) and turns the hips part of the way, so nobody skates sideways.
-- `reach` shortens the step, 0 is stepping on the spot.
function PoseSolver.steer(p: Pose, dirX: number, dirZ: number, reach: number)
	local turn = math.atan2(-dirX, -dirZ)
	if turn > math.pi / 2 then
		turn -= math.pi
	elseif turn < -math.pi / 2 then
		turn += math.pi
	end
	local deg = math.deg(turn) * 0.5 * reach
	p[2] += deg
	p[8] -= deg * 0.85
	for _, i in { 29, 35 } do
		local ahead = -p[i + 2] * reach
		p[i] += ahead * dirX
		p[i + 2] = ahead * dirZ
		p[i + 4] += deg
	end
end

return PoseSolver
