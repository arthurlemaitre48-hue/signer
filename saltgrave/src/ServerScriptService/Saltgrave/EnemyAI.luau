--!strict
-- Rowers, shield-rowers and the living guards of the halls. At most two strike at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Saltgrave.Config)
local AiRules = require(script.Parent.AiRules)
local Bosses = require(script.Parent.Bosses)
local Combat = require(script.Parent.Combat)
local Spawner = require(script.Parent.Spawner)
local Steering = require(script.Parent.Steering)
local WorldMap = require(script.Parent.WorldMap)

local EnemyAI = {}

type Mode = "Idle" | "Hunt" | "Return"
type Mind = {
	f: Combat.Fighter,
	mover: Steering.Mover,
	kind: string,
	home: CFrame,
	mode: Mode,
	target: Combat.Fighter?,
	lastSeen: number,
	nextThink: number,
	nextAttack: number,
	backUntil: number,
	strafe: number,
	strafeUntil: number,
	blockUntil: number,
	watched: number, -- stateStart of the player's swing we already reacted to
	token: boolean,
	healed: number,
	wander: Vector3?,
	nextWander: number,
	corpseUntil: number?,
}

local MAX_ATTACKERS = 2
local CORPSE_SECONDS = 7
local TURN = 6

local minds: { Mind } = {}
local rng = Random.new()

-- Set by Session. The player is whoever struck last.
EnemyAI.onSlain = function(_kind: string, _toll: number, _by: Player?) end

local function tokensHeld(): number
	local n = 0
	for _, m in minds do
		if m.token then
			n += 1
		end
	end
	return n
end

local function spawnAt(kind: string, home: CFrame, hall: string?)
	local made: Mind? = nil
	local fighter = Spawner.enemy(kind, home, function(_cause)
		local mind = made
		if not mind then
			return
		end
		mind.token = false
		if mind.f.yields then
			Spawner.kneel(mind.f) -- and stays until the next reset
		else
			mind.corpseUntil = Combat.now() + CORPSE_SECONDS
			Spawner.layDown(mind.f)
		end
		local by = mind.f.lastHurtBy
		EnemyAI.onSlain(kind, Config.Enemies[kind].toll, if by then by.player else nil)
	end, hall)
	local now = Combat.now()
	local mind = {
		f = fighter, mover = Steering.new(fighter), kind = kind, home = fighter.root.CFrame,
		mode = "Idle", target = nil, lastSeen = 0,
		nextThink = now + rng:NextNumber(0, 0.2), nextAttack = 0, backUntil = 0,
		strafe = 1, strafeUntil = 0, blockUntil = 0, watched = 0, token = false, healed = now,
		wander = nil, nextWander = now + rng:NextNumber(3, 9), corpseUntil = nil,
	} :: Mind
	made = mind
	table.insert(minds, mind)
end

function EnemyAI.clear()
	for _, m in minds do
		Spawner.despawn(m.f)
	end
	table.clear(minds)
end

local function post(markers: { BasePart })
	for _, marker in markers do
		local kind = marker:GetAttribute("Kind")
		if type(kind) == "string" and Config.Enemies[kind] and not Bosses.List[kind] then
			local ok, err = pcall(spawnAt, kind, marker.CFrame, if Config.Enemies[kind].yields then WorldMap.hallOf(marker) else nil)
			if not ok then
				warn(`[Saltgrave] {marker.Name}: {err}`)
			end
		else
			warn(`[Saltgrave] {marker.Name} has no usable Kind`)
		end
	end
end

-- Everyone back on their feet, at their posts. halls: roads with extra guards.
function EnemyAI.reset(halls: { string }?)
	EnemyAI.clear()
	post(WorldMap.enemyMarkers(halls))
end

-- The two who come out when a shame has been carried on.
function EnemyAI.reinforce(hall: string)
	local extra: { BasePart } = {}
	for _, marker in WorldMap.enemyMarkers({ hall }) do
		if marker.Name:match("^Extra_") then
			table.insert(extra, marker)
		end
	end
	post(extra)
end

