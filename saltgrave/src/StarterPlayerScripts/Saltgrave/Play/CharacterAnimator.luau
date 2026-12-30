--!strict
-- Poses every Combatant and Actor on this client by writing Motor6D.Transform.
-- There are no Animators and no uploaded animations: Clips holds the poses, PoseSolver bends the
-- limbs, this file decides what plays, and blends.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Clips = require(script.Parent.Clips)
local Moves = require(ReplicatedStorage.Saltgrave.Moves)
local PoseProps = require(script.Parent.PoseProps)
local PoseSolver = require(script.Parent.PoseSolver)

type Pose = PoseSolver.Pose

export type Side = "Left" | "Right"
export type Connection = { disconnect: () -> () }

type OneShot = { clip: Clips.Clip, time: number, strength: number }
type Predicted = { id: string, start: number, speed: number, server: number? }
type Rec = {
	model: Model,
	root: BasePart,
	actor: boolean,
	living: boolean,
	motors: { [string]: Motor6D },
	names: { string },
	out: { [string]: CFrame },
	dims: PoseSolver.Dims,
	rig: string,
	weapon: string,
	stale: boolean, -- weapon changed, measure again
	grip: Motor6D?, -- hand to weapon; only moved when a weapon is laid down
	laid: boolean,
	chain: PoseSolver.Chain?, -- a weight on a chain, with its own motors
	chainMotors: { [string]: Motor6D },
	speak: number, -- 0 listening, 1 talking
	props: PoseProps.Props,
	links: { RBXScriptConnection },

	pose: Pose, -- what is shown, before additives
	from: Pose, -- where the running crossfade started
	fade: number, -- seconds left
	fadeTime: number,
	playing: string,
	playKey: number, -- which start of it, so the same move twice starts twice
	playStart: number, -- local clock
	playSpan: number, -- seconds a "once" clip takes
	first: boolean,

	lastAt: Vector3,
	lastYaw: number,
	vx: number, -- smoothed root-space velocity
	vz: number,
	yawRate: number,
	dirX: number,
	dirZ: number,
	stride: number, -- 0..1 through the step
	moving: number, -- 0 standing, 1 walking
	guard: number, -- 0 at ease, 1 weapon ready
	block: number,
	heat: number, -- seconds left of being on guard
	rollX: number,
	rollZ: number,
	stomped: boolean,

	lookYaw: number,
	lookPitch: number,
	lookWeight: number,
	blow: number,
	blowSpeed: number,
	sway: number,
	swaySpeed: number,
	hits: { OneShot },
	seed: number,
	wait: number, -- time saved up by the distance LOD
	skip: number,
}

local CharacterAnimator = {}

------------------------------------------------------------------ footsteps
local listeners: { [number]: (Model, Side) -> () } = {}
local nextListener = 0
CharacterAnimator.footstep = {
	connect = function(fn: (model: Model, side: Side) -> ()): Connection
		nextListener += 1
		local id = nextListener
		listeners[id] = fn
		return {
			disconnect = function()
				listeners[id] = nil
			end,
		}
	end,
}
local function step(model: Model, side: Side)
	for _, fn in listeners do
		task.spawn(fn, model, side)
	end
end

------------------------------------------------------------------ state
local recs: { [Model]: Rec } = {}
local order: { Rec } = {}
local pending: { [Model]: boolean } = {}
local predicted: Predicted? = nil
local spent = -1 -- MoveStart the prediction already played
local lockTarget: () -> Model? = function(): Model?
	return nil
end
local scratchA, scratchB, scratchC, scratchD, shown = PoseSolver.new(), PoseSolver.new(), PoseSolver.new(), PoseSolver.new(), PoseSolver.new()

-- Arms and chest only.
local armsMask = table.create(PoseSolver.Size, 0)
for i = 13, 28 do
	armsMask[i] = 1
end
armsMask[41] = 1

local FADES: { [string]: number } = { Stagger = 0.06, Broken = 0.07, Dead = 0.1, Rest = 0.5, Attack = 0.13, Dodge = 0.05, Parry = 0.05, Drink = 0.16, Move = 0.24, Actor = 0.5, Yield = 0.12 }

local function approach(value: number, goal: number, rate: number, dt: number): number
	return goal + (value - goal) * math.exp(-rate * dt)
end

