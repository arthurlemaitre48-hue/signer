--!strict
-- Every pose in the game, as numbers. Pure data plus a sampler; tests run this file as is.
--
-- Time
--   move  : phase 0..1 windup, 1..2 active (the server's hit window), 2..3 recovery
--   loop  : 0..1, `seconds` long (or one stride, for gaits)
--   once  : 0..1, stretched over `seconds` or over the state it belongs to
-- A key only lists what changes; everything else carries over from the key before.
-- Groups (degrees, see PoseSolver for signs)
--   Root Waist Neck {x,y,z}  Move {x,y,z} studs
--   RS LS {raise, twist, out}  RE LE {bend, twist}  RW LW {x,y,z}
--   RF LF {out, up, z, pitch, toes out, knee out}  Off  Tumble  Spin  Taut (chain flung out)  Lay (weapon on the ground)
-- For left limbs twist, out and yaw are mirrored here, so equal numbers mean mirrored poses.
local PoseSolver = require(script.Parent.PoseSolver)

type Pose = PoseSolver.Pose
export type Parts = { [string]: { number } | number }
export type Key = { t: number, ease: string, p: Parts }
export type Kind = "move" | "loop" | "once"
export type Clip = {
	name: string,
	kind: Kind,
	seconds: number,
	smooth: boolean, -- spline through the keys instead of easing between them
	stride: number, -- gaits: studs per loop on a 5.6 stud person
	times: { number },
	eases: { string },
	keys: { Pose },
}

local Clips = {}
local SIZE = PoseSolver.Size
local CH = PoseSolver.Channels :: { [string]: number }
local all: { [string]: Clip } = {}
Clips.all = all

local function write(p: Pose, parts: Parts)
	for name, v in parts do
		local at = CH[name]
		assert(at, `no channel {name}`)
		if type(v) == "number" then
			p[at] = v
			continue
		end
		local n = #v
		for i = 1, n do
			p[at + i - 1] = v[i]
		end
		if name == "LS" then
			p[at + 1] = -(v[2] or 0)
			p[at + 2] = -(v[3] or 0)
		elseif name == "LE" then
			p[at + 1] = -(v[2] or 0)
		elseif name == "LW" then
			p[at + 1] = -(v[2] or 0)
			p[at + 2] = -(v[3] or 0)
		elseif name == "RF" then
			p[at + 4] = -(v[5] or 0)
			p[at + 5] = -(v[6] or 0)
		elseif name == "LF" then
			p[at] = -v[1]
			p[at + 4] = v[5] or 0
			p[at + 5] = v[6] or 0
		end
	end
end

local function with(base: Parts, change: Parts): Parts
	local out = table.clone(base)
	for k, v in change do
		out[k] = v
	end
	return out
end

local function clip(name: string, kind: Kind, seconds: number, keys: { Key }, smooth: boolean?, stride: number?)
	local c: Clip = { name = name, kind = kind, seconds = seconds, smooth = smooth == true, stride = stride or 0, times = {}, eases = {}, keys = {} }
	local now = PoseSolver.new()
	for i, k in keys do
		write(now, k.p)
		assert(i == 1 or k.t > c.times[i - 1], `{name}: keys out of order`)
		c.times[i], c.eases[i], c.keys[i] = k.t, k.ease, table.clone(now)
	end
	all[name] = c
end

local function key(t: number, ease: string, p: Parts): Key
	return { t = t, ease = ease, p = p }
end

local EASE: { [string]: (number) -> number } = {
	linear = function(u)
		return u
	end,
	["in"] = function(u) -- weight starting to move
		return u * u
	end,
	out = function(u) -- weight coming to rest
		return 1 - (1 - u) * (1 - u)
	end,
	inout = function(u)
		return u * u * (3 - 2 * u)
	end,
	settle = function(u) -- quick, then a long soft landing
		local v = 1 - u
		return 1 - v * v * v * v
	end,
	over = function(u) -- goes a little past and comes back
		local v = u - 1
		return 1 + v * v * (2.4 * v + 1.4)
	end,
}
Clips.Ease = EASE

-- Writes the pose at time t into `out`.
function Clips.sample(c: Clip, t: number, out: Pose)
	local times, keys = c.times, c.keys
	local n = #times
	if c.kind == "loop" then
		t = t % 1
	end
	if t <= times[1] or n == 1 then
		PoseSolver.copy(keys[1], out)
		return
	end
	if t >= times[n] then
		PoseSolver.copy(keys[n], out)
		return
	end
	local i = 1
	while times[i + 1] < t do
		i += 1
	end
	local a, b = keys[i], keys[i + 1]
	local t0, t1 = times[i], times[i + 1]
	local u = (t - t0) / (t1 - t0)
	if not c.smooth then
		u = EASE[c.eases[i + 1]](u)
		for ch = 1, SIZE do
			out[ch] = a[ch] + (b[ch] - a[ch]) * u
		end
		return
	end
	-- Hermite spline with finite-difference tangents; loops wrap (last key equals the first).
	local loop = c.kind == "loop"
	local ip = if i > 1 then i - 1 elseif loop then n - 1 else 1
	local inx = if i + 1 < n then i + 2 elseif loop then 2 else n
	local tp = if i > 1 then times[ip] elseif loop then times[ip] - 1 else t0
	local tn = if i + 1 < n then times[inx] elseif loop then times[inx] + 1 else t1
	local p, q = keys[ip], keys[inx]
	local h = t1 - t0
	local u2, u3 = u * u, u * u * u
	local h00, h10, h01, h11 = 2 * u3 - 3 * u2 + 1, u3 - 2 * u2 + u, -2 * u3 + 3 * u2, u3 - u2
	local ma, mb = h / (t1 - tp), h / (tn - t0)
	for ch = 1, SIZE do
		out[ch] = h00 * a[ch] + h10 * (b[ch] - p[ch]) * ma + h01 * b[ch] + h11 * (q[ch] - a[ch]) * mb
	end
end

-- "Hallvard.BossSlam", then "Oar.BossSlam", then "BossSlam".
local found: { [string]: Clip } = {}
function Clips.get(name: string, rig: string, weapon: string): Clip?
	local id = rig .. "/" .. weapon .. "/" .. name
	local hit = found[id]
	if not hit then
		hit = all[rig .. "." .. name] or all[weapon .. "." .. name] or all[name]
		if hit then
			found[id] = hit
		end
	end
	return hit
end

-- Seconds into a move -> phase 0..3.
function Clips.phase(t: number, windup: number, active: number, recover: number): number
	if t < windup then
		return math.max(0, t / windup)
	elseif t < windup + active then
		return 1 + (t - windup) / active
	end
	return math.min(3, 2 + (t - windup - active) / recover)
end

------------------------------------------------------------------------------------------
-- Stances
------------------------------------------------------------------------------------------
local FEET_EASY: Parts = { RF = { 0.06, 0, 0.12, 0, 14, 0 }, LF = { 0.06, 0, -0.1, 0, 10, 0 } }

local STAND: Parts = with(FEET_EASY, {
	Root = { 0, -4, -1.5 }, Move = { 0.05, -0.05, 0 }, Waist = { -2, -2, 2 }, Neck = { -2, 6, 0 },
	RS = { 4, -8, 9 }, RE = { 16, -8 }, RW = { -52, 0, 0 },
	LS = { 2, 6, 8 }, LE = { 18, 10 }, LW = { 0, 0, 0 }, Off = 0, Tumble = 0, Spin = 0,
})

-- Left foot and shoulder forward, axe low and ready, knees soft.
local GUARD: Parts = {
	Root = { -7, -24, 0 }, Move = { 0, -0.24, 0.04 }, Waist = { -8, -10, 0 }, Neck = { 9, 32, 0 },
	RS = { 14, -10, 20 }, RE = { 74, -24 }, RW = { -30, 0, 0 },
	LS = { 34, 10, 6 }, LE = { 78, 30 }, LW = { 0, 0, 0 },
	RF = { 0.14, 0, 0.62, 0, 38, 0 }, LF = { 0.08, 0, -0.5, 0, 4, 0 }, Off = 0, Tumble = 0, Spin = 0,
}

-- The oar: both hands, blade up and ahead, butt by the left hip.
local OAR_GUARD: Parts = with(GUARD, {
	Root = { -6, -30, 0 }, Move = { 0, -0.26, 0.06 }, Waist = { -8, -6, 0 }, Neck = { 9, 34, 0 },
	RS = { 30, 0, 2 }, RE = { 62, -30 }, RW = { -48, 0, 0 }, Off = 1,
	RF = { 0.2, 0, 0.7, 0, 42, 0 }, LF = { 0.12, 0, -0.55, 0, 6, 0 },
})

-- Drowned men stand like coats on a hook.
local HUNCH: Parts = {
	Root = { -10, 6, 3 }, Move = { 0.06, -0.2, 0.06 }, Waist = { -26, 4, -5 }, Neck = { 22, -6, 9 },
	RS = { 26, 6, 10 }, RE = { 22, -14 }, RW = { -62, 0, 0 },
	LS = { 34, 0, 4 }, LE = { 14, 0 }, LW = { -14, 0, 0 },
	RF = { 0.06, 0, 0.2, 0, 24, 0 }, LF = { 0.04, 0, -0.16, 0, -4, 0 }, Off = 0, Tumble = 0, Spin = 0,
}
local HUNCH_READY: Parts = with(HUNCH, {
	Root = { -14, -16, 2 }, Move = { 0.02, -0.34, 0.05 }, Waist = { -24, -10, -3 }, Neck = { 26, 22, 6 },
	RS = { 30, -6, 24 }, RE = { 62, -20 }, RW = { -30, 0, 0 }, LS = { 52, 0, 10 }, LE = { 34, 0 },
	RF = { 0.12, 0, 0.55, 0, 34, 0 }, LF = { 0.06, 0, -0.42, 0, 4, 0 },
})

-- Behind the boards: shield across the body, axe waiting at the hip.
local SHIELD_UP: Parts = {
	Root = { -9, -30, 0 }, Move = { 0, -0.32, 0.06 }, Waist = { -10, -8, 0 }, Neck = { 10, 36, 0 },
	RS = { -6, -8, 22 }, RE = { 84, -20 }, RW = { -34, 0, 0 },
	LS = { 36, 42, 2 }, LE = { 112, 0 }, LW = { 0, 0, 0 },
	RF = { 0.16, 0, 0.62, 0, 42, 0 }, LF = { 0.08, 0, -0.55, 0, 4, 0 }, Off = 0, Tumble = 0, Spin = 0,
}

------------------------------------------------------------------------------------------
-- Idles
------------------------------------------------------------------------------------------
clip("Idle", "loop", 5.2, {
	key(0, "", STAND),
	key(0.3, "", { Waist = { -4, 0, 2 }, Neck = { 0, 10, 1 }, RS = { 6, -8, 10 }, LS = { 4, 6, 9 }, Move = { 0.05, -0.065, 0 } }),
	key(0.62, "", { Root = { 0, -2, 1 }, Move = { -0.04, -0.06, 0 }, Waist = { -2, 2, -1 }, Neck = { -1, -7, 0 }, RS = { 4, -8, 8 }, LS = { 2, 6, 8 } }),
	key(1, "", STAND),
}, true)

clip("CombatIdle", "loop", 2.6, {
	key(0, "", GUARD),
	key(0.5, "", { Move = { 0.03, -0.29, 0 }, Waist = { -10, -8, 0 }, Neck = { 10, 30, 0 }, RS = { 17, -10, 21 }, RE = { 70, -24 }, LS = { 38, 10, 7 }, LE = { 74, 30 } }),
	key(1, "", GUARD),
}, true)

clip("Oar.Idle", "loop", 5.4, { -- upright beside him like a staff
	key(0, "", with(STAND, { RS = { 26, -10, 14 }, RE = { 66, -10 }, RW = { -6, 0, 0 }, Root = { 0, -8, 0 } })),
	key(0.5, "", { Waist = { -4, 0, 1 }, Neck = { 0, -4, 0 }, RS = { 28, -10, 15 }, Move = { 0.05, -0.08, 0 }, LS = { 5, 6, 9 } }),
	key(1, "", with(STAND, { RS = { 26, -10, 14 }, RE = { 66, -10 }, RW = { -6, 0, 0 }, Root = { 0, -8, 0 } })),
}, true)

clip("Oar.CombatIdle", "loop", 3.2, {
	key(0, "", OAR_GUARD),
	key(0.5, "", { Move = { 0.03, -0.33, 0.02 }, Waist = { -11, -4, 0 }, RS = { 33, 0, 3 }, RE = { 58, -30 } }),
	key(1, "", OAR_GUARD),
}, true)

clip("Draugr.Idle", "loop", 6.5, {
	key(0, "", HUNCH),
	key(0.28, "", { Root = { -10, 2, -2 }, Move = { -0.05, -0.22, 0.02 }, Waist = { -29, -2, 3 }, Neck = { 27, 8, -8 }, LS = { 38, 0, 5 } }),
	key(0.6, "", { Root = { -12, 5, -1 }, Waist = { -32, 0, 0 }, Neck = { 12, 2, -4 }, RS = { 32, 6, 9 }, LS = { 40, 0, 2 } }),
	key(1, "", HUNCH),
}, true)
clip("Draugr.CombatIdle", "loop", 2.9, {
	key(0, "", HUNCH_READY),
	key(0.45, "", { Move = { -0.06, -0.38, 0.0 }, Waist = { -28, -6, 3 }, Neck = { 28, 18, -5 }, RS = { 34, -6, 22 }, LS = { 58, 0, 12 }, LE = { 28, 0 } }),
	key(1, "", HUNCH_READY),
}, true)
clip("Shieldman.Idle", "loop", 5, {
	key(0, "", with(STAND, { Waist = { -8, -2, 1 }, Neck = { 5, 5, 0 }, LS = { 10, 20, 8 }, LE = { 48, 0 } })),
	key(0.5, "", { Waist = { -11, 0, 0 }, Neck = { 9, -4, 0 }, LS = { 13, 20, 9 } }),
	key(1, "", with(STAND, { Waist = { -8, -2, 1 }, Neck = { 5, 5, 0 }, LS = { 10, 20, 8 }, LE = { 48, 0 } })),
}, true)
local SHIELD_READY = with(SHIELD_UP, { LS = { 18, 42, 10 }, LE = { 110, 0 }, Move = { 0, -0.26, 0.05 } })
clip("Shieldman.CombatIdle", "loop", 2.8, {
	key(0, "", SHIELD_READY),
	key(0.5, "", { Move = { 0.02, -0.31, 0 }, LS = { 22, 42, 11 }, RS = { -3, -8, 23 } }),
	key(1, "", SHIELD_READY),
}, true)

------------------------------------------------------------------------------------------
-- Blocking
------------------------------------------------------------------------------------------
-- Haft across the body, head turned behind the forearm.
local BLOCK: Parts = with(GUARD, {
	Root = { -6, -26, 0 }, Move = { 0, -0.34, 0.14 }, Waist = { -10, 6, 0 }, Neck = { 12, 20, 0 },
	RS = { 58, 0, 6 }, RE = { 84, 62 }, RW = { -8, 0, 0 }, LS = { 62, 20, -4 }, LE = { 84, 20 }, Off = 0,
})
clip("Block", "loop", 2.4, { key(0, "", BLOCK), key(0.5, "", { Move = { 0, -0.37, 0.13 }, RS = { 60, 0, 6 } }), key(1, "", BLOCK) }, true)
local OAR_BLOCK = with(OAR_GUARD, { Move = { 0, -0.36, 0.16 }, Waist = { -6, 10, 0 }, Neck = { 9, 20, 0 }, RS = { 62, 0, 18 }, RE = { 66, 40 }, RW = { -20, 0, 0 } })
clip("Oar.Block", "loop", 2.6, { key(0, "", OAR_BLOCK), key(0.5, "", { Move = { 0, -0.39, 0.15 } }), key(1, "", OAR_BLOCK) }, true)
clip("Shieldman.Block", "loop", 2.6, { key(0, "", SHIELD_UP), key(0.5, "", { Move = { 0, -0.36, 0.05 } }), key(1, "", SHIELD_UP) }, true)

-- Added on top of a block: the blow drives them down and back, then they push up again.
clip("BlockHit", "once", 0.34, {
	key(0, "", {}),
	key(0.18, "out", { Root = { 6, 0, 0 }, Move = { 0, -0.14, 0.26 }, Waist = { 9, 4, 0 }, Neck = { -10, 0, 4 }, RS = { -14, 0, 0 }, RE = { 14, 0 }, LS = { -16, 0, 0 }, LE = { 12, 0 } }),
	key(1, "inout", { Root = { 0, 0, 0 }, Move = { 0, 0, 0 }, Waist = { 0, 0, 0 }, Neck = { 0, 0, 0 }, RS = { 0, 0, 0 }, RE = { 0, 0 }, LS = { 0, 0, 0 }, LE = { 0, 0 } }),
})
-- Added on top of anything when hurt without staggering.
clip("Flinch", "once", 0.38, {
	key(0, "", {}),
	key(0.2, "out", { Root = { 3, 0, 0 }, Move = { 0, -0.07, 0.1 }, Waist = { -9, 13, 5 }, Neck = { -13, 10, 8 }, RS = { -9, 0, 6 }, LS = { 14, 0, 9 }, LE = { 14, 0 } }),
	key(1, "inout", { Root = { 0, 0, 0 }, Move = { 0, 0, 0 }, Waist = { 0, 0, 0 }, Neck = { 0, 0, 0 }, RS = { 0, 0, 0 }, LS = { 0, 0, 0 }, LE = { 0, 0 } }),
})

------------------------------------------------------------------------------------------
-- Gaits. One loop is a full stride: right heel lands at 0, left at 0.5.
------------------------------------------------------------------------------------------
type Gait = {
	stride: number, -- studs per loop
	duty: number, -- share of the loop a foot is down
	lift: number, -- how high the passing foot comes
	heel: number, -- toes up when landing
	push: number, -- heel lift when leaving
	drop: number, -- hips lower than standing
	bob: number,
	bobAt: number, -- where in the half stride the hips are lowest
	sway: number,
	hips: number, -- pelvis turn
	twist: number, -- chest turn against it
	width: number, -- feet out (+) or in (-)
	toes: number,
	lag: number?, -- shifts the left foot, a limp
	arms: number, -- swing in degrees
	bend: number, -- extra elbow bend with the swing
	pose: Parts, -- carried upper body
	center: number, -- where the stance is centred, + behind the hips
}

local function gait(name: string, g: Gait)
	local keys: { Key } = {}
	local reach = g.stride * g.duty
	local function foot(ph: number, side: number): { number }
		ph %= 1
		local z, y, pitch
		if ph < g.duty then
			-- On the ground: moves back exactly as fast as the body goes forward.
			local u = ph / g.duty
			z = -reach / 2 + reach * u
			y = 0
			pitch = if u < 0.18 then g.heel * (1 - u / 0.18) elseif u > 0.55 then -g.push * ((u - 0.55) / 0.45) ^ 1.6 else 0
		else
			local u = (ph - g.duty) / (1 - g.duty)
			local e = u * u * (3 - 2 * u)
			z = reach / 2 - reach * e
			y = g.lift * math.sin(math.pi * u ^ 0.8) ^ 1.2
			pitch = if u < 0.75 then -g.push + (g.push + g.heel) * (u / 0.75) else g.heel
		end
		return { g.width, y, z + g.center, pitch, g.toes + (if side > 0 then 3 else 0), 0 }
	end
	local base = g.pose
	local function v(group: string, i: number): number
		local x = base[group]
		return if type(x) == "table" then x[i] or 0 else 0
	end
	for i = 0, 24 do
		local ph = i / 24
		local a = 2 * math.pi * ph
		local swing = math.cos(a) -- +1 right foot ahead
		local low = math.cos(2 * (a - 2 * math.pi * g.bobAt))
		local side = math.sin(a) -- +1 weight on the right foot
		table.insert(keys, key(ph, "", {
			Root = { v("Root", 1) - 1.5 * low, v("Root", 2) + g.hips * swing, v("Root", 3) + g.sway * 22 * side },
			Move = { v("Move", 1) + g.sway * side, -g.drop - g.bob * low, v("Move", 3) },
			Waist = { v("Waist", 1) + 2 * low, v("Waist", 2) - g.twist * swing, v("Waist", 3) - g.sway * 26 * side },
			Neck = { v("Neck", 1) - low, v("Neck", 2) + (g.twist - g.hips) * swing * 0.9, v("Neck", 3) },
			RS = { v("RS", 1) - g.arms * 0.65 * swing, v("RS", 2), v("RS", 3) },
			RE = { v("RE", 1) - g.bend * 0.6 * swing, v("RE", 2) },
			RW = { v("RW", 1), v("RW", 2), v("RW", 3) },
			LS = { v("LS", 1) + g.arms * swing, v("LS", 2), v("LS", 3) },
			LE = { v("LE", 1) + g.bend * swing, v("LE", 2) },
			LW = { v("LW", 1), v("LW", 2), v("LW", 3) },
			RF = foot(ph, 1),
			LF = foot(ph + 0.5 + (g.lag or 0), -1),
			Off = if type(base.Off) == "number" then base.Off else 0,
		}))
	end
	clip(name, "loop", 1, keys, true, g.stride)
end

local WALK_ARMS: Parts = with(STAND, { Root = { -2, 0, 0 }, Move = { 0, 0, 0 }, Waist = { -3, 0, 0 }, Neck = { 2, 0, 0 }, RS = { 4, -8, 10 }, RE = { 26, -10 }, RW = { -46, 0, 0 }, LS = { 3, 6, 8 }, LE = { 26, 10 } })
local JOG_ARMS: Parts = with(WALK_ARMS, { Root = { -7, 0, 0 }, Waist = { -7, 0, 0 }, Neck = { 9, 0, 0 }, RS = { 0, -8, 14 }, RE = { 62, -14 }, RW = { -34, 0, 0 }, LS = { 2, 8, 12 }, LE = { 70, 12 } })
local RUN_ARMS: Parts = with(JOG_ARMS, { Root = { -14, 0, 0 }, Waist = { -10, 0, 0 }, Neck = { 18, 0, 0 }, RS = { -4, -8, 17 }, RE = { 78, -16 }, LE = { 86, 12 } })

gait("Walk", { stride = 4.4, duty = 0.6, lift = 0.26, heel = 16, push = 38, drop = 0.1, bob = 0.045, bobAt = 0.04, sway = 0.07, hips = 7, twist = 11, width = -0.06, toes = 7, arms = 17, bend = 7, pose = WALK_ARMS, center = 0.02 })
gait("Jog", { stride = 6.7, duty = 0.4, lift = 0.62, heel = 10, push = 50, drop = 0.2, bob = 0.11, bobAt = 0.2, sway = 0.05, hips = 10, twist = 17, width = -0.1, toes = 5, arms = 27, bend = 12, pose = JOG_ARMS, center = 0.05 })
gait("Run", { stride = 10.4, duty = 0.275, lift = 1.0, heel = 5, push = 58, drop = 0.24, bob = 0.15, bobAt = 0.15, sway = 0.04, hips = 13, twist = 22, width = -0.15, toes = 3, arms = 42, bend = 14, pose = RUN_ARMS, center = 0.12 })
gait("BlockWalk", { stride = 4.2, duty = 0.62, lift = 0.17, heel = 8, push = 24, drop = 0.34, bob = 0.03, bobAt = 0.04, sway = 0.06, hips = 4, twist = 4, width = 0.12, toes = 16, arms = 0, bend = 0, pose = with(BLOCK, { Root = { -7, -8, 0 }, Waist = { -10, -8, 0 }, Neck = { 12, 16, 0 }, Move = { 0, 0, 0 } }), center = 0.04 })

local OAR_CARRY: Parts = with(OAR_GUARD, { Root = { -6, -10, 0 }, Waist = { -6, -12, 0 }, Neck = { 9, 20, 0 }, Move = { 0, 0, 0 } })
gait("Oar.Walk", { stride = 4.7, duty = 0.62, lift = 0.3, heel = 15, push = 36, drop = 0.18, bob = 0.07, bobAt = 0.05, sway = 0.11, hips = 8, twist = 9, width = 0.05, toes = 14, arms = 4, bend = 2, pose = OAR_CARRY, center = 0.02 })
gait("Oar.Jog", { stride = 6.6, duty = 0.46, lift = 0.5, heel = 12, push = 46, drop = 0.26, bob = 0.1, bobAt = 0.17, sway = 0.09, hips = 10, twist = 12, width = 0.02, toes = 11, arms = 5, bend = 3, pose = with(OAR_CARRY, { Root = { -10, -8, 0 }, Neck = { 14, 18, 0 } }), center = 0.05 })
gait("Oar.Run", { stride = 10, duty = 0.29, lift = 0.9, heel = 5, push = 56, drop = 0.28, bob = 0.14, bobAt = 0.15, sway = 0.06, hips = 12, twist = 14, width = -0.1, toes = 5, arms = 7, bend = 4, pose = with(OAR_CARRY, { Root = { -15, -6, 0 }, Neck = { 19, 16, 0 } }), center = 0.1 })
gait("Oar.BlockWalk", { stride = 4.2, duty = 0.62, lift = 0.18, heel = 8, push = 24, drop = 0.34, bob = 0.03, bobAt = 0.04, sway = 0.07, hips = 4, twist = 4, width = 0.14, toes = 18, arms = 0, bend = 0, pose = with(OAR_BLOCK, { Root = { -7, -10, 0 }, Move = { 0, 0, 0 } }), center = 0.04 })

-- One leg drags. The left foot lands late and barely clears the ground.
local SHUFFLE: Parts = with(HUNCH, { Root = { -13, 0, 0 }, Move = { 0, 0, 0 }, Waist = { -24, 0, 0 }, Neck = { 27, 0, 5 } })
gait("Draugr.Walk", { stride = 3.7, duty = 0.66, lift = 0.1, heel = 5, push = 30, drop = 0.24, bob = 0.05, bobAt = 0.06, sway = 0.15, hips = 9, twist = 5, width = 0.02, toes = 12, lag = 0.07, arms = 7, bend = 2, pose = SHUFFLE, center = 0.05 })
gait("Draugr.Jog", { stride = 5.6, duty = 0.5, lift = 0.3, heel = 6, push = 44, drop = 0.32, bob = 0.09, bobAt = 0.14, sway = 0.13, hips = 12, twist = 10, width = -0.02, toes = 9, lag = 0.05, arms = 12, bend = 5, pose = with(HUNCH_READY, { Root = { -19, 0, 0 }, Move = { 0, 0, 0 }, Waist = { -22, 0, 0 }, Neck = { 32, 0, 4 } }), center = 0.1 })
gait("Shieldman.Walk", { stride = 4.3, duty = 0.62, lift = 0.24, heel = 14, push = 34, drop = 0.18, bob = 0.05, bobAt = 0.05, sway = 0.09, hips = 6, twist = 6, width = 0.04, toes = 12, arms = 5, bend = 3, pose = with(SHIELD_READY, { Root = { -6, -10, 0 }, Move = { 0, 0, 0 }, Waist = { -9, -10, 0 }, Neck = { 9, 20, 0 } }), center = 0.03 })
gait("Shieldman.Jog", { stride = 6, duty = 0.47, lift = 0.42, heel = 10, push = 44, drop = 0.28, bob = 0.09, bobAt = 0.17, sway = 0.08, hips = 9, twist = 8, width = 0, toes = 10, arms = 7, bend = 4, pose = with(SHIELD_READY, { Root = { -10, -10, 0 }, Move = { 0, 0, 0 }, Waist = { -10, -10, 0 }, Neck = { 14, 20, 0 } }), center = 0.06 })
gait("Shieldman.BlockWalk", { stride = 4, duty = 0.64, lift = 0.16, heel = 8, push = 22, drop = 0.36, bob = 0.03, bobAt = 0.04, sway = 0.07, hips = 4, twist = 4, width = 0.12, toes = 18, arms = 0, bend = 0, pose = with(SHIELD_UP, { Root = { -8, -14, 0 }, Move = { 0, 0, 0 }, Waist = { -10, -12, 0 }, Neck = { 11, 26, 0 } }), center = 0.04 })

------------------------------------------------------------------------------------------
-- The player's axe
------------------------------------------------------------------------------------------
-- Down across the body from the right shoulder.
clip("Light1", "move", 0, {
	key(0, "", GUARD),
	key(0.62, "out", { Root = { -2, -38, 0 }, Move = { 0.1, -0.3, 0.22 }, Waist = { 2, -28, 4 }, Neck = { 4, 58, 0 }, RS = { 112, 0, 40 }, RE = { 98, -30 }, RW = { -4, 0, 0 }, LS = { 58, 0, -6 }, LE = { 62, 20 } }),
	key(1, "in", { Root = { -6, -18, 0 }, Move = { 0.02, -0.3, 0 }, Waist = { -4, -16, 2 }, Neck = { 6, 32, 0 }, RS = { 120, 0, 30 }, RE = { 84, -40 }, RW = { -12, 0, 0 }, LF = { 0.1, 0.12, -0.75, 10, 4, 0 }, LS = { 44, 0, 8 } }),
	key(1.5, "linear", { Root = { -12, 12, 0 }, Move = { -0.08, -0.4, -0.34 }, Waist = { -16, 14, -4 }, Neck = { 16, -20, 0 }, RS = { 76, 0, -4 }, RE = { 16, -50 }, RW = { -58, 0, 0 }, LF = { 0.1, 0, -1.0, 0, 4, 0 }, RF = { 0.14, 0, 0.62, -16, 38, 0 }, LS = { 4, 0, 30 }, LE = { 48, 20 } }),
	key(2, "out", { Root = { -14, 24, 0 }, Move = { -0.12, -0.46, -0.42 }, Waist = { -20, 26, -6 }, Neck = { 22, -40, 0 }, RS = { 36, 0, -40 }, RE = { 26, -60 }, RW = { -56, 0, 0 }, RF = { 0.14, 0, 0.62, -26, 38, 0 }, LS = { -14, 0, 34 } }),
	key(2.35, "settle", { Root = { -13, 27, 0 }, Waist = { -21, 30, -6 }, RS = { 28, 0, -50 }, RE = { 34, -60 } }),
	key(3, "inout", GUARD),
})

-- Backhand, level, from the left hip.
clip("Light2", "move", 0, {
	key(0, "", with(GUARD, { Root = { -10, 14, 0 }, Waist = { -14, 16, 0 }, Neck = { 14, -20, 0 }, RS = { 40, 0, -36 }, RE = { 50, 0 }, LF = { 0.1, 0, -0.85, 0, 4, 0 }, Move = { -0.06, -0.36, -0.2 } })),
	key(0.6, "out", { Root = { -8, 32, 0 }, Move = { -0.14, -0.4, -0.12 }, Waist = { -8, 34, 0 }, Neck = { 10, -56, 0 }, RS = { 84, 0, -56 }, RE = { 88, 60 }, RW = { -16, 0, 0 }, LS = { 30, 0, 24 }, LE = { 70, 20 } }),
	key(1, "in", { Root = { -9, 18, 0 }, Waist = { -10, 24, 0 }, Neck = { 12, -36, 0 }, RS = { 86, 0, -48 }, RE = { 76, 74 }, RW = { -24, 0, 0 }, Move = { -0.08, -0.4, -0.2 } }),
	key(1.5, "linear", { Root = { -10, -10, 0 }, Move = { 0.02, -0.42, -0.36 }, Waist = { -12, -8, 0 }, Neck = { 14, 16, 0 }, RS = { 82, 0, 6 }, RE = { 16, 84 }, RW = { -58, 0, 0 }, LS = { -10, 0, 26 }, LE = { 44, 20 }, RF = { 0.14, 0, 0.62, -20, 38, 0 } }),
	key(2, "out", { Root = { -8, -30, 0 }, Move = { 0.1, -0.4, -0.3 }, Waist = { -8, -28, 0 }, Neck = { 10, 50, 0 }, RS = { 74, 0, 58 }, RE = { 18, 84 }, RW = { -56, 0, 0 }, LS = { -22, 0, 24 } }),
	key(2.35, "settle", { Root = { -8, -34, 0 }, Waist = { -7, -34, 0 }, RS = { 70, 0, 68 }, RE = { 26, 80 } }),
	key(3, "inout", GUARD),
})

-- A full step through and the axe comes straight down.
clip("Light3", "move", 0, {
	key(0, "", GUARD),
	key(0.6, "out", { Root = { 6, -22, 0 }, Move = { 0, -0.12, 0.2 }, Waist = { 12, -14, 0 }, Neck = { -8, 32, 0 }, RS = { 168, 0, 10 }, RE = { 64, -8 }, RW = { 4, 0, 0 }, LS = { 84, 0, 4 }, LE = { 40, 10 }, RF = { 0.14, 0.1, 0.5, -34, 24, 0 } }),
	key(1, "in", { Root = { 2, -6, 0 }, Move = { 0, -0.1, -0.12 }, Waist = { 14, -10, 0 }, Neck = { -6, 16, 0 }, RS = { 172, 0, 8 }, RE = { 76, -8 }, RW = { 10, 0, 0 }, RF = { 0.08, 0.42, -0.35, 6, 10, 0 }, LF = { 0.08, 0, -0.45, -12, 8, 0 } }),
	key(1.5, "linear", { Root = { -14, 12, 0 }, Move = { 0, -0.42, -0.66 }, Waist = { -20, 8, 0 }, Neck = { 22, -16, 0 }, RS = { 84, 0, -8 }, RE = { 10, -8 }, RW = { -52, 0, 0 }, RF = { 0.1, 0, -1.2, 0, 10, 0 }, LF = { 0.08, 0, -0.35, -34, 14, 0 }, LS = { 0, 0, 24 } }),
	key(2, "out", { Root = { -22, 16, 0 }, Move = { 0, -0.66, -0.78 }, Waist = { -30, 12, 0 }, Neck = { 38, -22, 0 }, RS = { 44, 0, -14 }, RE = { 12, -8 }, RW = { -48, 0, 0 }, LS = { -24, 0, 26 } }),
	key(2.4, "settle", { Root = { -23, 17, 0 }, Move = { 0, -0.7, -0.78 }, RS = { 38, 0, -16 } }),
	key(3, "inout", with(GUARD, { RF = { 0.14, 0, 0.62, 0, 38, 0 } })),
})

-- Both hands. The weight sinks into the back leg, waits, then everything goes at once.
clip("Heavy", "move", 0, {
	key(0, "", GUARD),
	key(0.4, "inout", { Root = { -4, -44, 0 }, Move = { 0.12, -0.42, 0.34 }, Waist = { -4, -26, 4 }, Neck = { 8, 62, 0 }, RS = { 40, 0, 26 }, RE = { 88, -20 }, RW = { 0, 0, 0 }, Off = 1 }),
	key(0.78, "inout", { Root = { 6, -36, 0 }, Move = { 0.1, -0.3, 0.36 }, Waist = { 16, -20, 4 }, Neck = { -6, 50, 0 }, RS = { 150, 0, 14 }, RE = { 88, -6 }, RW = { 8, 0, 0 }, LF = { 0.08, 0, -0.5, 8, 4, 0 } }),
	key(0.92, "out", { Root = { 8, -38, 0 }, Waist = { 19, -21, 4 }, RS = { 156, 0, 13 }, RE = { 94, -6 } }),
	key(1, "in", { Root = { 2, -24, 0 }, Move = { 0.04, -0.28, 0.06 }, Waist = { 16, -16, 2 }, Neck = { -4, 36, 0 }, RS = { 158, 0, 10 }, RE = { 90, -6 }, LF = { 0.1, 0.18, -0.8, 14, 4, 0 }, RF = { 0.14, 0, 0.62, -14, 38, 0 } }),
	key(1.5, "linear", { Root = { -18, 4, 0 }, Move = { -0.06, -0.52, -0.44 }, Waist = { -24, 6, 0 }, Neck = { 30, -8, 0 }, RS = { 86, 0, -10 }, RE = { 14, -6 }, RW = { -46, 0, 0 }, LF = { 0.1, 0, -1.2, 0, 4, 0 }, RF = { 0.14, 0, 0.62, -30, 38, 0 } }),
	key(2, "out", { Root = { -28, 10, 0 }, Move = { -0.08, -0.82, -0.58 }, Waist = { -36, 10, 0 }, Neck = { 48, -14, 0 }, RS = { 52, 0, -18 }, RE = { 12, -6 }, RW = { -42, 0, 0 }, RF = { 0.14, 0, 0.62, -42, 38, 0 } }),
	key(2.45, "settle", { Root = { -29, 11, 0 }, Move = { -0.08, -0.88, -0.58 }, RS = { 47, 0, -19 } }),
	key(3, "inout", GUARD),
})

-- Thrown shoulder first over the ground, up on the feet again with bent knees.
local TUCK: Parts = {
	Root = { -34, 0, 0 }, Move = { 0, -1.3, 0.1 }, Waist = { -84, 0, 0 }, Neck = { -40, 0, 0 },
	RS = { 74, 0, 4 }, RE = { 70, -50 }, RW = { -10, 0, 0 }, LS = { 84, 20, -6 }, LE = { 104, 20 },
	RF = { 0.02, 0.36, 0.1, -20, 8, 10 }, LF = { 0.02, 0.44, -0.12, -20, 8, 10 }, Off = 0, Spin = 1,
}
clip("Dodge", "move", 0, {
	key(1, "", with(GUARD, { Spin = 0.3, Move = { 0, -0.6, -0.1 }, Root = { -20, -10, 0 }, Waist = { -24, 0, 0 } })),
	key(1.2, "out", with(TUCK, { Tumble = -46 })),
	key(1.75, "linear", with(TUCK, { Tumble = -262 })),
	key(2.0, "linear", with(TUCK, { Tumble = -336, Move = { 0, -1.1, 0.1 } })),
	key(2.3, "out", with(GUARD, { Tumble = -360, Spin = 0.7, Root = { -22, -10, 0 }, Move = { 0, -0.95, 0 }, Waist = { -22, -4, 0 }, Neck = { 30, 16, 0 }, LS = { 24, 0, 24 } })),
	key(3, "inout", with(GUARD, { Tumble = -360 })),
})

-- A short beat with the haft: catches and turns the blow aside.
clip("Parry", "move", 0, {
	key(1, "", with(GUARD, { Root = { -4, -36, 0 }, Waist = { -4, -20, 0 }, Neck = { 6, 52, 0 }, RS = { 54, 0, 34 }, RE = { 92, 10 }, RW = { -4, 0, 0 } })),
	key(1.35, "out", { Root = { -8, -6, 0 }, Move = { 0, -0.34, -0.16 }, Waist = { -8, 12, 0 }, Neck = { 12, -4, 0 }, RS = { 82, 0, -6 }, RE = { 66, 56 }, RW = { -14, 0, 0 }, LS = { 60, 10, 6 }, LE = { 80, 10 } }),
	key(2, "out", { Root = { -8, 6, 0 }, Waist = { -8, 26, 0 }, Neck = { 12, -26, 0 }, RS = { 88, 0, -28 }, RE = { 60, 70 } }),
	key(2.3, "settle", { RS = { 86, 0, -34 }, Waist = { -8, 29, 0 } }),
	key(3, "inout", GUARD),
})

-- The horn comes up in the left hand. Head back, three swallows, breath out.
clip("Drink", "move", 0, {
	key(0, "", GUARD),
	key(0.3, "inout", with(STAND, { Root = { -4, -8, 0 }, Move = { 0, -0.12, 0 }, Waist = { -8, -10, -3 }, Neck = { -14, 16, 4 }, LS = { 4, 0, 6 }, LE = { 34, 0 } })),
	key(0.75, "inout", { Root = { 0, -4, 0 }, Waist = { 4, -4, 0 }, Neck = { 14, 4, 0 }, LS = { 74, 0, -4 }, LE = { 128, 50 }, LW = { -10, 0, 0 } }),
	key(1, "out", { Waist = { 9, -4, 0 }, Neck = { 26, 2, 0 }, LS = { 92, 0, 0 }, LE = { 126, 50 } }),
	key(2, "linear", { Neck = { 28, 2, 0 } }),
	key(2.35, "inout", { Waist = { 6, -4, 0 }, Neck = { 22, 0, 0 }, LS = { 88, 0, 0 } }),
	key(2.7, "inout", { Waist = { -9, -6, 0 }, Neck = { -4, 10, 0 }, LS = { 30, 0, 8 }, LE = { 60, 10 }, LW = { 0, 0, 0 } }),
	key(3, "inout", GUARD),
})

-- With the oar: the same names, both hands, wider and slower through the hips.
clip("Oar.Light1", "move", 0, {
	key(0, "", OAR_GUARD),
	key(0.65, "out", { Root = { -4, -52, 0 }, Move = { 0.14, -0.38, 0.26 }, Waist = { 0, -34, 4 }, Neck = { 6, 78, 0 }, RS = { 62, 0, 46 }, RE = { 72, -66 }, RW = { -24, 0, 0 } }),
	key(1, "in", { Root = { -7, -30, 0 }, Move = { 0.06, -0.38, 0.04 }, Waist = { -6, -26, 2 }, Neck = { 10, 52, 0 }, RS = { 66, 0, 40 }, RE = { 60, -76 }, RW = { -34, 0, 0 }, LF = { 0.12, 0.1, -0.8, 10, 6, 0 } }),
	key(1.5, "linear", { Root = { -12, 6, 0 }, Move = { -0.06, -0.46, -0.32 }, Waist = { -14, 6, -2 }, Neck = { 18, -8, 0 }, RS = { 66, 0, 2 }, RE = { 30, -84 }, RW = { -56, 0, 0 }, LF = { 0.12, 0, -1.05, 0, 6, 0 }, RF = { 0.2, 0, 0.7, -20, 42, 0 } }),
	key(2, "out", { Root = { -12, 34, 0 }, Move = { -0.12, -0.48, -0.36 }, Waist = { -14, 34, -4 }, Neck = { 18, -58, 0 }, RS = { 58, 0, -30 }, RE = { 44, -84 }, RW = { -52, 0, 0 } }),
	key(2.4, "settle", { Root = { -12, 38, 0 }, Waist = { -14, 39, -4 } }),
	key(3, "inout", OAR_GUARD),
})
clip("Oar.Light2", "move", 0, {
	key(0, "", with(OAR_GUARD, { Root = { -10, 18, 0 }, Waist = { -10, 20, 0 }, Neck = { 14, -28, 0 }, LF = { 0.12, 0, -0.9, 0, 6, 0 } })),
	key(0.62, "out", { Root = { -8, 40, 0 }, Move = { -0.14, -0.44, -0.1 }, Waist = { -8, 38, 0 }, Neck = { 10, -66, 0 }, RS = { 60, 0, -34 }, RE = { 74, 40 }, RW = { -24, 0, 0 } }),
	key(1, "in", { Root = { -9, 22, 0 }, Waist = { -10, 28, 0 }, Neck = { 12, -42, 0 }, RS = { 64, 0, -28 }, RE = { 64, 60 }, RW = { -34, 0, 0 } }),
	key(1.5, "linear", { Root = { -12, -10, 0 }, Move = { 0.04, -0.46, -0.3 }, Waist = { -12, -8, 0 }, Neck = { 14, 16, 0 }, RS = { 70, 0, 6 }, RE = { 30, 78 }, RW = { -56, 0, 0 }, RF = { 0.2, 0, 0.7, -20, 42, 0 } }),
	key(2, "out", { Root = { -8, -38, 0 }, Move = { 0.12, -0.44, -0.24 }, Waist = { -8, -34, 0 }, Neck = { 10, 64, 0 }, RS = { 64, 0, 38 }, RE = { 30, 80 }, RW = { -54, 0, 0 } }),
	key(2.4, "settle", { Root = { -8, -42, 0 }, Waist = { -8, -38, 0 }, RS = { 62, 0, 44 } }),
	key(3, "inout", OAR_GUARD),
})
clip("Oar.Light3", "move", 0, { -- a long thrust with the step
	key(0, "", OAR_GUARD),
	key(0.65, "out", { Root = { -4, -50, 0 }, Move = { 0.1, -0.44, 0.34 }, Waist = { -4, -24, 0 }, Neck = { 8, 68, 0 }, RS = { -20, 0, 20 }, RE = { 98, -20 }, RW = { -74, 0, 0 }, LF = { 0.12, 0, -0.5, 8, 6, 0 } }),
	key(1, "in", { Root = { -8, -34, 0 }, Move = { 0.04, -0.44, 0 }, Waist = { -8, -20, 0 }, Neck = { 12, 50, 0 }, RS = { -4, 0, 16 }, RE = { 88, -18 }, LF = { 0.12, 0.14, -0.9, 12, 6, 0 } }),
	key(1.5, "linear", { Root = { -14, 4, 0 }, Move = { -0.04, -0.56, -0.6 }, Waist = { -16, 6, 0 }, Neck = { 24, -8, 0 }, RS = { 70, 0, 0 }, RE = { 14, -10 }, RW = { -58, 0, 0 }, LF = { 0.12, 0, -1.3, 0, 6, 0 }, RF = { 0.2, 0, 0.7, -34, 42, 0 } }),
	key(2, "out", { Root = { -16, 12, 0 }, Move = { -0.04, -0.6, -0.72 }, Waist = { -20, 12, 0 }, Neck = { 30, -20, 0 }, RS = { 70, 0, -2 }, RE = { 8, -10 } }),
	key(2.35, "settle", { Move = { -0.04, -0.62, -0.72 } }),
	key(3, "inout", OAR_GUARD),
})

------------------------------------------------------------------------------------------
-- Rowers
------------------------------------------------------------------------------------------
-- The arm is dragged up and back, hangs there, and falls across.
clip("DraugrSwipe", "move", 0, {
	key(0, "", HUNCH_READY),
	key(0.55, "inout", { Root = { -6, -46, -4 }, Move = { 0.14, -0.36, 0.26 }, Waist = { -6, -34, 6 }, Neck = { 14, 74, 8 }, RS = { 84, 0, 62 }, RE = { 74, -60 }, RW = { -8, 0, 0 }, LS = { 70, 0, -4 }, LE = { 24, 0 } }),
	key(0.88, "out", { Root = { -5, -51, -5 }, Move = { 0.16, -0.38, 0.3 }, Waist = { -4, -39, 8 }, Neck = { 12, 84, 12 }, RS = { 88, 0, 68 }, RE = { 82, -60 } }),
	key(1, "in", { Root = { -9, -34, -2 }, Move = { 0.1, -0.38, 0.1 }, Waist = { -10, -30, 4 }, Neck = { 16, 60, 6 }, RS = { 88, 0, 62 }, RE = { 72, -70 }, LF = { 0.06, 0.08, -0.7, 8, 4, 0 } }),
	key(1.5, "linear", { Root = { -18, 6, 2 }, Move = { -0.06, -0.46, -0.34 }, Waist = { -24, 8, -2 }, Neck = { 28, -14, 0 }, RS = { 84, 0, 2 }, RE = { 14, -84 }, RW = { -60, 0, 0 }, LF = { 0.06, 0, -0.95, 0, 4, 0 }, RF = { 0.12, 0, 0.55, -22, 34, 0 }, LS = { 24, 0, 24 } }),
	key(2, "out", { Root = { -22, 36, 6 }, Move = { -0.16, -0.54, -0.44 }, Waist = { -30, 34, -6 }, Neck = { 34, -56, -8 }, RS = { 58, 0, -46 }, RE = { 20, -84 }, RW = { -58, 0, 0 }, LS = { -6, 0, 30 }, RF = { 0.12, 0, 0.55, -34, 34, 0 } }),
	key(2.35, "settle", { Root = { -24, 42, 8 }, Move = { -0.2, -0.6, -0.46 }, Waist = { -36, 38, -8 }, Neck = { 30, -40, -10 }, RS = { 44, 0, -52 } }),
	key(2.62, "inout", { Root = { -24, 36, 6 }, Waist = { -38, 30, -5 }, RS = { 34, 0, -40 } }),
	key(3, "inout", HUNCH_READY),
})

-- Folds up small, then throws his whole weight behind the axe.
clip("DraugrLunge", "move", 0, {
	key(0, "", HUNCH_READY),
	key(0.5, "inout", { Root = { -20, -34, 0 }, Move = { 0.06, -0.78, 0.36 }, Waist = { -30, -22, 0 }, Neck = { 40, 52, 8 }, RS = { -34, 0, 24 }, RE = { 84, -20 }, RW = { -40, 0, 0 }, LS = { 78, 0, 2 }, LE = { 18, 0 }, RF = { 0.14, 0, 0.7, 0, 36, 4 }, LF = { 0.08, 0, -0.45, 0, 4, 6 } }),
	key(0.88, "out", { Root = { -22, -40, 0 }, Move = { 0.08, -0.92, 0.44 }, Waist = { -32, -26, 0 }, Neck = { 44, 60, 12 }, RS = { -42, 0, 26 } }),
	key(1, "in", { Root = { -26, -26, 0 }, Move = { 0.02, -0.7, -0.05 }, Waist = { -26, -18, 0 }, Neck = { 42, 40, 6 }, RS = { -14, 0, 24 }, RE = { 90, -20 }, RF = { 0.12, 0.1, 0.6, -36, 30, 0 } }),
	key(1.5, "linear", { Root = { -36, 6, 0 }, Move = { 0, -0.56, -0.7 }, Waist = { -22, 12, 0 }, Neck = { 46, -14, 0 }, RS = { 118, 0, 0 }, RE = { 12, -14 }, RW = { -56, 0, 0 }, RF = { 0.08, 0.2, -0.7, 8, 10, 0 }, LF = { 0.06, 0, -0.1, -46, 8, 0 }, LS = { 10, 0, 30 } }),
	key(2, "out", { Root = { -40, 14, 0 }, Move = { 0, -0.9, -0.92 }, Waist = { -34, 14, 0 }, Neck = { 54, -20, 0 }, RS = { 86, 0, -10 }, RE = { 10, -14 }, RW = { -48, 0, 0 }, RF = { 0.1, 0, -1.4, 0, 10, 0 }, LF = { 0.06, 0, 0.1, -54, 8, 0 }, LS = { -30, 0, 34 } }),
	key(2.3, "settle", { Root = { -40, 16, 3 }, Move = { 0.04, -1.08, -0.94 }, Waist = { -44, 12, 4 }, Neck = { 34, -10, 8 }, RS = { 62, 0, -12 }, LS = { 20, 0, 20 } }),
	key(2.6, "inout", { Move = { 0.02, -1.0, -0.86 }, Neck = { 28, 0, -4 }, Waist = { -46, 8, -2 } }),
	key(3, "inout", HUNCH_READY),
})

-- Both hands, all the way back, a long wait at the top.
clip("DraugrOverhead", "move", 0, {
	key(0, "", HUNCH_READY),
	key(0.3, "inout", { Root = { -14, -14, 0 }, Move = { 0, -0.5, 0.1 }, Waist = { -28, -6, 0 }, RS = { 46, 0, 0 }, RE = { 50, -6 }, Off = 1 }),
	key(0.66, "inout", { Root = { 8, -12, 0 }, Move = { 0, -0.14, 0.28 }, Waist = { 20, -6, 0 }, Neck = { -14, 18, 0 }, RS = { 160, 0, 6 }, RE = { 88, -4 }, RW = { 4, 0, 0 } }),
	key(0.9, "out", { Root = { 10, -13, 0 }, Move = { 0, -0.12, 0.32 }, Waist = { 25, -7, 0 }, RS = { 166, 0, 5 }, RE = { 98, -4 }, RW = { 12, 0, 0 } }),
	key(1, "in", { Root = { 2, -8, 0 }, Move = { 0, -0.12, 0.02 }, Waist = { 18, -4, 0 }, Neck = { -6, 12, 0 }, RS = { 166, 0, 4 }, RE = { 88, -4 }, LF = { 0.06, 0.12, -0.7, 10, 4, 0 } }),
	key(1.5, "linear", { Root = { -20, 2, 0 }, Move = { 0, -0.5, -0.44 }, Waist = { -26, 2, 0 }, Neck = { 30, -4, 0 }, RS = { 92, 0, -8 }, RE = { 12, -4 }, RW = { -46, 0, 0 }, LF = { 0.06, 0, -1.0, 0, 4, 0 }, RF = { 0.12, 0, 0.55, -30, 34, 0 } }),
	key(2, "out", { Root = { -32, 4, 0 }, Move = { 0, -0.95, -0.62 }, Waist = { -46, 4, 0 }, Neck = { 50, -6, 0 }, RS = { 58, 0, -14 }, RE = { 10, -4 }, RW = { -40, 0, 0 }, RF = { 0.12, 0, 0.55, -46, 34, 0 } }),
	key(2.55, "settle", { Root = { -33, 4, 0 }, Move = { 0, -1.0, -0.62 }, Waist = { -48, 4, 0 }, Neck = { 34, -4, 6 }, RS = { 54, 0, -15 } }),
	key(3, "inout", with(HUNCH_READY, { Off = 0 })),
})

------------------------------------------------------------------------------------------
-- Shield-rowers
------------------------------------------------------------------------------------------
clip("ShieldBash", "move", 0, {
	key(0, "", SHIELD_READY),
	key(0.6, "inout", { Root = { -14, -12, 0 }, Move = { 0, -0.52, 0.3 }, Waist = { -12, 8, 0 }, Neck = { 18, 6, 0 }, LS = { 48, 64, -10 }, LE = { 114, 0 }, RS = { -20, 0, 26 } }),
	key(0.9, "out", { Root = { -15, -8, 0 }, Move = { 0, -0.56, 0.34 }, Waist = { -12, 12, 0 }, LS = { 54, 68, -16 }, LE = { 116, 0 } }),
	key(1, "in", { Root = { -16, -18, 0 }, Move = { 0, -0.5, 0.04 }, Waist = { -12, 0, 0 }, Neck = { 20, 14, 0 }, LS = { 56, 52, -6 }, LE = { 112, 0 }, LF = { 0.08, 0.14, -0.85, 12, 4, 0 } }),
	key(1.5, "linear", { Root = { -18, -30, 0 }, Move = { 0, -0.46, -0.58 }, Waist = { -14, -14, 0 }, Neck = { 22, 42, 0 }, LS = { 64, 30, 2 }, LE = { 102, 0 }, LF = { 0.08, 0, -1.2, 0, 4, 0 }, RF = { 0.16, 0, 0.62, -30, 42, 0 }, RS = { -26, 0, 24 } }),
	key(2, "out", { Root = { -18, -36, 0 }, Move = { 0, -0.5, -0.7 }, Waist = { -14, -18, 0 }, Neck = { 22, 52, 0 }, LS = { 68, 22, 8 }, LE = { 95, 0 } }),
	key(2.35, "settle", { LS = { 64, 24, 8 }, LE = { 99, 0 }, Move = { 0, -0.54, -0.7 } }),
	key(3, "inout", SHIELD_READY),
})

-- The shield opens like a door and the axe comes over it.
clip("ShieldChop", "move", 0, {
	key(0, "", SHIELD_READY),
	key(0.55, "inout", { Root = { 0, -46, 0 }, Move = { 0.1, -0.24, 0.26 }, Waist = { 8, -26, 4 }, Neck = { -2, 70, 0 }, RS = { 142, 0, 30 }, RE = { 88, -20 }, RW = { 0, 0, 0 }, LS = { 60, 40, 8 }, LE = { 70, 0 } }),
	key(0.88, "out", { Root = { 2, -50, 0 }, Move = { 0.12, -0.24, 0.3 }, Waist = { 11, -29, 5 }, RS = { 148, 0, 30 }, RE = { 98, -20 }, RW = { 6, 0, 0 } }),
	key(1, "in", { Root = { -4, -30, 0 }, Move = { 0.06, -0.26, 0.05 }, Waist = { 4, -20, 2 }, Neck = { 4, 48, 0 }, RS = { 146, 0, 22 }, RE = { 84, -24 }, LS = { 40, 30, 20 }, LF = { 0.08, 0.12, -0.8, 10, 4, 0 } }),
	key(1.5, "linear", { Root = { -14, 6, 0 }, Move = { -0.06, -0.44, -0.4 }, Waist = { -20, 10, -2 }, Neck = { 24, -14, 0 }, RS = { 84, 0, -4 }, RE = { 14, -36 }, RW = { -54, 0, 0 }, LS = { 0, 10, 40 }, LE = { 60, 0 }, LF = { 0.08, 0, -1.05, 0, 4, 0 }, RF = { 0.16, 0, 0.62, -22, 42, 0 } }),
	key(2, "out", { Root = { -20, 20, 0 }, Move = { -0.1, -0.62, -0.5 }, Waist = { -30, 22, -4 }, Neck = { 34, -36, 0 }, RS = { 44, 0, -28 }, RE = { 18, -40 }, RW = { -50, 0, 0 }, LS = { -10, 10, 42 } }),
	key(2.45, "settle", { Root = { -21, 22, 0 }, Move = { -0.1, -0.66, -0.5 }, Waist = { -32, 24, -4 }, RS = { 38, 0, -32 } }),
	key(3, "inout", SHIELD_READY),
})

------------------------------------------------------------------------------------------
-- Hallvard. Every blow is a stroke at the oar: reach, plant the feet, pull.
------------------------------------------------------------------------------------------
clip("BossSweep", "move", 0, {
	key(0, "", OAR_GUARD),
	key(0.5, "inout", { Root = { -4, -58, 0 }, Move = { 0.22, -0.42, 0.32 }, Waist = { -2, -34, 6 }, Neck = { 8, 82, 0 }, RS = { 56, 0, 52 }, RE = { 60, -70 }, RW = { -34, 0, 0 }, RF = { 0.3, 0, 0.75, 0, 52, 0 } }),
	key(0.88, "out", { Root = { -3, -66, 0 }, Move = { 0.27, -0.48, 0.38 }, Waist = { 0, -40, 8 }, Neck = { 6, 90, 0 }, RS = { 58, 0, 58 }, RE = { 62, -74 } }),
	key(1, "in", { Root = { -7, -50, 0 }, Move = { 0.18, -0.48, 0.18 }, Waist = { -6, -34, 5 }, Neck = { 10, 74, 0 }, RS = { 60, 0, 52 }, RE = { 52, -78 }, RW = { -42, 0, 0 }, LF = { 0.18, 0.1, -0.8, 8, 10, 0 } }),
	key(1.5, "linear", { Root = { -12, -2, 0 }, Move = { -0.06, -0.54, -0.3 }, Waist = { -14, 2, -2 }, Neck = { 18, 0, 0 }, RS = { 62, 0, 8 }, RE = { 26, -84 }, RW = { -62, 0, 0 }, LF = { 0.18, 0, -1.05, 0, 10, 0 }, RF = { 0.3, 0, 0.75, -20, 48, 0 }, }),
	key(2, "out", { Root = { -12, 44, 0 }, Move = { -0.22, -0.54, -0.32 }, Waist = { -14, 38, -6 }, Neck = { 18, -70, 0 }, RS = { 56, 0, -26 }, RE = { 40, -84 }, RW = { -56, 0, 0 }, RF = { 0.3, 0, 0.75, -34, 40, 0 } }),
	key(2.45, "settle", { Root = { -12, 52, 0 }, Move = { -0.26, -0.58, -0.32 }, Waist = { -15, 45, -7 }, Neck = { 18, -78, 0 }, RS = { 52, 0, -30 } }),
	key(3, "inout", OAR_GUARD),
})
clip("BossReturn", "move", 0, {
	key(0, "", with(OAR_GUARD, { Root = { -12, 48, 0 }, Move = { -0.24, -0.56, -0.3 }, Waist = { -14, 40, -6 }, Neck = { 18, -74, 0 }, RS = { 52, 0, -30 }, RE = { 42, -70 }, RW = { -52, 0, 0 }, LF = { 0.18, 0, -1.05, 0, 10, 0 }, RF = { 0.3, 0, 0.75, -30, 40, 0 } })),
	key(0.55, "out", { Root = { -10, 58, 0 }, Move = { -0.3, -0.6, -0.2 }, Waist = { -10, 46, -8 }, Neck = { 14, -88, 0 }, RS = { 60, 0, -36 }, RE = { 66, 30 }, RW = { -30, 0, 0 } }),
	key(0.86, "inout", { Root = { -10, 60, 0 }, Waist = { -10, 48, -8 }, RE = { 68, 44 } }),
	key(1, "in", { Root = { -11, 42, 0 }, Move = { -0.2, -0.58, -0.26 }, Waist = { -12, 38, -5 }, Neck = { 16, -66, 0 }, RS = { 64, 0, -30 }, RE = { 56, 62 }, RW = { -42, 0, 0 } }),
	key(1.5, "linear", { Root = { -12, -6, 0 }, Move = { 0.02, -0.54, -0.3 }, Waist = { -14, -4, 0 }, Neck = { 18, 8, 0 }, RS = { 68, 0, 6 }, RE = { 26, 80 }, RW = { -62, 0, 0 }, RF = { 0.3, 0, 0.75, -14, 46, 0 } }),
	key(2, "out", { Root = { -8, -50, 0 }, Move = { 0.22, -0.5, -0.1 }, Waist = { -8, -38, 6 }, Neck = { 12, 78, 0 }, RS = { 62, 0, 42 }, RE = { 28, 82 }, RW = { -58, 0, 0 }, RF = { 0.3, 0, 0.75, 0, 52, 0 } }),
	key(2.4, "settle", { Root = { -8, -58, 0 }, Move = { 0.27, -0.54, -0.04 }, Waist = { -8, -44, 8 }, Neck = { 12, 86, 0 }, RS = { 58, 0, 50 } }),
	key(3, "inout", OAR_GUARD),
})
clip("BossSlam", "move", 0, {
	key(0, "", OAR_GUARD),
	key(0.26, "inout", { Root = { -14, -20, 0 }, Move = { 0, -0.62, 0.16 }, Waist = { -22, -6, 0 }, Neck = { 24, 22, 0 }, RS = { 34, 0, -2 }, RE = { 44, -10 }, RW = { -50, 0, 0 } }),
	key(0.62, "inout", { Root = { 10, -16, 0 }, Move = { 0, -0.06, 0.34 }, Waist = { 18, -8, 0 }, Neck = { -12, 22, 0 }, RS = { 152, 0, 4 }, RE = { 62, -4 }, RW = { -8, 0, 0 }, LF = { 0.12, 0, -0.55, 12, 6, 0 } }),
	key(0.9, "out", { Root = { 13, -17, 0 }, Move = { 0, -0.04, 0.4 }, Waist = { 24, -9, 0 }, Neck = { -18, 23, 0 }, RS = { 160, 0, 3 }, RE = { 74, -4 }, RW = { 2, 0, 0 } }),
	key(1, "in", { Root = { 4, -10, 0 }, Move = { 0, -0.1, 0.06 }, Waist = { 18, -6, 0 }, Neck = { -8, 14, 0 }, RS = { 160, 0, 3 }, RE = { 66, -4 }, LF = { 0.14, 0.2, -0.85, 14, 6, 0 }, RF = { 0.2, 0, 0.7, -16, 42, 0 } }),
	key(1.5, "linear", { Root = { -18, 0, 0 }, Move = { 0, -0.56, -0.44 }, Waist = { -26, 2, 0 }, Neck = { 30, -2, 0 }, RS = { 90, 0, -6 }, RE = { 14, -4 }, RW = { -58, 0, 0 }, LF = { 0.14, 0, -1.25, 0, 6, 0 }, RF = { 0.2, 0, 0.7, -32, 42, 0 } }),
	key(1.85, "out", { Root = { -30, 4, 0 }, Move = { 0, -1.0, -0.62 }, Waist = { -42, 4, 0 }, Neck = { 50, -6, 0 }, RS = { 64, 0, -10 }, RE = { 10, -4 }, RW = { -58, 0, 0 }, RF = { 0.2, 0, 0.7, -46, 42, 0 } }),
	key(2.05, "out", { Root = { -28, 4, 0 }, Move = { 0, -0.94, -0.6 }, RS = { 67, 0, -10 } }), -- the ground gives it back
	key(2.45, "settle", { Root = { -31, 4, 0 }, Move = { 0, -1.05, -0.6 }, Waist = { -44, 4, 0 }, Neck = { 36, -6, 0 }, RS = { 64, 0, -10 } }),
	key(3, "inout", OAR_GUARD),
})
clip("BossThrust", "move", 0, {
	key(0, "", OAR_GUARD),
	key(0.55, "inout", { Root = { -6, -62, 0 }, Move = { 0.16, -0.58, 0.44 }, Waist = { -4, -22, 0 }, Neck = { 10, 80, 0 }, RS = { -26, 0, 18 }, RE = { 102, -14 }, RW = { -78, 0, 0 }, RF = { 0.24, 0, 0.8, 0, 50, 0 } }),
	key(0.88, "out", { Root = { -6, -68, 0 }, Move = { 0.2, -0.64, 0.52 }, Waist = { -4, -25, 0 }, RS = { -34, 0, 20 }, RE = { 110, -14 } }),
	key(1, "in", { Root = { -10, -48, 0 }, Move = { 0.1, -0.6, 0.1 }, Waist = { -8, -20, 0 }, Neck = { 14, 64, 0 }, RS = { -6, 0, 16 }, RE = { 90, -12 }, LF = { 0.14, 0.16, -1.0, 14, 6, 0 } }),
	key(1.5, "linear", { Root = { -14, 0, 0 }, Move = { -0.02, -0.68, -0.66 }, Waist = { -18, 4, 0 }, Neck = { 26, -4, 0 }, RS = { 72, 0, 2 }, RE = { 14, -8 }, RW = { -60, 0, 0 }, LF = { 0.14, 0, -1.4, 0, 6, 0 }, RF = { 0.24, 0, 0.8, -36, 46, 0 } }),
	key(2, "out", { Root = { -16, 12, 0 }, Move = { -0.04, -0.74, -0.8 }, Waist = { -22, 12, 0 }, Neck = { 30, -22, 0 }, RS = { 74, 0, 0 }, RE = { 8, -8 } }),
	key(2.4, "settle", { Move = { -0.04, -0.8, -0.8 }, RS = { 70, 0, 0 } }),
	key(3, "inout", OAR_GUARD),
})
-- He stands up straight for the first time, lifts the oar, and drives its foot into the shore.
clip("BossGrief", "move", 0, {
	key(0, "", OAR_GUARD),
	key(0.22, "inout", { Root = { -12, -6, 0 }, Move = { 0, -0.5, 0 }, Waist = { -26, 0, 0 }, Neck = { -20, 6, 0 }, RS = { 40, 0, 0 }, RE = { 60, -4 }, RW = { -14, 0, 0 }, RF = { 0.24, 0, 0.2, 0, 26, 0 }, LF = { 0.24, 0, -0.1, 0, 20, 0 } }),
	key(0.6, "inout", { Root = { 6, 0, 0 }, Move = { 0, -0.02, 0.04 }, Waist = { 14, 0, 0 }, Neck = { 30, 0, 0 }, RS = { 128, 0, 6 }, RE = { 34, -4 }, RW = { -72, 0, 0 } }),
	key(0.9, "out", { Root = { 8, 0, 0 }, Move = { 0, 0, 0.06 }, Waist = { 18, 0, 0 }, Neck = { 38, 0, 0 }, RS = { 134, 0, 6 } }),
	key(1, "in", { Root = { 2, 0, 0 }, Move = { 0, -0.1, 0 }, Waist = { 8, 0, 0 }, Neck = { 14, 0, 0 }, RS = { 120, 0, 5 }, RE = { 42, -4 }, RW = { -72, 0, 0 } }),
	key(1.35, "in", { Root = { -14, 0, 0 }, Move = { 0, -0.95, -0.1 }, Waist = { -20, 0, 0 }, Neck = { 6, 0, 0 }, RS = { 70, 0, 2 }, RE = { 60, -4 }, RW = { -24, 0, 0 }, RF = { 0.3, 0, 0.4, -30, 30, 0 } }),
	key(2, "out", { Root = { -16, 0, 0 }, Move = { 0, -1.12, -0.12 }, Waist = { -26, 0, 0 }, Neck = { -6, 0, 0 }, RS = { 74, 0, 2 }, RE = { 64, -4 }, RW = { -20, 0, 0 } }),
	key(2.55, "inout", { Root = { -17, 0, 2 }, Move = { 0, -1.16, -0.1 }, Waist = { -32, 0, 3 }, Neck = { -20, 6, 4 } }), -- his head stays down
	key(3, "inout", OAR_GUARD),
})

------------------------------------------------------------------------------------------
-- Hurt
------------------------------------------------------------------------------------------
clip("Stagger", "once", 0.55, {
	key(0, "", GUARD),
	key(0.18, "out", { Root = { 12, 14, 4 }, Move = { 0, -0.24, 0.34 }, Waist = { 18, 24, 8 }, Neck = { -22, -6, 12 }, RS = { 12, 0, 46 }, RE = { 44, 0 }, RW = { -30, 0, 0 }, LS = { 34, 0, 40 }, LE = { 44, 0 }, RF = { 0.18, 0.14, 0.75, -10, 30, 0 }, LF = { 0.1, 0, -0.3, 14, 8, 0 }, Off = 0 }),
	key(0.45, "out", { Root = { -6, 8, 2 }, Move = { 0, -0.5, 0.5 }, Waist = { -16, 16, 4 }, Neck = { 8, -10, 6 }, RS = { 20, 0, 36 }, LS = { 26, 0, 26 }, RF = { 0.18, 0, 1.1, 0, 30, 0 }, LF = { 0.1, 0, -0.2, 0, 8, 0 } }),
	key(1, "inout", GUARD),
})
clip("Draugr.Stagger", "once", 0.55, {
	key(0, "", HUNCH_READY),
	key(0.16, "out", { Root = { 14, 20, 8 }, Move = { 0, -0.26, 0.4 }, Waist = { 14, 30, 12 }, Neck = { -30, 0, 20 }, RS = { -10, 0, 54 }, RE = { 30, 0 }, LS = { 40, 0, 54 }, LE = { 26, 0 }, RF = { 0.18, 0.12, 0.8, -10, 30, 0 }, LF = { 0.1, 0, -0.25, 16, 8, 0 }, Off = 0 }),
	key(0.5, "out", { Root = { -12, 10, 4 }, Move = { 0, -0.62, 0.55 }, Waist = { -34, 14, 6 }, Neck = { 12, -4, 14 }, RS = { 30, 0, 24 }, LS = { 44, 0, 12 }, RF = { 0.18, 0, 1.15, 0, 30, 0 }, LF = { 0.1, 0, -0.1, 0, 8, 0 } }),
	key(1, "inout", HUNCH_READY),
})
-- Guard broken: thrown open, then hanging over the knees with nothing left, then up.
clip("Broken", "once", 1.5, {
	key(0, "", GUARD),
	key(0.1, "out", { Root = { 14, -20, 0 }, Move = { 0.05, -0.2, 0.4 }, Waist = { 20, -18, 0 }, Neck = { -20, 20, 0 }, RS = { 60, 0, 78 }, RE = { 40, 0 }, RW = { -10, 0, 0 }, LS = { 58, 0, 74 }, LE = { 40, 0 }, RF = { 0.2, 0.12, 0.8, -16, 34, 0 }, LF = { 0.12, 0, -0.35, 20, 8, 0 }, Off = 0 }),
	key(0.26, "inout", { Root = { -8, -10, 3 }, Move = { 0.08, -0.6, 0.6 }, Waist = { -20, -6, 4 }, Neck = { -8, 6, 6 }, RS = { 24, 0, 30 }, RE = { 24, 0 }, RW = { -46, 0, 0 }, LS = { 34, 0, 20 }, RF = { 0.2, 0, 1.15, 0, 34, 0 }, LF = { 0.12, 0, -0.2, 0, 8, 0 } }),
	key(0.48, "inout", { Root = { -20, -6, 0 }, Move = { 0.04, -0.82, 0.55 }, Waist = { -38, 0, 0 }, Neck = { -14, 4, 4 }, RS = { 46, 0, 10 }, RE = { 14, 0 }, LS = { 52, 0, 8 }, LE = { 34, 0 } }),
	key(0.74, "inout", { Move = { 0.02, -0.76, 0.52 }, Waist = { -34, 0, 0 }, Neck = { -6, 2, 0 } }),
	key(1, "inout", GUARD),
})

-- Knees first, then the rest. Ends face down.
clip("Dead", "once", 1.5, {
	key(0, "", GUARD),
	key(0.12, "out", { Root = { 8, 8, 4 }, Move = { 0, -0.2, 0.2 }, Waist = { 14, 12, 6 }, Neck = { 12, -10, 10 }, RS = { 10, 0, 30 }, RE = { 30, 0 }, RW = { -50, 0, 0 }, LS = { 18, 0, 30 }, LE = { 40, 0 }, Off = 0 }),
	key(0.42, "in", { Root = { -8, 4, 2 }, Move = { 0, -1.42, 0.1 }, Waist = { -14, 6, 6 }, Neck = { -26, 0, 12 }, RS = { 8, 0, 16 }, RE = { 10, 0 }, LS = { 12, 0, 14 }, LE = { 14, 0 }, RF = { 0.12, 0.4, 2.5, -172, 8, 4 }, LF = { 0.1, 0.4, 2.42, -172, 8, 4 } }),
	key(0.56, "inout", { Root = { -16, 4, 3 }, Move = { 0, -1.46, 0.05 }, Waist = { -22, 6, 8 }, Neck = { -30, 0, 14 } }),
	key(0.82, "in", { Root = { -84, 6, 4 }, Move = { 0.05, -2.46, -0.35 }, Waist = { -6, 10, 6 }, Neck = { 12, 46, 6 }, RS = { 118, 0, 40 }, RE = { 44, -30 }, RW = { -60, 0, 0 }, LS = { 30, 0, 34 }, LE = { 50, 0 }, RF = { 0.24, 0.4, 3.36, -172, 14, 0 }, LF = { 0.1, 0.4, 3.2, -172, 12, 0 } }),
	key(0.9, "out", { Move = { 0.05, -2.41, -0.37 }, Waist = { -3, 10, 6 } }),
	key(1, "in", { Root = { -86, 6, 4 }, Move = { 0.05, -2.47, -0.37 }, Waist = { -6, 10, 6 } }),
})
-- He does not fall. He goes down on one knee, holds the oar like a mast, and lets his head sink.
local MAST: Parts = {
	Root = { -6, 0, 0 }, Move = { 0, -1.34, 0.1 }, Waist = { -18, 0, 0 }, Neck = { -34, 0, 5 },
	RS = { 66, 0, 0 }, RE = { 52, -4 }, RW = { -26, 0, 0 }, Off = 1,
	RF = { 0.06, 0.38, 2.52, -172, 6, 4 }, LF = { 0.14, 0, -0.72, 0, 6, 8 },
}
clip("Hallvard.Dead", "once", 3.4, {
	key(0, "", OAR_GUARD),
	key(0.1, "out", { Root = { 6, -8, 3 }, Move = { 0, -0.3, 0.3 }, Waist = { 10, -4, 4 }, Neck = { 6, 10, 6 }, RS = { 40, 0, 12 }, RE = { 70, -6 }, RW = { -20, 0, 0 } }),
	key(0.24, "inout", { Root = { -8, 0, -2 }, Move = { 0, -0.6, 0.1 }, Waist = { -14, 0, -2 }, Neck = { 10, 0, 0 }, RS = { 58, 0, 4 }, RE = { 62, -4 }, RW = { -30, 0, 0 } }),
	key(0.44, "in", with(MAST, { Neck = { 14, 0, 0 }, Waist = { -12, 0, 0 } })),
	key(0.5, "out", { Move = { 0, -1.28, 0.1 }, Waist = { -9, 0, 0 } }),
	key(0.66, "inout", with(MAST, { Neck = { 16, 0, 0 }, Waist = { -10, 0, 0 } })),
	key(1, "inout", MAST),
})

------------------------------------------------------------------------------------------
-- Quiet things
------------------------------------------------------------------------------------------
-- By the fire, one knee down, axe laid point to the ground, hand towards the heat.
local REST: Parts = {
	Root = { -4, -6, 0 }, Move = { 0, -1.36, 0.1 }, Waist = { -14, 2, 0 }, Neck = { -4, 4, 0 },
	RS = { 14, 0, 12 }, RE = { 30, -10 }, RW = { -58, 0, 0 }, LS = { 48, 0, -2 }, LE = { 46, 10 }, LW = { 10, 0, 0 },
	RF = { 0.06, 0.38, 2.52, -172, 6, 4 }, LF = { 0.12, 0, -0.74, 0, 6, 8 }, Off = 0, Tumble = 0, Spin = 0,
}
clip("Rest", "loop", 5.6, {
	key(0, "", REST),
	key(0.35, "", { Waist = { -17, 3, 1 }, Neck = { -7, 6, 1 }, LS = { 52, 0, -2 }, LE = { 42, 10 } }),
	key(0.7, "", { Waist = { -15, 0, -1 }, Neck = { 2, -4, -1 }, LS = { 46, 0, 0 }, LE = { 50, 10 } }),
	key(1, "", REST),
}, true)
clip("Oar.Rest", "loop", 5.6, {
	key(0, "", with(MAST, { Neck = { -8, 0, 0 } })),
	key(0.5, "", { Waist = { -21, 0, 0 }, Neck = { -4, 3, 1 } }),
	key(1, "", with(MAST, { Neck = { -8, 0, 0 } })),
}, true)

clip("Stand", "loop", 5.8, {
	key(0, "", with(STAND, { Neck = { -4, 0, 0 } })),
	key(0.5, "", { Waist = { -4, 0, 0 }, Neck = { -2, 5, 0 }, Move = { -0.03, -0.06, 0 }, Root = { 0, -2, 1 }, RS = { 5, -8, 10 }, LS = { 4, 6, 9 } }),
	key(1, "", with(STAND, { Neck = { -4, 0, 0 } })),
}, true)

local KNEEL = with(REST, { Waist = { -20, 0, 0 }, Neck = { -20, 0, 0 }, LS = { 40, 0, 4 }, LE = { 66, 20 } })
clip("Kneel", "loop", 6, {
	key(0, "", KNEEL),
	key(0.5, "", { Waist = { -23, 0, 1 }, Neck = { -23, 2, 0 } }),
	key(1, "", KNEEL),
}, true)

-- On the back, arms on the chest, as the dead are laid in a boat.
local LAID: Parts = {
	Root = { 89, 0, 0 }, Move = { 0, -2.5, 0 }, Waist = { -2, 0, 0 }, Neck = { -4, 0, 0 },
	RS = { 28, 60, 4 }, RE = { 92, 0 }, RW = { -20, 0, 0 }, LS = { 24, 58, 4 }, LE = { 96, 0 }, LW = { 0, 0, 0 },
	RF = { -0.06, 0.02, -2.95, 78, 12, 0 }, LF = { -0.06, 0.02, -2.95, 78, 12, 0 }, Off = 0, Tumble = 0, Spin = 0,
}
clip("LieDown", "loop", 6, { key(0, "", LAID), key(1, "", LAID) }, true)

-- Seated at the oar. Catch, drive with the legs, lean, hands away.
clip("Row", "loop", 3.1, {
	key(0, "", { Root = { -16, 0, 0 }, Move = { 0, -1.55, 0 }, Waist = { -26, 0, 0 }, Neck = { 28, 0, 0 }, RS = { 76, 0, 0 }, RE = { 10, 90 }, RW = { 0, 0, 0 }, LS = { 76, 0, 0 }, LE = { 10, 90 }, LW = { 0, 0, 0 }, RF = { 0.02, 0, -1.5, 24, 6, 6 }, LF = { 0.02, 0, -1.5, 24, 6, 6 }, Off = 0, Tumble = 0, Spin = 0 }),
	key(0.12, "", { Root = { -12, 0, 0 }, Waist = { -20, 0, 0 }, RS = { 78, 0, 0 }, LS = { 78, 0, 0 } }),
	key(0.38, "", { Root = { 8, 0, 0 }, Waist = { 8, 0, 0 }, Neck = { -4, 0, 0 }, RS = { 52, 0, 4 }, RE = { 44, 90 }, LS = { 52, 0, 4 }, LE = { 44, 90 } }),
	key(0.5, "", { Root = { 12, 0, 0 }, Waist = { 12, 0, 0 }, Neck = { -12, 0, 0 }, RS = { 0, 0, 14 }, RE = { 100, 80 }, LS = { 0, 0, 14 }, LE = { 100, 80 } }),
	key(0.62, "", { Root = { 6, 0, 0 }, Waist = { 0, 0, 0 }, Neck = { -4, 0, 0 }, RS = { 24, 0, 8 }, RE = { 66, 84 }, LS = { 24, 0, 8 }, LE = { 66, 84 } }),
	key(0.82, "", { Root = { -10, 0, 0 }, Waist = { -18, 0, 0 }, Neck = { 16, 0, 0 }, RS = { 60, 0, 0 }, RE = { 20, 90 }, LS = { 60, 0, 0 }, LE = { 20, 90 } }),
	key(1, "", { Root = { -16, 0, 0 }, Waist = { -26, 0, 0 }, Neck = { 28, 0, 0 }, RS = { 76, 0, 0 }, RE = { 10, 90 }, LS = { 76, 0, 0 }, LE = { 10, 90 } }),
}, true)

-- The left hand held out, open, and kept there.
local OFFER = with(STAND, { Root = { -4, 6, 0 }, Move = { 0, -0.1, -0.08 }, Waist = { -8, 8, 0 }, Neck = { 6, -10, 0 }, LS = { 62, -20, -2 }, LE = { 24, -60 }, LW = { -10, 0, 0 }, RS = { -4, -8, 10 }, LF = { 0.06, 0, -0.45, 0, 4, 0 }, RF = { 0.06, 0, 0.3, 0, 24, 0 } })
clip("Offer", "loop", 5, {
	key(0, "", OFFER),
	key(0.5, "", { Waist = { -10, 8, 0 }, Neck = { 8, -8, 0 }, LS = { 59, -20, -2 }, LE = { 28, -60 } }),
	key(1, "", OFFER),
}, true)

------------------------------------------------------------------------------------------
-- Hall guards. Long spear, both hands, and not much practice.
------------------------------------------------------------------------------------------
local SPEAR_GUARD: Parts = with(GUARD, {
	Root = { -7, -34, 0 }, Move = { 0, -0.3, 0.1 }, Waist = { -9, -12, 0 }, Neck = { 12, 42, 0 },
	RS = { -8, 0, 20 }, RE = { 72, -44 }, RW = { -46, 0, 0 }, Off = 1,
	RF = { 0.2, 0, 0.75, 0, 44, 0 }, LF = { 0.1, 0, -0.55, 0, 4, 0 },
})
local SPEAR_STAND: Parts = with(STAND, { Root = { -1, -6, 0 }, RS = { 14, -4, 12 }, RE = { 62, -6 }, RW = { 16, 0, 0 }, Neck = { -2, 8, 0 } })
clip("Spear.Idle", "loop", 6.2, { -- leans on it, straightens, looks over his shoulder
	key(0, "", SPEAR_STAND),
	key(0.22, "", { Waist = { -5, -4, -2 }, Neck = { 2, 12, 2 }, Move = { 0.07, -0.08, 0 } }),
	key(0.42, "", { Waist = { 0, 6, 0 }, Neck = { 0, 46, 0 }, RS = { 15, -4, 13 }, Move = { 0.02, -0.05, 0 } }),
	key(0.56, "", { Neck = { -2, 48, -2 } }),
	key(0.74, "", { Waist = { -3, -6, 1 }, Neck = { -2, -22, 0 }, Move = { -0.04, -0.07, 0 } }),
	key(1, "", SPEAR_STAND),
}, true)
clip("Spear.CombatIdle", "loop", 1.9, { -- breath too quick, point never quite still
	key(0, "", SPEAR_GUARD),
	key(0.25, "", { Move = { 0.03, -0.34, 0.08 }, RW = { -43, 2, 0 }, Neck = { 13, 38, 0 } }),
	key(0.5, "", { Move = { 0.01, -0.29, 0.14 }, RS = { -4, 0, 21 }, RW = { -48, -2, 0 }, Waist = { -11, -10, 0 } }),
	key(0.75, "", { Move = { -0.03, -0.33, 0.1 }, RW = { -44, 1, 0 }, Neck = { 11, 44, 0 } }),
	key(1, "", SPEAR_GUARD),
}, true)
local SPEAR_BLOCK = with(SPEAR_GUARD, { Move = { 0, -0.4, 0.2 }, Waist = { -8, 6, 0 }, Neck = { 12, 24, 0 }, RS = { 52, 0, 26 }, RE = { 74, 40 }, RW = { -14, 0, 0 } })
clip("Spear.Block", "loop", 2.4, { key(0, "", SPEAR_BLOCK), key(0.5, "", { Move = { 0, -0.43, 0.19 } }), key(1, "", SPEAR_BLOCK) }, true)
local SPEAR_CARRY = with(SPEAR_STAND, { Root = { -3, 0, 0 }, Move = { 0, 0, 0 }, Waist = { -4, 0, 0 }, Neck = { 4, 0, 0 } })
gait("Spear.Walk", { stride = 4.3, duty = 0.6, lift = 0.26, heel = 15, push = 36, drop = 0.12, bob = 0.05, bobAt = 0.04, sway = 0.07, hips = 7, twist = 8, width = -0.02, toes = 9, arms = 11, bend = 5, pose = SPEAR_CARRY, center = 0.02 })
gait("Spear.Jog", { stride = 6.4, duty = 0.42, lift = 0.56, heel = 10, push = 48, drop = 0.24, bob = 0.11, bobAt = 0.2, sway = 0.06, hips = 9, twist = 11, width = -0.04, toes = 7, arms = 8, bend = 4, pose = with(SPEAR_GUARD, { Root = { -10, -14, 0 }, Move = { 0, 0, 0 }, Waist = { -8, -14, 0 }, Neck = { 14, 26, 0 }, RW = { -30, 0, 0 } }), center = 0.05 })
gait("Spear.BlockWalk", { stride = 4, duty = 0.62, lift = 0.17, heel = 8, push = 24, drop = 0.36, bob = 0.03, bobAt = 0.04, sway = 0.06, hips = 4, twist = 4, width = 0.12, toes = 18, arms = 0, bend = 0, pose = with(SPEAR_BLOCK, { Root = { -7, -12, 0 }, Move = { 0, 0, 0 } }), center = 0.04 })

-- Drawn back until the point is by his ear, a held breath, then one long straight push.
clip("GuardThrust", "move", 0, {
	key(0, "", SPEAR_GUARD),
	key(0.5, "inout", { Root = { -2, -54, 0 }, Move = { 0.08, -0.46, 0.5 }, Waist = { -4, -20, 0 }, Neck = { 8, 70, 0 }, RS = { -46, 0, 24 }, RE = { 100, -62 }, RW = { -48, 0, 0 }, LF = { 0.1, 0, -0.5, 12, 4, 0 } }),
	key(0.86, "out", { Root = { -2, -58, 0 }, Move = { 0.1, -0.5, 0.58 }, RS = { -52, 0, 25 }, RE = { 106, -66 } }),
	key(1, "in", { Root = { -8, -38, 0 }, Move = { 0.02, -0.44, 0.1 }, Waist = { -8, -16, 0 }, Neck = { 12, 50, 0 }, RS = { -20, 0, 20 }, RE = { 88, -50 }, LF = { 0.1, 0.14, -0.95, 12, 4, 0 } }),
	key(1.5, "linear", { Root = { -14, -6, 0 }, Move = { -0.02, -0.56, -0.64 }, Waist = { -14, 6, 0 }, Neck = { 24, 2, 0 }, RS = { 64, 0, 4 }, RE = { 18, -10 }, RW = { -52, 0, 0 }, LF = { 0.1, 0, -1.35, 0, 4, 0 }, RF = { 0.2, 0, 0.75, -34, 44, 0 } }),
	key(2, "out", { Root = { -16, 4, 0 }, Move = { -0.03, -0.62, -0.78 }, Waist = { -18, 12, 0 }, Neck = { 28, -12, 0 }, RS = { 70, 0, 2 }, RE = { 9, -8 } }),
	key(2.3, "settle", { Move = { 0, -0.68, -0.8 }, Waist = { -22, 10, 3 }, RW = { -62, 0, 0 } }), -- overreached; the point dips
	key(2.62, "inout", { Root = { -12, -14, 0 }, Move = { 0, -0.5, -0.3 }, Waist = { -14, -4, 0 }, Neck = { 20, 18, 0 }, RS = { 16, 0, 14 }, RE = { 58, -30 }, RW = { -50, 0, 0 }, LF = { 0.1, 0.1, -0.95, 0, 4, 0 }, RF = { 0.2, 0, 0.75, -12, 44, 0 } }),
	key(3, "inout", SPEAR_GUARD),
})
-- The spear swung like a staff, because that is what he knows. It carries him round.
clip("GuardCut", "move", 0, {
	key(0, "", SPEAR_GUARD),
	key(0.52, "inout", { Root = { 0, -58, 0 }, Move = { 0.14, -0.3, 0.32 }, Waist = { 4, -32, 5 }, Neck = { 2, 80, 0 }, RS = { 86, 0, 44 }, RE = { 72, -70 }, RW = { -4, 0, 0 }, LF = { 0.1, 0, -0.5, 10, 4, 0 } }),
	key(0.88, "out", { Root = { 2, -64, 0 }, Move = { 0.17, -0.3, 0.38 }, Waist = { 6, -36, 7 }, Neck = { 0, 86, 0 }, RS = { 92, 0, 46 }, RE = { 76, -74 }, RW = { 2, 0, 0 } }),
	key(1, "in", { Root = { -5, -44, 0 }, Move = { 0.08, -0.34, 0.1 }, Waist = { -2, -28, 3 }, Neck = { 8, 62, 0 }, RS = { 84, 0, 38 }, RE = { 58, -78 }, RW = { -20, 0, 0 }, LF = { 0.1, 0.12, -0.8, 10, 4, 0 } }),
	key(1.5, "linear", { Root = { -13, 2, 0 }, Move = { -0.06, -0.48, -0.36 }, Waist = { -14, 4, -2 }, Neck = { 20, -6, 0 }, RS = { 70, 0, 2 }, RE = { 24, -84 }, RW = { -58, 0, 0 }, LF = { 0.1, 0, -1.1, 0, 4, 0 }, RF = { 0.2, 0, 0.75, -24, 44, 0 } }),
	key(2, "out", { Root = { -13, 40, 0 }, Move = { -0.18, -0.52, -0.42 }, Waist = { -18, 34, -5 }, Neck = { 22, -64, 0 }, RS = { 52, 0, -28 }, RE = { 38, -84 }, RW = { -56, 0, 0 } }),
	key(2.3, "settle", { Root = { -12, 52, 3 }, Move = { -0.28, -0.56, -0.36 }, Waist = { -22, 40, -9 }, Neck = { 18, -72, 0 }, RF = { 0.24, 0.1, 0.3, -30, 24, 0 } }),
	key(2.55, "inout", { Root = { -10, 30, 0 }, Move = { -0.1, -0.44, -0.1 }, Waist = { -16, 18, 0 }, Neck = { 14, -34, 0 }, RF = { 0.24, 0, 0.55, 0, 34, 0 }, LF = { 0.1, 0.08, -0.8, 0, 4, 0 }, RE = { 56, -70 } }),
	key(3, "inout", SPEAR_GUARD),
})

-- He goes down on one knee, lays the spear across the ground, takes his hand off it and lets his head sink.
local YIELDED: Parts = {
	Root = { -8, 0, 0 }, Move = { 0, -1.34, 0.1 }, Waist = { -22, 0, 0 }, Neck = { -32, 0, 3 },
	RS = { 30, 0, 8 }, RE = { 16, -10 }, RW = { -6, 0, 0 }, LS = { 34, 0, 0 }, LE = { 50, 40 }, LW = { -10, 0, 0 },
	RF = { 0.06, 0.38, 2.52, -172, 6, 4 }, LF = { 0.14, 0, -0.72, 0, 6, 8 }, Off = 0, Tumble = 0, Spin = 0, Taut = 0, Lay = 1,
}
clip("Yield", "once", 2.6, {
	key(0, "", SPEAR_GUARD),
	key(0.1, "out", { Root = { 5, -20, 3 }, Move = { 0, -0.3, 0.3 }, Waist = { 8, -10, 5 }, Neck = { -14, 20, 6 }, RS = { 10, 0, 24 }, RE = { 60, -20 }, RW = { -50, 0, 0 }, Off = 0, LS = { 40, 0, 20 }, LE = { 50, 10 }, LW = { 0, 0, 0 } }),
	key(0.34, "in", { Root = { -8, -6, 0 }, Move = { 0, -1.36, 0.1 }, Waist = { -14, -4, 2 }, Neck = { -4, 6, 4 }, RS = { 34, 0, 4 }, RE = { 50, 30 }, RF = { 0.06, 0.38, 2.52, -172, 6, 4 }, LF = { 0.14, 0, -0.72, 0, 6, 8 } }),
	key(0.4, "out", { Move = { 0, -1.3, 0.1 }, Waist = { -11, -4, 0 } }), -- the knee meets the ground
	key(0.6, "inout", { Root = { -20, 4, 0 }, Move = { 0, -1.36, -0.06 }, Waist = { -38, 6, 0 }, Neck = { 6, 0, 0 }, RS = { 62, 0, -4 }, RE = { 12, 50 }, RW = { -20, 0, 0 }, LS = { 40, 0, 10 }, Lay = 0.35 }),
	key(0.68, "out", { Waist = { -41, 6, 0 }, Lay = 1 }),
	key(0.76, "inout", { RS = { 66, 0, 2 } }), -- the hand stays on it a moment
	key(1, "inout", YIELDED),
})
clip("Yielded", "loop", 4.2, { -- breathes, and does not look up
	key(0, "", YIELDED),
	key(0.4, "", { Waist = { -18, 0, 0 }, Neck = { -34, 0, 3 }, Move = { 0, -1.33, 0.1 }, RS = { 27, 0, 9 }, LS = { 31, 0, 1 } }),
	key(0.62, "", { Waist = { -20, 0, 0 }, Neck = { -30, 3, 1 } }),
	key(1, "", YIELDED),
}, true)

------------------------------------------------------------------------------------------
-- The one in canvas. He has no eyes: he turns an ear, feels for warmth, and hauls the light.
------------------------------------------------------------------------------------------
local HAUL: Parts = {
	Root = { -5, -30, 0 }, Move = { 0.04, -0.3, 0.1 }, Waist = { -16, -8, 3 }, Neck = { 12, -14, 16 },
	RS = { 40, 0, 4 }, RE = { 42, -34 }, RW = { -50, 0, 0 }, LS = { 40, 0, 6 }, LE = { 40, 20 }, LW = { 0, 0, 0 },
	RF = { 0.24, 0, 0.7, 0, 44, 0 }, LF = { 0.16, 0, -0.55, 0, 10, 0 }, Off = 1, Tumble = 0, Spin = 0, Taut = 0, Lay = 0,
}
local SEARCH: Parts = with(HAUL, {
	Root = { -4, 8, 2 }, Move = { 0.08, -0.16, 0.04 }, Waist = { -14, 4, 2 }, Neck = { 8, 26, 18 },
	RS = { 4, 0, 16 }, RE = { 26, -10 }, RW = { -30, 0, 0 }, Off = 0,
	LS = { 58, 0, 14 }, LE = { 30, -40 }, LW = { 40, 0, 0 },
	RF = { 0.14, 0, 0.3, 0, 26, 0 }, LF = { 0.1, 0, -0.2, 0, 6, 0 },
})
clip("Canvas.Idle", "loop", 9, {
	key(0, "", SEARCH),
	key(0.14, "", { Neck = { 6, 30, 22 }, LS = { 62, 0, 22 }, Waist = { -14, 8, 2 } }), -- listens; holds quite still
	key(0.27, "", { Neck = { 6, 31, 23 } }),
	key(0.42, "", { Root = { -4, -8, -1 }, Move = { -0.04, -0.18, 0.04 }, Waist = { -18, -14, -2 }, Neck = { 14, -20, -8 }, LS = { 66, 0, -14 }, LE = { 24, -40 } }), -- the palm looks for warmth
	key(0.58, "", { Waist = { -20, -20, -3 }, Neck = { 10, -46, -20 }, LS = { 70, 0, -22 } }),
	key(0.72, "", { Neck = { 8, -48, -22 }, LW = { 46, 0, 0 } }),
	key(0.87, "", { Root = { -6, 2, 1 }, Waist = { -24, -4, 0 }, Neck = { -14, 4, 4 }, LS = { 34, 0, 4 }, LE = { 40, -20 }, Move = { 0.03, -0.22, 0.04 } }), -- nothing
	key(1, "", SEARCH),
}, true)
clip("Canvas.CombatIdle", "loop", 3.8, {
	key(0, "", HAUL),
	key(0.3, "", { Move = { -0.06, -0.36, 0.08 }, Waist = { -19, -2, -2 }, Neck = { 13, 0, 20 }, RS = { 44, 0, -6 } }),
	key(0.62, "", { Move = { 0.08, -0.33, 0.14 }, Waist = { -16, -14, 4 }, Neck = { 9, -24, 8 }, RS = { 38, 0, 12 } }),
	key(1, "", HAUL),
}, true)
clip("Canvas.Stand", "loop", 7, { -- the basket on the ground beside him, both hands on the shaft
	key(0, "", with(HAUL, { Root = { -2, 0, 0 }, Move = { 0, -0.1, 0.04 }, Waist = { -10, 0, 0 }, Neck = { -8, 0, 8 }, RS = { 30, 0, -4 }, RE = { 30, -20 }, RF = { 0.12, 0, 0.1, 0, 18, 0 }, LF = { 0.1, 0, -0.1, 0, 12, 0 } })),
	key(0.5, "", { Waist = { -13, 2, 1 }, Neck = { -10, 6, 12 } }),
	key(1, "", with(HAUL, { Root = { -2, 0, 0 }, Move = { 0, -0.1, 0.04 }, Waist = { -10, 0, 0 }, Neck = { -8, 0, 8 }, RS = { 30, 0, -4 }, RE = { 30, -20 }, RF = { 0.12, 0, 0.1, 0, 18, 0 }, LF = { 0.1, 0, -0.1, 0, 12, 0 } })),
}, true)
local CANVAS_BLOCK = with(HAUL, { Move = { 0, -0.4, 0.2 }, Neck = { 14, 10, 6 }, RS = { 66, 0, 16 }, RE = { 70, 40 }, RW = { -20, 0, 0 } })
clip("Canvas.Block", "loop", 2.6, { key(0, "", CANVAS_BLOCK), key(0.5, "", { Move = { 0, -0.43, 0.19 } }), key(1, "", CANVAS_BLOCK) }, true)
-- Sock-footed, feeling each step before he trusts it, one hand out in front, the iron dragging behind.
gait("Canvas.Walk", { stride = 3.9, duty = 0.66, lift = 0.3, heel = -10, push = 26, drop = 0.24, bob = 0.06, bobAt = 0.06, sway = 0.14, hips = 9, twist = 7, width = 0.08, toes = 10, arms = 5, bend = 3, center = 0.03,
	pose = with(SEARCH, { Root = { -8, 0, 0 }, Move = { 0, 0, 0 }, Waist = { -16, 6, 0 }, Neck = { 14, 16, 17 }, RS = { -26, 0, 14 }, RE = { 16, -10 }, RW = { -20, 0, 0 }, LS = { 72, 0, -4 }, LE = { 20, -40 } }) })
gait("Canvas.Jog", { stride = 5.8, duty = 0.5, lift = 0.42, heel = 2, push = 42, drop = 0.32, bob = 0.1, bobAt = 0.15, sway = 0.13, hips = 11, twist = 9, width = 0.06, toes = 10, arms = 8, bend = 4, center = 0.07,
	pose = with(HAUL, { Root = { -15, -8, 0 }, Move = { 0, 0, 0 }, Waist = { -18, -6, 0 }, Neck = { 24, -8, 14 } }) })
gait("Canvas.BlockWalk", { stride = 4, duty = 0.64, lift = 0.16, heel = 8, push = 22, drop = 0.36, bob = 0.03, bobAt = 0.04, sway = 0.08, hips = 4, twist = 4, width = 0.14, toes = 18, arms = 0, bend = 0, pose = with(CANVAS_BLOCK, { Root = { -8, -12, 0 }, Move = { 0, 0, 0 } }), center = 0.04 })

-- The basket is hauled round behind him, hangs there, and comes across at the end of its chain.
clip("CanvasSwing", "move", 0, {
	key(0, "", HAUL),
	key(0.5, "inout", { Root = { -2, -62, 0 }, Move = { 0.24, -0.46, 0.34 }, Waist = { -4, -38, 6 }, Neck = { 10, 20, 18 }, RS = { 46, 0, 60 }, RE = { 40, -72 }, RW = { -44, 0, 0 }, RF = { 0.32, 0, 0.75, 0, 54, 0 }, Taut = 0.15 }),
	key(0.86, "out", { Root = { 0, -72, 0 }, Move = { 0.3, -0.54, 0.42 }, Waist = { 0, -44, 9 }, Neck = { 8, 26, 24 }, RS = { 50, 0, 68 }, RE = { 44, -76 }, Taut = 0.3 }),
	key(1, "in", { Root = { -6, -48, 0 }, Move = { 0.16, -0.5, 0.16 }, Waist = { -6, -36, 5 }, Neck = { 12, 20, 12 }, RS = { 58, 0, 54 }, RE = { 30, -80 }, RW = { -50, 0, 0 }, LF = { 0.2, 0.1, -0.8, 8, 12, 0 }, Taut = 0.8 }),
	key(1.42, "linear", { Root = { -14, 4, 0 }, Move = { -0.08, -0.56, -0.32 }, Waist = { -14, 6, -3 }, Neck = { 18, 0, 0 }, RS = { 64, 0, 4 }, RE = { 14, -84 }, RW = { -62, 0, 0 }, LF = { 0.2, 0, -1.05, 0, 12, 0 }, RF = { 0.32, 0, 0.75, -22, 48, 0 }, Taut = 1 }),
	key(2, "out", { Root = { -13, 54, 0 }, Move = { -0.26, -0.56, -0.34 }, Waist = { -14, 42, -8 }, Neck = { 18, -30, -8 }, RS = { 54, 0, -30 }, RE = { 34, -84 }, RW = { -56, 0, 0 }, RF = { 0.32, 0, 0.75, -36, 40, 0 }, Taut = 0.7 }),
	key(2.4, "settle", { Root = { -12, 66, 0 }, Move = { -0.34, -0.62, -0.3 }, Waist = { -16, 50, -12 }, Neck = { 14, -34, -14 }, RS = { 44, 0, -34 }, Taut = 0 }), -- the weight goes on without him
	key(3, "inout", HAUL),
})
clip("CanvasBack", "move", 0, {
	key(0, "", with(HAUL, { Root = { -12, 60, 0 }, Move = { -0.32, -0.6, -0.3 }, Waist = { -16, 46, -10 }, Neck = { 14, -34, -14 }, RS = { 46, 0, -32 }, RE = { 36, -60 }, LF = { 0.2, 0, -1.05, 0, 12, 0 }, RF = { 0.32, 0, 0.75, -30, 40, 0 } })),
	key(0.6, "out", { Root = { -10, 70, 0 }, Move = { -0.38, -0.66, -0.16 }, Waist = { -10, 52, -12 }, Neck = { 12, -20, -20 }, RS = { 54, 0, -40 }, RE = { 52, 30 }, RW = { -40, 0, 0 }, Taut = 0.4 }),
	key(0.86, "inout", { Root = { -10, 72, 0 }, RE = { 54, 44 }, Taut = 0.5 }),
	key(1, "in", { Root = { -12, 48, 0 }, Move = { -0.24, -0.6, -0.26 }, Waist = { -12, 40, -6 }, Neck = { 16, -24, -10 }, RS = { 62, 0, -32 }, RE = { 40, 62 }, RW = { -46, 0, 0 }, Taut = 0.8 }),
	key(1.44, "linear", { Root = { -13, -6, 0 }, Move = { 0.04, -0.56, -0.3 }, Waist = { -14, -4, 0 }, Neck = { 18, 0, 6 }, RS = { 68, 0, 6 }, RE = { 14, 80 }, RW = { -62, 0, 0 }, RF = { 0.32, 0, 0.75, -14, 48, 0 }, Taut = 1 }),
	key(2, "out", { Root = { -8, -58, 0 }, Move = { 0.26, -0.52, -0.04 }, Waist = { -8, -42, 7 }, Neck = { 12, 22, 14 }, RS = { 62, 0, 48 }, RE = { 24, 82 }, RW = { -58, 0, 0 }, RF = { 0.32, 0, 0.75, 0, 54, 0 }, Taut = 0.7 }),
	key(2.3, "settle", { Root = { -4, -74, 4 }, Move = { 0.36, -0.58, 0.14 }, Waist = { 0, -50, 12 }, Neck = { 4, 30, 24 }, RS = { 50, 0, 62 }, Taut = 0 }), -- pulled half round by it
	key(2.62, "inout", { Root = { -12, -60, 0 }, Move = { 0.2, -0.66, 0.2 }, Waist = { -28, -26, 2 }, Neck = { 0, 10, 10 }, RS = { 34, 0, 30 }, RE = { 30, 20 } }),
	key(3, "inout", HAUL),
})
-- Turns his back half on you, takes the chain over his shoulder, runs, and slings the iron low along the ground.
clip("CanvasDrag", "move", 0, {
	key(0, "", HAUL),
	key(0.5, "inout", { Root = { -20, -70, 0 }, Move = { 0.1, -0.7, 0.2 }, Waist = { -26, -30, 0 }, Neck = { 30, 60, 16 }, RS = { -34, 0, 36 }, RE = { 20, -20 }, RW = { -30, 0, 0 }, Off = 0, LS = { 64, 0, 10 }, LE = { 30, -30 }, LW = { 30, 0, 0 }, RF = { 0.3, 0, 0.8, 0, 50, 0 }, LF = { 0.16, 0, -0.6, 0, 8, 0 } }),
	key(0.86, "out", { Root = { -24, -76, 0 }, Move = { 0.12, -0.84, 0.28 }, Waist = { -30, -34, 0 }, Neck = { 34, 68, 22 }, RS = { -42, 0, 38 }, Taut = 0.2 }),
	key(1, "in", { Root = { -30, -40, 0 }, Move = { 0.02, -0.7, -0.1 }, Waist = { -22, -20, 0 }, Neck = { 36, 40, 12 }, RS = { 4, 0, 34 }, RE = { 14, -46 }, RW = { -20, 0, 0 }, RF = { 0.24, 0.2, 0.3, -30, 30, 0 }, Taut = 0.7 }),
	key(1.36, "linear", { Root = { -30, 4, 0 }, Move = { 0, -0.66, -0.6 }, Waist = { -22, 4, 0 }, Neck = { 40, -6, 0 }, RS = { 60, 0, 6 }, RE = { 10, -50 }, RW = { -34, 0, 0 }, LS = { 10, 0, 34 }, RF = { 0.2, 0.06, -0.8, 6, 14, 0 }, LF = { 0.16, 0, -0.1, -40, 8, 0 }, Taut = 1 }),
	key(2, "out", { Root = { -32, 22, 0 }, Move = { -0.06, -0.86, -0.82 }, Waist = { -30, 22, 0 }, Neck = { 46, -34, 0 }, RS = { 62, 0, -14 }, RE = { 8, -40 }, RW = { -30, 0, 0 }, RF = { 0.2, 0, -1.3, 0, 14, 0 }, LF = { 0.16, 0, 0.2, -50, 8, 0 }, LS = { -24, 0, 38 }, Taut = 0.8 }),
	key(2.3, "settle", { Root = { -34, 26, 4 }, Move = { -0.06, -1.08, -0.88 }, Waist = { -38, 22, 5 }, Neck = { 30, -20, 12 }, LS = { 30, 0, 16 }, Taut = 0 }),
	key(2.62, "inout", { Root = { -26, 10, 0 }, Move = { 0, -0.86, -0.6 }, Waist = { -34, 6, 0 }, Neck = { 14, 10, 16 }, RS = { 44, 0, 0 }, RE = { 26, -30 } }), -- finds the shaft again
	key(3, "inout", HAUL),
})
-- Up over the head at the full length of the chain, and a long moment in which you can see the coals.
clip("CanvasSlam", "move", 0, {
	key(0, "", HAUL),
	key(0.28, "inout", { Root = { -16, -20, 0 }, Move = { 0, -0.66, 0.16 }, Waist = { -26, -4, 0 }, Neck = { 22, 0, 10 }, RS = { 26, 0, 0 }, RE = { 26, -10 }, RW = { -30, 0, 0 } }),
	key(0.6, "inout", { Root = { 10, -14, 0 }, Move = { 0, -0.06, 0.36 }, Waist = { 18, -6, 0 }, Neck = { -6, 10, 8 }, RS = { 150, 0, 4 }, RE = { 50, -4 }, RW = { -8, 0, 0 }, LF = { 0.16, 0, -0.55, 12, 10, 0 }, Taut = 0.75 }),
	key(0.88, "out", { Root = { 13, -15, 0 }, Move = { 0, -0.04, 0.44 }, Waist = { 25, -7, 0 }, Neck = { 6, 10, 14 }, RS = { 158, 0, 3 }, RE = { 64, -4 }, RW = { 4, 0, 0 }, Taut = 0.55 }),
	key(1, "in", { Root = { 4, -8, 0 }, Move = { 0, -0.1, 0.06 }, Waist = { 16, -4, 0 }, Neck = { 4, 6, 6 }, RS = { 142, 0, 2 }, RE = { 30, -4 }, RW = { -16, 0, 0 }, LF = { 0.18, 0.2, -0.85, 12, 10, 0 }, RF = { 0.24, 0, 0.7, -16, 44, 0 }, Taut = 1 }),
	key(1.34, "linear", { Root = { -18, 0, 0 }, Move = { 0, -0.56, -0.44 }, Waist = { -28, 2, 0 }, Neck = { 30, 0, 0 }, RS = { 84, 0, -6 }, RE = { 10, -4 }, RW = { -66, 0, 0 }, LF = { 0.18, 0, -1.25, 0, 10, 0 }, RF = { 0.24, 0, 0.7, -32, 44, 0 }, Taut = 1 }),
	key(1.72, "out", { Root = { -30, 4, 0 }, Move = { 0, -1.0, -0.62 }, Waist = { -44, 4, 0 }, Neck = { 46, -4, 0 }, RS = { 62, 0, -10 }, RE = { 8, -4 }, RW = { -50, 0, 0 }, RF = { 0.24, 0, 0.7, -46, 44, 0 }, Taut = 0.8 }),
	key(2.05, "out", { Root = { -27, 4, 0 }, Move = { 0, -0.92, -0.6 }, RS = { 66, 0, -10 }, Taut = 0 }),
	key(2.45, "settle", { Root = { -31, 4, 0 }, Move = { 0, -1.08, -0.6 }, Waist = { -46, 4, 0 }, Neck = { 26, 10, 14 }, RS = { 60, 0, -10 } }),
	key(2.7, "inout", { Root = { -22, -8, 0 }, Move = { 0, -0.8, -0.3 }, Waist = { -32, 0, 0 }, Neck = { 18, 0, 14 }, RS = { 48, 0, -4 }, RE = { 26, -14 } }), -- heaves it loose
	key(3, "inout", HAUL),
})
-- He lifts the light as high as he can, as he once wished somebody had, and lets it fall.
clip("CanvasEmbers", "move", 0, {
	key(0, "", HAUL),
	key(0.24, "inout", { Root = { -14, -4, 0 }, Move = { 0, -0.7, 0.04 }, Waist = { -32, 0, 0 }, Neck = { -16, 0, 6 }, RS = { 34, 0, -6 }, RE = { 22, -6 }, RW = { -20, 0, 0 }, RF = { 0.3, 0, 0.15, 0, 26, 0 }, LF = { 0.28, 0, -0.1, 0, 22, 0 } }),
	key(0.62, "inout", { Root = { 5, 0, 0 }, Move = { 0, -0.02, 0.06 }, Waist = { 12, 0, 0 }, Neck = { 26, 0, 6 }, RS = { 146, 0, 6 }, RE = { 22, -4 }, RW = { -92, 0, 0 }, Taut = 0.9 }),
	key(0.9, "out", { Root = { 7, 0, 0 }, Move = { 0, 0.02, 0.08 }, Waist = { 15, 0, 0 }, Neck = { 34, 0, 3 }, RS = { 152, 0, 6 }, RE = { 14, -4 }, RW = { -96, 0, 0 }, Taut = 0.95 }),
	key(1, "in", { Root = { 0, 0, 0 }, Move = { 0, -0.12, 0 }, Waist = { 4, 0, 0 }, Neck = { 14, 0, 0 }, RS = { 140, 0, 4 }, RE = { 24, -4 }, RW = { -80, 0, 0 }, Taut = 1 }),
	key(1.4, "in", { Root = { -20, 0, 0 }, Move = { 0, -1.0, -0.14 }, Waist = { -34, 0, 0 }, Neck = { 14, 0, 0 }, RS = { 60, 0, 0 }, RE = { 14, -4 }, RW = { -50, 0, 0 }, RF = { 0.34, 0, 0.4, -30, 32, 0 }, Taut = 0.9 }),
	key(2, "out", { Root = { -22, 0, 0 }, Move = { 0, -1.18, -0.16 }, Waist = { -40, 0, 0 }, Neck = { 0, 0, 0 }, RS = { 54, 0, 0 }, RE = { 16, -4 }, Taut = 0 }),
	key(2.55, "inout", { Root = { -22, 0, 3 }, Move = { 0, -1.22, -0.12 }, Waist = { -44, 0, 4 }, Neck = { -16, 10, 12 } }), -- listens to where the sparks go
	key(3, "inout", HAUL),
})
clip("Canvas.Stagger", "once", 0.7, {
	key(0, "", HAUL),
	key(0.18, "out", { Root = { 12, 16, 6 }, Move = { 0, -0.26, 0.4 }, Waist = { 16, 26, 10 }, Neck = { -20, 10, 22 }, RS = { 20, 0, 40 }, RE = { 36, 0 }, LS = { 60, 0, 44 }, LE = { 30, 0 }, Off = 0, RF = { 0.22, 0.12, 0.85, -10, 36, 0 }, LF = { 0.14, 0, -0.3, 14, 10, 0 } }),
	key(0.5, "out", { Root = { -10, 6, 2 }, Move = { 0, -0.56, 0.52 }, Waist = { -28, 10, 4 }, Neck = { 6, -8, 18 }, RS = { 30, 0, 20 }, LS = { 50, 0, 6 }, RF = { 0.22, 0, 1.15, 0, 36, 0 }, LF = { 0.14, 0, -0.15, 0, 10, 0 } }),
	key(1, "inout", HAUL),
})
clip("Canvas.Broken", "once", 1.6, { -- thrown back, then on his hands almost, feeling for the shaft
	key(0, "", HAUL),
	key(0.1, "out", { Root = { 14, -14, 0 }, Move = { 0.05, -0.2, 0.44 }, Waist = { 20, -12, 0 }, Neck = { -16, 10, 14 }, RS = { 50, 0, 66 }, RE = { 30, 0 }, LS = { 62, 0, 70 }, LE = { 30, 0 }, Off = 0, RF = { 0.24, 0.12, 0.85, -16, 38, 0 }, LF = { 0.16, 0, -0.35, 18, 10, 0 } }),
	key(0.28, "inout", { Root = { -12, -8, 3 }, Move = { 0.06, -0.72, 0.6 }, Waist = { -30, -6, 4 }, Neck = { 0, 6, 10 }, RS = { 36, 0, 24 }, LS = { 50, 0, 16 }, RF = { 0.24, 0, 1.2, 0, 38, 0 }, LF = { 0.16, 0, -0.2, 0, 10, 0 } }),
	key(0.5, "inout", { Root = { -24, -4, 0 }, Move = { 0.04, -0.98, 0.5 }, Waist = { -46, 0, 0 }, Neck = { 0, -20, 18 }, RS = { 64, 0, 10 }, RE = { 12, 0 }, LS = { 78, 0, -10 }, LE = { 14, -30 }, LW = { 30, 0, 0 } }),
	key(0.72, "inout", { Waist = { -44, 8, 0 }, Neck = { 0, 18, 18 }, LS = { 74, 0, 22 }, Move = { 0.02, -0.92, 0.5 } }),
	key(1, "inout", HAUL),
})
-- He sits down by the basket like somebody who has got home, and leans his head towards it.
local WARM: Parts = {
	Root = { -6, 0, 0 }, Move = { 0, -1.42, 0.1 }, Waist = { -24, 0, 4 }, Neck = { -22, 8, 16 },
	RS = { 46, 0, 4 }, RE = { 18, -10 }, RW = { -56, 0, 0 }, LS = { 66, 0, -6 }, LE = { 16, -30 }, LW = { 50, 0, 0 }, Off = 0,
	RF = { 0.08, 0.38, 2.5, -172, 8, 6 }, LF = { 0.1, 0.38, 2.44, -172, 8, 6 }, Tumble = 0, Spin = 0, Taut = 0, Lay = 0,
}
clip("Canvas.Dead", "once", 3.8, {
	key(0, "", HAUL),
	key(0.1, "out", { Root = { 6, -8, 4 }, Move = { 0, -0.3, 0.3 }, Waist = { 8, -4, 6 }, Neck = { 0, 10, 16 }, RS = { 30, 0, 16 }, LS = { 40, 0, 20 }, Off = 0 }),
	key(0.26, "inout", { Root = { -10, 0, -2 }, Move = { 0, -0.7, 0.1 }, Waist = { -20, 0, -3 }, Neck = { 6, -10, 8 }, RS = { 40, 0, 6 }, LS = { 54, 0, 4 } }),
	key(0.42, "in", with(WARM, { Waist = { -14, 0, 0 }, Neck = { 4, 0, 6 }, LS = { 40, 0, 10 } })),
	key(0.48, "out", { Move = { 0, -1.36, 0.1 }, Waist = { -10, 0, 0 } }),
	key(0.7, "inout", { Move = { 0, -1.42, 0.1 }, Waist = { -20, 0, 0 }, Neck = { 2, -12, 18 }, LS = { 74, 0, -4 } }), -- the hand finds the warmth
	key(1, "inout", WARM),
})
clip("Canvas.Rest", "loop", 6, { key(0, "", WARM), key(0.5, "", { Waist = { -27, 0, 4 }, Neck = { -20, 10, 17 } }), key(1, "", WARM) }, true)
clip("Canvas.Kneel", "loop", 6, { key(0, "", WARM), key(0.5, "", { Waist = { -27, 0, 4 }, Neck = { -20, 10, 17 } }), key(1, "", WARM) }, true)

------------------------------------------------------------------------------------------
-- Talking. `Listen` is a person standing in their own way; `Talk` is the same person with small gestures on top.
------------------------------------------------------------------------------------------
type Beat = { t: number, p: Parts }
local function talker(owner: string, seconds: number, base: Parts, beats: { Beat }, shift: Parts, idle: Parts)
	local rest: Key = key(1, "", base)
	local listen = { key(0, "", base), key(0.3, "", shift), key(0.66, "", with(base, idle)), rest }
	clip(owner .. "Listen", "loop", 6.4, listen, true)
	if owner ~= "" then
		clip(owner .. "Stand", "loop", 6.4, listen, true)
	end
	local talk = { key(0, "", base) }
	for _, b in beats do
		table.insert(talk, key(b.t, "", with(base, b.p)))
	end
	table.insert(talk, rest)
	clip(owner .. "Talk", "loop", seconds, talk, true)
end
local EMPTY: Parts = with(STAND, { RS = { 2, -6, 8 }, RE = { 16, -8 }, RW = { 0, 0, 0 }, Neck = { -2, 0, 0 }, Taut = 0, Lay = 0 })
gait("None.Walk", { stride = 4.4, duty = 0.6, lift = 0.26, heel = 16, push = 38, drop = 0.1, bob = 0.045, bobAt = 0.04, sway = 0.07, hips = 7, twist = 11, width = -0.06, toes = 7, arms = 19, bend = 8, pose = with(WALK_ARMS, { RS = { 3, -6, 8 }, RW = { 0, 0, 0 } }), center = 0.02 })

-- Whoever has no manner of their own (Ylva with the axe held low, Hallvard).
talker("", 7, with(STAND, { Neck = { -2, 0, 0 } }), {
	{ t = 0.12, p = { Neck = { 5, 3, 2 }, Waist = { -3, 2, 2 }, LS = { 14, 6, 9 }, LE = { 40, 20 } } },
	{ t = 0.26, p = { Neck = { -5, -2, 0 }, LS = { 24, 0, 10 }, LE = { 58, -30 } } },
	{ t = 0.42, p = { Neck = { 3, -7, -2 }, Waist = { -4, -2, 0 }, LS = { 18, 0, 8 }, LE = { 46, -10 } } },
	{ t = 0.6, p = { Neck = { -7, 4, 0 }, LS = { 6, 6, 8 }, LE = { 24, 10 } } },
	{ t = 0.8, p = { Neck = { 2, 6, 3 }, Waist = { -4, 0, 1 }, LS = { 10, 6, 9 }, LE = { 32, 10 } } },
}, { Neck = { -3, 4, 3 }, Waist = { -4, 0, 2 }, LS = { 4, 6, 9 } }, { Neck = { -6, -3, 0 }, Move = { -0.03, -0.06, 0 }, Root = { 0, -2, 1 } })

-- Asgrim stoops, one hand in the seed pouch, and turns the other up as if weighing grain in it.
local ASGRIM = with(EMPTY, { Root = { -3, 4, 0 }, Move = { 0, -0.12, 0.04 }, Waist = { -13, 4, 0 }, Neck = { 8, -4, -4 }, RS = { 8, 34, 4 }, RE = { 62, 0 }, RW = { -14, 0, 0 }, LS = { 10, 0, 8 }, LE = { 34, 10 } })
talker("Asgrim.", 8.4, ASGRIM, {
	{ t = 0.1, p = { Neck = { 12, -2, -6 }, LS = { 30, 0, 6 }, LE = { 58, -50 } } },
	{ t = 0.22, p = { Neck = { 4, -6, -3 }, LS = { 36, 0, 14 }, LE = { 62, -70 }, Waist = { -15, 6, 0 } } },
	{ t = 0.3, p = { Neck = { 10, 0, -6 }, LS = { 33, 0, 14 }, LE = { 68, -70 } } }, -- weighs it
	{ t = 0.46, p = { Neck = { -4, -22, -2 }, LS = { 18, 0, 8 }, LE = { 44, -10 } } }, -- looks at the ground instead
	{ t = 0.6, p = { Neck = { 0, -18, 0 }, LS = { 12, 0, 8 } } },
	{ t = 0.76, p = { Neck = { 14, -2, -7 }, LS = { 26, 52, 0 }, LE = { 112, 0 }, Waist = { -11, 2, 0 } } }, -- hand to his chest
	{ t = 0.88, p = { Neck = { 8, -4, -4 }, LS = { 24, 52, 0 }, LE = { 110, 0 } } },
}, { Neck = { 4, -6, -9 }, Waist = { -15, 3, 0 }, RS = { 10, 34, 5 }, RE = { 57, 0 } }, { Neck = { 0, 2, -3 }, Move = { 0.04, -0.13, 0.04 }, Waist = { -14, 5, 1 } })

-- Thyra keeps rubbing one hand with the other. She sways a very little, and catches herself.
local THYRA = with(EMPTY, { Root = { -1, 0, 0 }, Move = { 0.03, -0.06, 0 }, Waist = { -7, 0, 0 }, Neck = { -4, 0, 2 }, RS = { 24, 44, -2 }, RE = { 78, 0 }, LS = { 28, 44, -2 }, LE = { 70, 0 } })
talker("Thyra.", 7.6, THYRA, {
	{ t = 0.1, p = { Neck = { 4, 2, 2 }, RS = { 30, 46, -2 }, LS = { 24, 43, -2 } } },
	{ t = 0.22, p = { Neck = { 0, -4, 0 }, RS = { 21, 43, -2 }, LS = { 32, 46, -2 } } },
	{ t = 0.38, p = { Neck = { 2, 4, 0 }, RS = { 26, 2, 10 }, RE = { 62, -50 }, LS = { 26, 42, -2 }, LE = { 64, 0 } } }, -- one hand opens, flat
	{ t = 0.5, p = { Neck = { -6, 6, 0 }, RS = { 21, 0, 12 }, RE = { 54, -50 }, LS = { 26, 42, -2 }, LE = { 64, 0 } } },
	{ t = 0.68, p = { Neck = { -14, -6, 6 }, Waist = { -10, 0, 2 }, Move = { 0.08, -0.08, 0 } } }, -- nearly asleep on the word
	{ t = 0.76, p = { Neck = { 5, 0, 0 }, Waist = { -4, 0, 0 } } },
}, { Neck = { -9, 2, 5 }, Waist = { -9, 0, 2 }, Move = { 0.08, -0.08, 0 }, RS = { 28, 45, -2 }, LS = { 25, 44, -2 } }, { Neck = { -16, -2, 6 }, Waist = { -10, 0, -1 }, Move = { -0.02, -0.08, 0 } })

-- Orm stands wide and talks with his shoulders. The left hand never leaves the stick for long.
local ORM = with(EMPTY, { Root = { 2, -4, 0 }, Move = { 0, -0.06, 0.02 }, Waist = { 3, 0, 0 }, Neck = { 0, 4, 3 }, RS = { 4, 0, 20 }, RE = { 50, 50 }, LS = { 6, 22, 5 }, LE = { 46, 0 }, RF = { 0.16, 0, 0.05, 0, 20, 0 }, LF = { 0.16, 0, -0.05, 0, 18, 0 } })
talker("Orm.", 6.8, ORM, {
	{ t = 0.09, p = { Neck = { 8, 6, 5 }, RS = { 30, 0, 24 }, RE = { 62, -50 }, Waist = { 6, 4, 0 } } }, -- arm out: what can you do
	{ t = 0.2, p = { Neck = { 4, 10, 8 }, RS = { 36, 0, 38 }, RE = { 54, -70 }, Waist = { 7, 6, -2 } } },
	{ t = 0.29, p = { Neck = { 9, 4, 4 }, RS = { 34, 0, 36 }, RE = { 60, -70 } } },
	{ t = 0.45, p = { Neck = { 2, -8, -4 }, RS = { 16, 46, 6 }, RE = { 78, 0 }, Waist = { 5, -4, 0 }, Move = { 0, -0.09, 0.02 } } }, -- pats his own belly, laughs
	{ t = 0.52, p = { Neck = { 8, -6, -4 }, RS = { 12, 46, 8 }, RE = { 72, 0 }, Waist = { 8, -4, 0 } } },
	{ t = 0.59, p = { Neck = { 3, -6, -3 }, RS = { 16, 46, 6 }, RE = { 78, 0 }, Waist = { 4, -4, 0 } } },
	{ t = 0.78, p = { Neck = { -16, 16, 0 }, Waist = { -3, 2, 0 }, LS = { 12, 26, 3 }, LE = { 42, 0 } } }, -- looks down at the stick
	{ t = 0.88, p = { Neck = { -14, 14, 0 }, Waist = { -3, 2, 0 }, LS = { 12, 26, 3 }, LE = { 45, 0 } } },
}, { Neck = { 3, 8, 6 }, Waist = { 5, 2, 0 }, RS = { 6, 0, 21 } }, { Neck = { -8, 10, 0 }, Waist = { 1, 0, 0 }, Move = { -0.04, -0.07, 0.02 } })

-- Aud stands square with the mallet hanging. She spends her movements as she spends pegs.
local AUD = with(STAND, { Root = { 0, 0, 0 }, Move = { 0, -0.04, 0 }, Waist = { -2, 0, 0 }, Neck = { -1, 0, 0 }, RS = { 4, -6, 9 }, RE = { 12, -6 }, RW = { -58, 0, 0 }, LS = { 2, 4, 7 }, LE = { 12, 8 }, RF = { 0.1, 0, 0.04, 0, 12, 0 }, LF = { 0.1, 0, -0.04, 0, 12, 0 } })
talker("Aud.", 8.8, AUD, {
	{ t = 0.12, p = { Neck = { 2, 0, 0 } } },
	{ t = 0.24, p = { Neck = { -3, 0, 0 }, Waist = { -3, 0, 0 } } },
	{ t = 0.42, p = { Neck = { 0, 26, 0 }, RS = { 30, 0, 12 }, RE = { 20, -6 }, RW = { -30, 0, 0 }, Waist = { -2, -6, 0 } } }, -- points with the mallet, at the gate
	{ t = 0.52, p = { Neck = { 0, 28, 0 }, RS = { 32, 0, 12 }, RE = { 18, -6 }, RW = { -28, 0, 0 }, Waist = { -2, -6, 0 } } },
	{ t = 0.68, p = { Neck = { 0, 0, 0 } } },
	{ t = 0.84, p = { Neck = { -2, 0, 5 }, Waist = { -2, 2, 0 } } },
}, { Neck = { -1, 0, 2 }, Waist = { -3, 0, 0 }, RS = { 5, -6, 10 } }, { Neck = { 0, -4, 0 }, Move = { 0.03, -0.05, 0 } })

-- What each body has in its hands when nobody has said otherwise.
local CARRIES: { [string]: string } = { Hallvard = "Oar", Guard = "Spear", Canvas = "Chain", Aud = "Mallet", Asgrim = "None", Thyra = "None", Orm = "None" }
function Clips.weaponOf(rig: string): string
	return CARRIES[rig] or "Axe"
end

return Clips