local function huntable(t: Combat.Fighter): boolean
	return t.alive and t.team == "Living" and t.state ~= "Scene" and t.state ~= "Rest"
end

local function sees(m: Mind, t: Combat.Fighter): boolean
	return not WorldMap.shielded(m.f.root.Position, t.root.Position)
end

local function look(m: Mind): Combat.Fighter?
	local here = m.f.root.Position
	local best: Combat.Fighter? = nil
	local bestDistance = math.huge
	local aggro = Config.Enemies[m.kind].aggro
	for _, t in Combat.all() do
		if huntable(t) then
			local at = t.root.Position
			local d = Steering.distance(here, at)
			if d < bestDistance and AiRules.notices(d, Steering.angleTo(m.f, at), math.abs(at.Y - here.Y), aggro) and sees(m, t) then
				best, bestDistance = t, d
			end
		end
	end
	return best
end

local function goHome(m: Mind)
	m.mode = "Return"
	m.target = nil
	m.token = false
	m.healed = Combat.now()
	m.mover.stuckCount = 0
	Combat.setBlock(m.f, false)
end

local function hunt(m: Mind, t: Combat.Fighter)
	local now = Combat.now()
	m.mode = "Hunt"
	m.target = t
	m.lastSeen = now
	m.nextAttack = math.max(m.nextAttack, now + rng:NextNumber(0.3, 0.8))
end

-- Being struck wakes them, whatever they were doing.
local function answerBlow(m: Mind)
	local by = m.f.lastHurtBy
	if m.mode ~= "Hunt" and by and huntable(by) and Combat.now() - m.f.lastHurt < 0.3 then
		if Steering.distance(by.root.Position, m.home.Position) < Config.Enemies[m.kind].leash then
			hunt(m, by)
		end
	end
end

local function thinkHunt(m: Mind, t: Combat.Fighter)
	local now = Combat.now()
	local e = Config.Enemies[m.kind]
	if not huntable(t) then
		goHome(m)
		return
	end
	if sees(m, t) then
		m.lastSeen = now
	end
	if now - m.lastSeen > 6 or Steering.distance(m.f.root.Position, m.home.Position) > e.leash then
		goHome(m)
		return
	end

	local distance = Steering.distance(m.f.root.Position, t.root.Position)
	local angle = Steering.angleTo(m.f, t.root.Position)
	if m.kind == "Shieldman" then
		-- One guess per swing. Heavies are not read, and wear the shield down.
		if t.state == "Attack" and t.stateStart ~= m.watched and distance < 12 then
			m.watched = t.stateStart
			if t.moveId:match("^Light") and angle < 60 and rng:NextNumber() < 0.55 then
				m.blockUntil = now + rng:NextNumber(0.8, 1.4)
				Combat.setBlock(m.f, true)
			end
		end
		if m.f.wantBlock and now >= m.blockUntil then
			Combat.setBlock(m.f, false)
		end
	end
	if m.f.state ~= "Idle" or now < m.nextAttack or math.abs(t.root.Position.Y - m.f.root.Position.Y) > 5 then
		return
	end
	if tokensHeld() >= MAX_ATTACKERS or not sees(m, t) then
		return
	end
	local move = AiRules.enemyMove(m.kind, distance, angle, rng:NextNumber())
	if move and Combat.startMove(m.f, move, 1) then
		m.token = true
	end
end