local function smooth(a: number, b: number, v: number): number
	local u = math.clamp((v - a) / (b - a), 0, 1)
	return u * u * (3 - 2 * u)
end

local function numberOf(model: Model, name: string, default: number): number
	local v = model:GetAttribute(name)
	return if type(v) == "number" and v == v then v else default
end

-- Those who do not breathe much any more.
local DROWNED: { [string]: boolean } = { Draugr = true, Shieldman = true, Hallvard = true, Canvas = true }

local function textOf(model: Model, name: string): string
	local v = model:GetAttribute(name)
	return if type(v) == "string" then v else ""
end

------------------------------------------------------------------ reading a rig
local function gripOf(part: Instance?): Vector3?
	local a = if part then part:FindFirstChild("Grip") else nil
	return if a and a:IsA("Attachment") then a.Position else nil
end

local function measure(model: Model, motors: { [string]: Motor6D }, root: BasePart, humanoid: Humanoid): PoseSolver.Dims
	local joints: PoseSolver.Offsets = {}
	for name, m in motors do
		joints[name] = { c0 = m.C0.Position, c1 = m.C1.Position }
	end
	local height = humanoid.HipHeight + root.Size.Y / 2
	local k = height / 3
	local hand, foot = model:FindFirstChild("RightHand"), model:FindFirstChild("RightFoot")
	local footSize = if foot and foot:IsA("BasePart") then foot.Size else Vector3.new(0.4, 0.36, 1) * k
	local gripR = gripOf(hand) or Vector3.new(0, -0.02, -0.02) * k
	local off: Vector3? = nil
	local tip: Vector3? = nil
	local joint = hand and hand:FindFirstChild("WeaponGrip")
	if joint and joint:IsA("Motor6D") and joint.Part1 then
		gripR = joint.C0.Position
		local held = joint.C1.Position
		local handle = joint.Part1 :: BasePart
		local a, b = handle:FindFirstChild("OffGrip"), handle:FindFirstChild("TrailA") or handle:FindFirstChild("ChainRoot")
		off = if a and a:IsA("Attachment") then a.Position - held else nil
		tip = if b and b:IsA("Attachment") then b.Position - held else nil
	end
	return PoseSolver.dims(joints, height, footSize, gripR, Vector3.new(-gripR.X, gripR.Y, gripR.Z), off, tip)
end

-- The motors a weapon brings along: its grip, and the links if it hangs on a chain.
local function findWeapon(r: Rec)
	r.grip, r.chain, r.laid = nil, nil, false
	table.clear(r.chainMotors)
	local hand, weapon = r.model:FindFirstChild("RightHand"), r.model:FindFirstChild("Weapon")
	local grip = hand and hand:FindFirstChild("WeaponGrip")
	if grip and grip:IsA("Motor6D") then
		r.grip = grip
	end
	local first: Motor6D? = nil
	if weapon then
		for _, part in weapon:GetChildren() do
			for _, j in part:GetChildren() do
				if j:IsA("Motor6D") and string.sub(j.Name, 1, 5) == "Chain" then
					r.chainMotors[j.Name] = j
					if j.Name == "Chain1" then
						first = j
					end
				end
			end
		end
	end
	if first and grip and grip:IsA("Motor6D") then
		local lengths = PoseSolver.chainLengths(function(n: number): { c0: Vector3, c1: Vector3 }?
			local j = r.chainMotors["Chain" .. n]
			return if j then { c0 = j.C0.Position, c1 = j.C1.Position } else nil
		end)
		r.chain = PoseSolver.newChain(r.dims.k, first.C0.Position - grip.C1.Position, lengths)
	end
end

local NEEDED = { "Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist", "RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle" }

local function drop(model: Model)
	pending[model] = nil
	local r = recs[model]
	if not r then
		return
	end
	recs[model] = nil
	local at = table.find(order, r)
	if at then
		table.remove(order, at)
	end
	for _, c in r.links do
		c:Disconnect()
	end
	r.props.destroy()
end

