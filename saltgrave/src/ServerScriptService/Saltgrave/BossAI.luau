--!strict
-- Hallvard, First at the Oar. He does not hate anyone. He is keeping his place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Saltgrave.Config)
local AiRules = require(script.Parent.AiRules)
local Combat = require(script.Parent.Combat)
local Spawner = require(script.Parent.Spawner)
local Steering = require(script.Parent.Steering)
local WorldMap = require(script.Parent.WorldMap)

local BossAI = {}

type Mind = {
	f: Combat.Fighter,
	mover: Steering.Mover,
	awake: boolean,
	phase: number,
	last: string,
	nextMove: number,
	lastGrief: number,
	forceGrief: boolean,
	lastPunish: number,
	watchedDrink: number,
	chained: number,
	chainRolled: boolean, -- the follow-up to the present move is decided
	strafe: number,
	strafeUntil: number,
	corpseUntil: number?,
}

local PHASE_TWO_AT = 0.55
local CORPSE_SECONDS = 12

local mind: Mind? = nil
local rng = Random.new()
local gateLook: { transparency: number }? = nil

-- Set by Session.
BossAI.onSlain = function() end

local function arena(): (Vector3, number)
	local part = WorldMap.markerPart("BossArena")
	local radius = if part then part:GetAttribute("Radius") else nil
	return if part then part.Position else WorldMap.marker("BossSpawn").Position, if type(radius) == "number" and radius > 5 then radius else 45
end

local function setGate(closed: boolean)
	local gate = WorldMap.markerPart("BossGate")
	if not gate then
		return
	end
	local kept = gateLook or { transparency = gate.Transparency }
	gateLook = kept
	gate.CanCollide = closed
	gate.Transparency = if closed then 0.45 else kept.transparency
	gate:SetAttribute("Closed", closed)
end

-- Properly inside: past the gate, so that closing it traps nobody in the wall.
function BossAI.inside(at: Vector3): boolean
	local centre, radius = arena()
	if Steering.distance(at, centre) > radius * 0.88 or math.abs(at.Y - centre.Y) > 25 then
		return false
	end
	local gate = WorldMap.markerPart("BossGate")
	if gate then
		local p = gate.CFrame:PointToObjectSpace(at)
		local half = gate.Size / 2
		if math.abs(p.X) < half.X + 3 and math.abs(p.Y) < half.Y + 3 and math.abs(p.Z) < half.Z + 3 then
			return false
		end
	end
	return true
end

-- Close enough to have taken part.
function BossAI.near(at: Vector3): boolean
	local centre, radius = arena()
	return Steering.distance(at, centre) < radius * 1.5
end

function BossAI.remove()
	local m = mind
	mind = nil
	if m then
		Spawner.despawn(m.f)
	end
	setGate(false)
end

-- Fresh, asleep, at his place. Everything about an earlier fight is gone.
function BossAI.reset()
	BossAI.remove()
	local made: Mind? = nil
	local fighter = Spawner.enemy("Hallvard", WorldMap.marker("BossSpawn"), function(_cause)
		local fallen = made
		if fallen then
			fallen.awake = false
			fallen.corpseUntil = Combat.now() + CORPSE_SECONDS
			Spawner.layDown(fallen.f)
		end
		setGate(false)
		BossAI.onSlain()
	end)
	fighter.model:SetAttribute("Phase", 1)
	made = {
		f = fighter, mover = Steering.new(fighter), awake = false, phase = 1, last = "",
		nextMove = 0, lastGrief = 0, forceGrief = false, lastPunish = 0, watchedDrink = 0,
		chained = 0, chainRolled = false, strafe = 1, strafeUntil = 0, corpseUntil = nil :: number?,
	} :: Mind
	mind = made
end

function BossAI.waiting(): boolean
	return mind ~= nil and mind.f.alive and not mind.awake
end

function BossAI.engaged(): boolean
	return mind ~= nil and mind.f.alive and mind.awake
end

function BossAI.model(): Model?
	return if mind and mind.f.alive then mind.f.model else nil
end

function BossAI.engage()
	local m = mind
	if m and m.f.alive and not m.awake then
		m.awake = true
		m.nextMove = Combat.now() + 1.2
		setGate(true)
	end
end

local function findTarget(m: Mind): Combat.Fighter?
	local centre, radius = arena()
	local best: Combat.Fighter? = nil
	local bestDistance = math.huge
	for _, t in Combat.all() do
		if t.alive and t.team == "Living" and t.state ~= "Scene" and t.state ~= "Rest" then
			local d = Steering.distance(t.root.Position, m.f.root.Position)
			if d < bestDistance and Steering.distance(t.root.Position, centre) < radius * 1.5 then
				best, bestDistance = t, d
			end
		end
	end
	return best
end

local function pace(m: Mind): number
	return if m.phase == 2 then 1.18 else 1