local function moveHunt(m: Mind, t: Combat.Fighter, dt: number)
	local now = Combat.now()
	local e = Config.Enemies[m.kind]
	local here, there = m.f.root.Position, t.root.Position
	local distance = Steering.distance(here, there)
	local away = Steering.flat(here - there)
	local unit = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
	local ready = now >= m.nextAttack and tokensHeld() < MAX_ATTACKERS

	if now < m.backUntil and distance < AiRules.ring(m.kind, false) + 1.5 then
		Steering.walk(m.mover, unit + Steering.separation(m.mover), e.speed * 0.6)
		Steering.face(m.mover, there, TURN, dt)
		return
	end
	-- Step in to strike, otherwise keep a wary ring.
	local ring = AiRules.ring(m.kind, ready)
	if distance > ring + 1.5 then
		local pace = if distance > 18 then e.speed * 1.15 else e.speed
		Steering.go(m.mover, there, if m.f.state == "Block" then e.speed * 0.5 else pace, dt, TURN, if distance < 16 then there else nil)
		return
	end
	if now >= m.strafeUntil then
		m.strafe = if rng:NextNumber() < 0.5 then 1 else -1
		m.strafeUntil = now + rng:NextNumber(1, 2.4)
	end
	local side = Vector3.new(-unit.Z, 0, unit.X) * m.strafe
	local drift = if distance < ring - 1.5 then unit * 0.8 else Vector3.zero
	if not Steering.walk(m.mover, side + drift + Steering.separation(m.mover), e.speed * 0.42) then
		m.strafeUntil = 0
	end
	Steering.face(m.mover, there, TURN, dt)
end

local function stepIdle(m: Mind, dt: number)
	local now = Combat.now()
	local goal = m.wander
	if goal then
		if Steering.distance(goal, m.f.root.Position) < 1.5 or now > m.nextWander then
			m.wander = nil
			m.nextWander = now + rng:NextNumber(4, 11)
			Steering.stop(m.mover)
		else
			Steering.go(m.mover, goal, 3, dt, 2)
		end
	elseif now >= m.nextWander then
		local a = rng:NextNumber(0, 2 * math.pi)
		m.wander = m.home.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * rng:NextNumber(1.5, 5)
		m.nextWander = now + 5
	else
		m.f.humanoid:Move(Vector3.zero)
	end
end

local function stepReturn(m: Mind, dt: number)
	local now = Combat.now()
	local f = m.f
	if now - m.healed >= 0.5 then
		m.healed = now
		f.hp = math.min(f.maxHp, f.hp + math.ceil(f.maxHp * 0.15))
	end
	if m.mover.stuckCount >= 8 then
		f.root.CFrame = m.home
		Steering.stop(m.mover)
	end
	if Steering.distance(f.root.Position, m.home.Position) < 3 then
		m.mode = "Idle"
		m.nextWander = now + 3
		Combat.restore(f)
		Steering.stop(m.mover)
		return
	end
	Steering.go(m.mover, m.home.Position, Config.Enemies[m.kind].speed * 1.2, dt, TURN)
end

local function step(m: Mind, dt: number)
	local now = Combat.now()
	local f = m.f
	if f.root.Position.Y < -6 then
		if f.yields then
			f.root.AssemblyLinearVelocity = Vector3.zero
			f.root.CFrame = m.home
			goHome(m)
		else
			Combat.kill(f, "the sea")
		end
		return
	end
	answerBlow(m)
	if f.state == "Attack" then
		local t = m.target
		Steering.attackStep(m.mover, if t and t.alive then t.root.Position else nil, 3.2, dt)
		return
	end
	if m.token then
		-- The blow is over, landed or broken off.
		m.token = false
		m.nextAttack = now + rng:NextNumber(0.9, 2.1)
		m.backUntil = if rng:NextNumber() < 0.55 then now + rng:NextNumber(0.6, 1.2) else 0
	end
	if f.state == "Stagger" or f.state == "Broken" then
		Steering.stop(m.mover)
		return
	end

	if now >= m.nextThink then
		m.nextThink = now + 0.1
		if m.mode == "Idle" then
			local t = look(m)
			if t then
				hunt(m, t)
			end
		elseif m.mode == "Hunt" and m.target then
			thinkHunt(m, m.target)
		end
		if f.state == "Attack" then
			return
		end
	end

	if m.mode == "Hunt" and m.target then
		moveHunt(m, m.target, dt)
	elseif m.mode == "Return" then
		stepReturn(m, dt)
	else
		stepIdle(m, dt)
	end
end

function EnemyAI.update(dt: number)
	for i = #minds, 1, -1 do
		local m = minds[i]
		if m.f.alive then
			step(m, dt)
		elseif m.corpseUntil and Combat.now() >= m.corpseUntil then
			table.remove(minds, i)
			Spawner.despawn(m.f)
		end
	end
end

return EnemyAI