local function build(model: Model, actor: boolean): boolean
	local root, humanoid = model:FindFirstChild("HumanoidRootPart"), model:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid then
		return false
	end
	local motors: { [string]: Motor6D } = {}
	for _, limb in model:GetChildren() do
		if limb:IsA("BasePart") then
			for _, j in limb:GetChildren() do
				if j:IsA("Motor6D") and j.Name ~= "WeaponGrip" then
					motors[j.Name] = j
				end
			end
		end
	end
	for _, name in NEEDED do
		if not motors[name] then
			return false
		end
	end
	local names: { string } = {}
	for name in motors do
		table.insert(names, name)
	end
	local weapon = textOf(model, "Weapon")
	local rig = textOf(model, "Rig")
	rig = if rig ~= "" then rig else model.Name
	local _, yaw = root.CFrame:ToOrientation()
	local r: Rec = {
		model = model, root = root, actor = actor, living = false, motors = motors, names = names, out = {},
		dims = measure(model, motors, root, humanoid), rig = rig,
		weapon = if weapon ~= "" then weapon else Clips.weaponOf(rig),
		stale = false, grip = nil, laid = false, chain = nil, chainMotors = {}, speak = 0, props = PoseProps.new(model), links = {},
		pose = PoseSolver.new(), from = PoseSolver.new(), fade = 0, fadeTime = 1, playing = "", playKey = 0, playStart = os.clock(), playSpan = 1, first = true,
		lastAt = root.Position, lastYaw = yaw, vx = 0, vz = 0, yawRate = 0, dirX = 0, dirZ = -1,
		stride = 0, moving = 0, guard = 0, block = 0, heat = 0, rollX = 0, rollZ = -1, stomped = false,
		lookYaw = 0, lookPitch = 0, lookWeight = 0, blow = 0, blowSpeed = 0, sway = 0, swaySpeed = 0, hits = {},
		seed = (#order * 2.399) % 6.28, wait = 0, skip = 0,
	}
	local function changed()
		r.stale = true
	end
	local hand = model:FindFirstChild("RightHand")
	if hand then
		table.insert(r.links, hand.ChildAdded:Connect(changed))
		table.insert(r.links, hand.ChildRemoved:Connect(changed))
	end
	table.insert(r.links, model:GetAttributeChangedSignal("Weapon"):Connect(changed))
	findWeapon(r)
	if model:GetAttribute("Hall") ~= nil then
		PoseProps.dress(model)
	end
	table.insert(r.links, model:GetAttributeChangedSignal("Hall"):Connect(function()
		PoseProps.dress(model)
	end))
	recs[model] = r
	table.insert(order, r)
	return true
end

-- Tags can arrive before the limbs do.
local function adopt(inst: Instance, actor: boolean)
	if not inst:IsA("Model") or recs[inst] or pending[inst] then
		return
	end
	local model = inst
	pending[model] = true
	task.spawn(function()
		local tries = 0
		while pending[model] and tries < 200 do
			if build(model, actor) then
				break
			end
			tries += 1
			task.wait(0.05)
		end
		pending[model] = nil
	end)
end

------------------------------------------------------------------ choosing what plays
local TIMED: { [string]: boolean } = { Attack = true, Dodge = true, Parry = true, Drink = true }

local function begin(r: Rec, what: string, key: number, fade: number, now: number, span: number)
	r.playing = what
	r.playKey = key
	r.playStart = now
	r.playSpan = span
	r.stomped = false
	PoseSolver.settle(r.pose)
	PoseSolver.copy(r.pose, r.from)
	r.fadeTime = if r.first then 0 else fade
	r.fade = r.fadeTime
end

-- Standing, walking and running, with whatever the arms are doing. Writes into `out`.
local function locomotion(r: Rec, now: number, dt: number, out: Pose)
	local k = r.dims.k
	local model = r.model
	local speed: number = math.sqrt(r.vx * r.vx + r.vz * r.vz) / k
	local turning = math.min(3, math.abs(r.yawRate) * 0.55)
	if turning < 0.6 or r.moving > 0.8 then
		turning = 0
	end
	local pace = math.max(speed, turning)
	local reach = if pace > 0.01 then math.clamp(speed / pace, 0, 1) else 0
	r.moving = approach(r.moving, smooth(0.5, 2.6, pace), 12, dt)

	local blocking = model:GetAttribute("Blocking") == true
	r.block = approach(r.block, if blocking then 1 else 0, 20, dt)
	local alert = r.heat > 0 or blocking
	r.guard = approach(r.guard, if alert then 1 else 0, if alert then 9 else 3, dt)

	local get = Clips.get
	local idle = get("Idle", r.rig, r.weapon) :: Clips.Clip
	local ready = get("CombatIdle", r.rig, r.weapon) :: Clips.Clip
	local shield = get("Block", r.rig, r.weapon) :: Clips.Clip
	Clips.sample(idle, now / idle.seconds + r.seed, out)
	if r.guard > 0.01 then
		Clips.sample(ready, now / ready.seconds + r.seed, scratchA)
		PoseSolver.blend(out, scratchA, r.guard)
	end
	if r.block > 0.01 then
		Clips.sample(shield, now / shield.seconds, scratchA)
		PoseSolver.blend(out, scratchA, r.block)
	end
	if r.moving < 0.01 then
		r.stride = 0.12 -- next time start with a foot already passing
		return
	end

	local walk = get("Walk", r.rig, r.weapon) :: Clips.Clip
	local jog = get("Jog", r.rig, r.weapon) or walk
	local run = get("Run", r.rig, r.weapon) or jog
	local quick = speed > 10.5
	local slow: Clips.Clip = if quick then jog else walk
	local fast: Clips.Clip = if quick then run else jog
	local mix: number = if quick then smooth(11, 17, speed) else smooth(4.5, 9.5, speed)
	local guardWalk = get("BlockWalk", r.rig, r.weapon) or walk
	local length = slow.stride + (fast.stride - slow.stride) * mix
	length += (guardWalk.stride - length) * r.block
	-- Shorter steps when barely moving, so slow walking is not slow motion.
	local short = math.clamp(0.45 + speed / 7, 0.45, 1)
	if reach < 0.99 or short < 1 then
		length *= short
		reach *= short
	end

	local before = r.stride
	r.stride = (before + pace * dt / length) % 1
	if r.moving > 0.45 then
		if r.stride < before then
			step(model, "Right")
		elseif before < 0.5 and r.stride >= 0.5 then
			step(model, "Left")
		end
	end

	Clips.sample(slow, r.stride, scratchA)
	if mix > 0.01 then
		Clips.sample(fast, r.stride, scratchB)
		PoseSolver.blend(scratchA, scratchB, mix)
	end
	if r.guard > 0.01 and speed < 14 then -- weapon stays up while circling
		Clips.sample(ready, now / ready.seconds, scratchB)
		PoseSolver.blend(scratchA, scratchB, r.guard * 0.75 * (1 - smooth(10, 14, speed)), armsMask)
	end
	if r.block > 0.01 then
		Clips.sample(guardWalk, r.stride, scratchB)
		PoseSolver.blend(scratchA, scratchB, r.block)
	end
	-- Follow the real direction of travel, eased so a change of mind does not snap the hips.
	if speed > 0.4 then
		local len = speed * k
		r.dirX = approach(r.dirX, r.vx / len, 14, dt)
		r.dirZ = approach(r.dirZ, r.vz / len, 14, dt)
	end
	local len = math.sqrt(r.dirX * r.dirX + r.dirZ * r.dirZ)
	if len > 0.05 then
		PoseSolver.steer(scratchA, r.dirX / len, r.dirZ / len, reach)
	end
	PoseSolver.blend(out, scratchA, r.moving)
end

-- Fills scratchC with this frame's goal. Returns clip name and phase.
local function choose(r: Rec, now: number, dt: number, isLocal: boolean): (string, number)
	local model = r.model
	local goal = scratchC

	if r.actor then
		local want = textOf(model, "ActorPose")
		local clip = Clips.get(if want ~= "" then want else "Stand", r.rig, r.weapon) or Clips.get("Stand", r.rig, r.weapon) :: Clips.Clip
		-- Talk and Listen blend into each other below; they count as one.
		local what = if want == "Talk" or want == "Listen" then "Talking" else clip.name
		if r.playing ~= what then
			begin(r, what, 0, FADES.Actor, now, clip.seconds)
		end
		local speed = math.sqrt(r.vx * r.vx + r.vz * r.vz)
		if want == "Stand" and speed > 0.5 or want == "Walk" then
			locomotion(r, now, dt, goal)
			return "Walk", 0
		end
		if want == "Talk" or want == "Listen" then
			-- One way of standing, and the same with words in it. `Speaking` says which; Talk without it talks.
			local speaking = model:GetAttribute("Speaking")
			local says = if type(speaking) == "boolean" then speaking else want == "Talk"
			r.speak = approach(r.speak, if says then 1 else 0, 5, dt)
			local listen = Clips.get("Listen", r.rig, r.weapon) :: Clips.Clip
			local talk = Clips.get("Talk", r.rig, r.weapon) :: Clips.Clip
			Clips.sample(listen, now / listen.seconds + r.seed, goal)
			if r.speak > 0.01 then
				Clips.sample(talk, now / talk.seconds + r.seed, scratchA)
				PoseSolver.blend(goal, scratchA, r.speak)
				-- The beat of the words, never quite even.
				local beat = math.sin(now * 5.3 + r.seed) * math.sin(now * 1.9 + r.seed * 3)
				goal[10] += beat * 2.4 * r.speak
				goal[12] += math.sin(now * 2.3 + r.seed) * 1.3 * r.speak
			end
			return want, 0
		end
		-- Rowers pull together; everyone else keeps their own time.
		local t = now / clip.seconds + (if want == "Row" then 0 else r.seed)
		Clips.sample(clip, if clip.kind == "loop" then t else (now - r.playStart) / clip.seconds, goal)
		return want, t % 1
	end

	local state = textOf(model, "State")
	local moveId, start, speed, elapsed = "", 0, 1, 0
	if isLocal and predicted then
		local p = predicted
		local m = Moves[p.id]
		local serverStart = numberOf(model, "MoveStart", 0)
		if textOf(model, "MoveId") == p.id and serverStart ~= p.server then
			spent = serverStart -- the server's word for the move we already show
		end
		elapsed = (now - p.start) * p.speed
		if state == "Stagger" or state == "Broken" or state == "Dead" or elapsed > m.windup + m.active + m.recover then
			predicted = nil
		else
			moveId, start, speed = p.id, p.start, p.speed
		end
	end
	if moveId == "" and TIMED[state] then
		local id, serverStart = textOf(model, "MoveId"), numberOf(model, "MoveStart", 0)
		if Moves[id] and not (isLocal and serverStart == spent) then
			moveId, start = id, serverStart
			speed = math.max(0.05, numberOf(model, "MoveSpeed", 1))
			elapsed = (Workspace:GetServerTimeNow() - serverStart) * speed
		end
	end

	local move = Moves[moveId]
	local moveClip = if move then Clips.get(move.clip, r.rig, r.weapon) else nil
	if move and moveClip and elapsed < move.windup + move.active + move.recover + 0.25 then
		r.heat = 5
		if r.playing ~= moveId or r.playKey ~= start then
			local fade = FADES[moveId] or FADES.Attack
			begin(r, moveId, start, math.min(fade, math.max(0.04, move.windup / speed * 0.45)), now, 1)
			r.rollX, r.rollZ = r.dirX, r.dirZ
		end
		local phase = Clips.phase(math.max(0, elapsed), move.windup, move.active, move.recover)
		Clips.sample(moveClip, phase, goal)
		if moveId == "Dodge" and phase < 1.3 then
			local v = math.sqrt(r.vx * r.vx + r.vz * r.vz)
			if v > 5 then
				r.rollX, r.rollZ = r.vx / v, r.vz / v
			end
		elseif moveId == "Drink" or moveId == "Parry" then
			-- Legs keep walking under a drink or a parry.
			locomotion(r, now, dt, scratchD)
			PoseSolver.blend(goal, scratchD, r.moving, PoseSolver.LowerMask)
		elseif move.lunge >= 3 and not r.stomped and phase >= 1.45 then
			r.stomped = true
			step(model, if moveId == "Light3" then "Right" else "Left")
		end
		return moveId, phase
	end

	if state == "Stagger" or state == "Broken" or state == "Dead" then
		local clip = Clips.get(state, r.rig, r.weapon) :: Clips.Clip
		local ends = numberOf(model, "StateEnds", 0)
		local which = if state == "Dead" then 0 else ends
		if r.playing ~= state or r.playKey ~= which then
			local span = clip.seconds
			if state ~= "Dead" then
				local left = ends - Workspace:GetServerTimeNow()
				span = if left > 0.15 and left < 10 then left else clip.seconds
			end
			local wasFirst = r.first
			begin(r, state, which, FADES[state], now, span)
			if wasFirst then
				r.playStart = now - span -- already lying there when we came
			end
			r.heat = 5
		end
		local t = math.min(1, (now - r.playStart) / r.playSpan)
		Clips.sample(clip, t, goal)
		return state, t
	end

	if state == "Yield" then
		local down = Clips.get("Yield", r.rig, r.weapon) :: Clips.Clip
		if r.playing ~= "Yield" then
			local wasFirst = r.first
			begin(r, "Yield", 0, FADES.Yield, now, down.seconds)
			if wasFirst then
				r.playStart = now - down.seconds -- already kneeling when we came
			end
		end
		r.heat = 0
		local gone = now - r.playStart
		if gone < down.seconds then
			Clips.sample(down, gone / down.seconds, goal)
		else
			local after = Clips.get("Yielded", r.rig, r.weapon) :: Clips.Clip
			Clips.sample(after, (gone - down.seconds) / after.seconds, goal)
		end
		return "Yield", math.min(1, gone / down.seconds)
	end

	if state == "Rest" then
		local clip = Clips.get("Rest", r.rig, r.weapon) :: Clips.Clip
		if r.playing ~= "Rest" then
			begin(r, "Rest", 0, FADES.Rest, now, 1)
		end
		r.heat = 0
		Clips.sample(clip, now / clip.seconds, goal)
		return "Rest", 0
	end

	if r.playing ~= "Move" then
		begin(r, "Move", 0, FADES.Move, now, 1)
	end
	locomotion(r, now, dt, goal)
	return "Move", 0
end

------------------------------------------------------------------ on top of the clip
local function nearestLiving(r: Rec, range: number): Rec?
	local best: Rec? = nil
	local at = r.root.Position
	for _, o in order do
		if o.living and o ~= r then
			local d = (o.root.Position - at).Magnitude
			if d < range then
				best, range = o, d
			end
		end
	end
	return best
end

-- Whom an actor speaks to: the nearest other person in front, played or real.
local function partner(r: Rec): Rec?
	local best: Rec? = nil
	local range = 14
	for _, o in order do
		if o ~= r and (o.actor or o.living) then
			local to = r.root.CFrame:PointToObjectSpace(o.root.Position)
			if to.Magnitude < range and to.Z < 0 then
				best, range = o, to.Magnitude
			end
		end
	end
	return best
end

-- Eyes on whoever matters. The neck takes what the chest leaves over, up to what a neck can do.
local function look(r: Rec, p: Pose, clip: string, phase: number, target: BasePart?, dt: number)
	local want = 0
	local yaw, pitch = 0, 0
	if target and clip ~= "Dead" and clip ~= "Stagger" and clip ~= "Broken" and clip ~= "Dodge" and clip ~= "Drink" and clip ~= "BossGrief" and clip ~= "Yield" and clip ~= "CanvasEmbers" then
		local to = r.root.CFrame:PointToObjectSpace(target.Position)
		local eye = 1.95 * r.dims.k
		local flat = math.sqrt(to.X * to.X + to.Z * to.Z)
		if flat > 1.5 * r.dims.k then
			yaw = math.deg(math.atan2(-to.X, -to.Z))
			pitch = math.deg(math.atan2(to.Y + 1.6 - eye, flat))
			if r.rig == "Canvas" then
				yaw += if yaw > 0 then -48 else 48 -- no eyes: he turns an ear
			end
			want = if math.abs(yaw) > 115 then 0 elseif phase > 1 and phase <= 2 then 0.35 else 0.8
		end
	end
	r.lookWeight = approach(r.lookWeight, want, 6, dt)
	if want > 0 then
		r.lookYaw = approach(r.lookYaw, yaw, 9, dt)
		r.lookPitch = approach(r.lookPitch, pitch, 9, dt)
	end
	local w = r.lookWeight
	if w > 0.01 and r.actor then
		-- In talk the head keeps its own small motion and is only turned towards the other.
		p[10] += math.clamp(r.lookPitch, -20, 20) * w * 0.7
		p[11] += math.clamp(r.lookYaw - p[2] - p[8], -50, 50) * w * 0.8
	elseif w > 0.01 then
		local neckYaw = math.clamp(r.lookYaw - p[2] - p[8], -72, 72)
		local neckPitch = math.clamp(r.lookPitch - p[1] - p[7], -30, 44)
		p[10] += (neckPitch - p[10]) * w * 0.8
		p[11] += (neckYaw - p[11]) * w
	end
end

local function additives(r: Rec, p: Pose, clip: string, now: number, dt: number)
	-- Breath: slow at rest, hard when winded. The drowned barely remember how.
	if clip ~= "Dead" and clip ~= "LieDown" then
		local most = numberOf(r.model, "MaxStamina", 0)
		local tired = if most > 0 then 1 - math.clamp(numberOf(r.model, "Stamina", most) / most, 0, 1) else 0
		local dead = DROWNED[r.rig] == true and not r.living
		if clip == "Yield" then
			tired = 0.75
		end
		local depth = if dead then 0.35 else 0.8 + tired * 2.2
		local b = math.sin(now * (if dead then 0.9 else 1.7 + tired * 3.6) + r.seed) * depth
		p[7] += b
		p[10] -= b * 0.7
		p[13] += b * 0.6
		p[15] += b * 0.5
		p[21] += b * 0.6
		p[23] -= b * 0.5
	end
	for i = #r.hits, 1, -1 do
		local h = r.hits[i]
		h.time += dt / h.clip.seconds
		if h.time >= 1 then
			table.remove(r.hits, i)
		else
			Clips.sample(h.clip, h.time, scratchB)
			for c = 1, 28 do
				p[c] += scratchB[c] * h.strength
			end
		end
	end
end

local function cloth(r: Rec, p: Pose, now: number, dt: number)
	if not r.motors.Cloak1 then
		return
	end
	local k = r.dims.k
	local ahead = math.max(-2, -r.vz / k)
	local gust = math.sin(now * 1.3 + r.seed) * 2.5 + math.sin(now * 3.1 + r.seed * 2) * 1.4
	local goal = 5 + math.min(46, ahead * 2.3) + gust * (1 + ahead * 0.12)
	local side = math.clamp(-r.vx / k * 1.6 - r.yawRate * 5, -28, 28) + gust * 0.4
	-- A spring with a little overshoot, in small steps so a slow frame can not blow it up.
	local left = math.min(dt, 0.12)
	while left > 0 do
		local h = math.min(left, 1 / 60)
		left -= h
		r.blowSpeed += ((goal - r.blow) * 70 - r.blowSpeed * 10) * h
		r.blow += r.blowSpeed * h
		r.swaySpeed += ((side - r.sway) * 60 - r.swaySpeed * 8) * h
		r.sway += r.swaySpeed * h
	end
	PoseSolver.cloak(p, r.out, math.clamp(r.blow, -4, 62), r.sway)
end

------------------------------------------------------------------ one figure, one frame
local function pose(r: Rec, dt: number, now: number, isLocal: boolean)
	local root = r.root
	if r.stale then
		r.stale = false
		local humanoid = r.model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			r.dims = measure(r.model, r.motors, root, humanoid)
		end
		findWeapon(r)
		local weapon = textOf(r.model, "Weapon")
		if weapon ~= "" then
			r.weapon = weapon
		end
	end

	-- How the body really moved. Works the same for walking, pushing, replication and tweens.
	local frame = root.CFrame
	local delta = frame.Position - r.lastAt
	r.lastAt = frame.Position
	local _, yaw = frame:ToOrientation()
	local turned = (yaw - r.lastYaw + math.pi) % (2 * math.pi) - math.pi
	r.lastYaw = yaw
	if dt > 0 and delta.Magnitude < math.max(12, 120 * dt) then
		local v = frame:VectorToObjectSpace(delta) / dt
		r.vx = approach(r.vx, v.X, 16, dt)
		r.vz = approach(r.vz, v.Z, 16, dt)
		r.yawRate = approach(r.yawRate, turned / dt, 10, dt)
	end
	r.heat = math.max(0, r.heat - dt)

	-- Who to watch. An enemy near the living is on guard, and so is anyone with a lock.
	local target: BasePart? = nil
	r.living = textOf(r.model, "Team") == "Living"
	if isLocal then
		local t = lockTarget()
		local part = t and t:FindFirstChild("HumanoidRootPart")
		if part and part:IsA("BasePart") then
			target = part
			r.heat = math.max(r.heat, 1.5)
		end
	elseif not r.living and not r.actor then
		local near = nearestLiving(r, 42)
		if near and textOf(near.model, "State") ~= "Dead" then
			target = near.root
			r.heat = math.max(r.heat, 1)
		end
	elseif r.actor and (textOf(r.model, "ActorPose") == "Talk" or textOf(r.model, "ActorPose") == "Listen") then
		local other = partner(r)
		target = if other then other.root else nil
	end

	local clip, phase = choose(r, now, dt, isLocal)
	r.first = false
	if r.fade > 0 then
		r.fade = math.max(0, r.fade - dt)
		local u = 1 - r.fade / r.fadeTime
		PoseSolver.copy(r.from, r.pose)
		PoseSolver.blend(r.pose, scratchC, u * u * (3 - 2 * u))
	else
		PoseSolver.copy(scratchC, r.pose)
	end

	PoseSolver.copy(r.pose, shown)
	look(r, shown, clip, phase, target, dt)
	additives(r, shown, clip, now, dt)
	PoseSolver.solve(shown, r.dims, r.out, r.rollX, r.rollZ)
	cloth(r, shown, now, dt)
	for _, name in r.names do
		local cf = r.out[name]
		if cf then
			r.motors[name].Transform = cf
		end
	end
	local grip, laid = r.grip, shown[45] > 0.001
	if grip and (laid or r.laid) then
		grip.Transform = r.out.WeaponGrip
	end
	r.laid = laid
	local chain = r.chain
	if chain then
		PoseSolver.chain(chain, frame * PoseSolver.grip(r.out, r.dims), frame.Position, frame.Position.Y + r.dims.ground, math.clamp(shown[44], 0, 1), dt, r.out)
		for name, j in r.chainMotors do
			j.Transform = r.out[name]
		end
	end
	r.props.step(clip, phase, root, r.dims.k)
end

local function update(dt: number)
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame else CFrame.identity
	local character = Players.LocalPlayer.Character
	for i = #order, 1, -1 do
		local r = order[i]
		if r.root.Parent ~= r.model or not r.model:IsDescendantOf(Workspace) then
			drop(r.model)
			continue
		end
		local isLocal = r.model == character
		r.wait += dt
		r.skip -= 1
		if r.skip > 0 then
			continue
		end
		if not isLocal and not r.actor then
			local to = r.root.Position - eye.Position
			local d = to.Magnitude
			local every = if d < 70 then 1 elseif d < 120 then 2 elseif d < 200 then 4 else 10
			if d > 14 and to:Dot(eye.LookVector) < 0 then
				every = math.max(every, 4) -- behind the camera
			end
			r.skip = every
		end
		local span = r.wait
		r.wait = 0
		pose(r, span, now, isLocal)
	end
end

------------------------------------------------------------------ public
-- Shows a move at once on the local body, before the server has answered.
function CharacterAnimator.playLocal(moveId: string, speed: number)
	if not Moves[moveId] then
		return
	end
	local model = Players.LocalPlayer.Character
	predicted = {
		id = moveId, start = os.clock(), speed = math.max(0.05, speed),
		server = if model then numberOf(model, "MoveStart", 0) else nil,
	}
end

function CharacterAnimator.cancelLocal()
	predicted = nil
end

-- A blow that does not stop them. 1 is an ordinary hit; works on top of any pose.
function CharacterAnimator.flinch(model: Model, strength: number)
	local r = recs[model]
	if not r or #r.hits > 3 then
		return
	end
	local name = if model:GetAttribute("Blocking") == true then "BlockHit" else "Flinch"
	local clip = Clips.get(name, r.rig, r.weapon)
	if clip then
		table.insert(r.hits, { clip = clip, time = 0, strength = math.clamp(strength, 0, 2) })
	end
	r.heat = 5
end

local started = false
function CharacterAnimator.start()
	if started then
		return
	end
	started = true
	for tag, actor in { Combatant = false, Actor = true } :: { [string]: boolean } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(inst)
			adopt(inst, actor)
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst)
			if inst:IsA("Model") then
				drop(inst)
			end
		end)
		for _, inst in CollectionService:GetTagged(tag) do
			adopt(inst, actor)
		end
	end
	-- Transform written here is used for this frame's physics step and picture.
	RunService.PreSimulation:Connect(update)
	local ok, controller = pcall(function()
		return require(script.Parent.PlayController)
	end)
	if ok then
		lockTarget = controller.getLockTarget
	else
		warn("[Saltgrave] CharacterAnimator: no lock-on to look at")
	end
end

return CharacterAnimator