end

local function strike(m: Mind, move: string, force: boolean): boolean
	if not Combat.startMove(m.f, move, pace(m), force) then
		return false
	end
	m.last = move
	m.chainRolled = false
	if move == "BossGrief" then
		m.lastGrief = Combat.now()
		m.forceGrief = false
	end
	return true
end

local function stepAttack(m: Mind, t: Combat.Fighter?, dt: number)
	local f = m.f
	local at = if t then t.root.Position else nil
	local move = f.move
	if t and at and move and not m.chainRolled then
		-- A short breath into the recovery, long enough to see it coming.
		local into = (Combat.now() - f.stateStart) * f.moveSpeed - move.windup - move.active
		if into >= 0.18 then
			m.chainRolled = true
			local distance = Steering.distance(at, f.root.Position)
			local follow = AiRules.bossFollowUp(m.last, m.phase, distance, m.chained, rng:NextNumber())
			if follow and strike(m, follow, true) then
				m.chained += 1
				return
			end
		end
	end
	Steering.attackStep(m.mover, at, if m.phase == 2 then 2.6 else 2.1, dt)
	m.nextMove = Combat.now() + AiRules.bossPause(m.phase, rng:NextNumber())
end

local function step(m: Mind, dt: number)
	local now = Combat.now()
	local f = m.f
	if m.phase == 1 and f.hp <= f.maxHp * PHASE_TWO_AT then
		m.phase = 2
		m.forceGrief = true
		f.model:SetAttribute("Phase", 2)
	end
	if not m.awake then
		f.humanoid:Move(Vector3.zero)
		return
	end
	local centre, radius = arena()
	-- Pushed or fallen out of his place: back to it.
	if f.root.Position.Y < -6 or Steering.distance(f.root.Position, centre) > radius * 1.6 then
		f.root.AssemblyLinearVelocity = Vector3.zero
		f.root.CFrame = CFrame.new(WorldMap.marker("BossSpawn").Position + Vector3.new(0, f.humanoid.HipHeight + f.root.Size.Y / 2, 0))
		return
	end
	local t = findTarget(m)
	if f.state == "Attack" then
		stepAttack(m, t, dt)
		return
	end
	m.chained = 0
	if f.state == "Stagger" or f.state == "Broken" then
		Steering.stop(m.mover)
		m.nextMove = math.max(m.nextMove, now + 0.35)
		return
	end
	if not t then
		Steering.stop(m.mover)
		return
	end

	local at = t.root.Position
	local distance = Steering.distance(at, f.root.Position)
	local angle = Steering.angleTo(f, at)
	if t.state == "Drink" and t.stateStart ~= m.watchedDrink then
		m.watchedDrink = t.stateStart
		local punish = AiRules.bossPunishesDrink(distance, angle, now - m.lastPunish, rng:NextNumber())
		if punish and strike(m, punish, false) then
			m.lastPunish = now
			return
		end
	end
	if now >= m.nextMove then
		local move = AiRules.bossMove({
			distance = distance, angle = angle, phase = m.phase, last = m.last,
			sinceGrief = now - m.lastGrief, forceGrief = m.forceGrief,
		}, rng:NextNumber())
		if move and strike(m, move, false) then
			return
		end
	end

	local speed = Config.Enemies.Hallvard.speed * (if m.phase == 2 then 1.15 else 1)
	if distance > 10 then
		-- Never follow anyone out of the arena.
		local out = Steering.flat(at - centre)
		local goal = if out.Magnitude > radius * 0.92 then centre + out.Unit * radius * 0.92 + Vector3.new(0, at.Y - centre.Y, 0) else at
		if Steering.distance(goal, f.root.Position) > 2 then
			Steering.go(m.mover, goal, if distance > 26 then speed * 1.5 else speed, dt, 3.2, at)
		else
			Steering.stop(m.mover)
			Steering.face(m.mover, at, 3.2, dt)
		end
		return
	end
	if now >= m.strafeUntil then
		m.strafe = if rng:NextNumber() < 0.5 then 1 else -1
		m.strafeUntil = now + rng:NextNumber(1.2, 2.6)
	end
	local away = Steering.flat(f.root.Position - at)
	if away.Magnitude > 0.1 then
		local side = Vector3.new(-away.Unit.Z, 0, away.Unit.X) * m.strafe
		Steering.walk(m.mover, side + (if distance < 5 then away.Unit * 0.6 else Vector3.zero), speed * 0.35)
	end
	Steering.face(m.mover, at, 3.2, dt)
end

function BossAI.update(dt: number)
	local m = mind
	if not m then
		return
	end
	if m.f.alive then
		step(m, dt)
	elseif m.corpseUntil and Combat.now() >= m.corpseUntil then
		mind = nil
		Spawner.despawn(m.f)
	end
end

return BossAI
