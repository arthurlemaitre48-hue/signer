--!strict
-- The only owner of combat state. Everything a fighter does passes through here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Saltgrave.Config)
local Moves = require(ReplicatedStorage.Saltgrave.Moves)
local Net = require(ReplicatedStorage.Saltgrave.Net)
local Rules = require(ReplicatedStorage.Saltgrave.Rules)
local Types = require(ReplicatedStorage.Saltgrave.Types)
local CombatRules = require(script.Parent.CombatRules)
local WorldMap = require(script.Parent.WorldMap)

local Combat = {}

export type Fighter = {
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	player: Player?,
	team: string,
	kind: string,
	title: string,
	boss: boolean,
	yields: boolean, -- at 0 HP: State Yield instead of Dead
	alive: boolean, -- false once dead or yielded: out of the fight for good

	hp: number,
	maxHp: number,
	stamina: number,
	maxStamina: number,
	poise: number,
	maxPoise: number,
	power: number,
	reach: number,
	weaponSpeed: number,
	stats: Types.Stats?,
	drinks: number,
	maxDrinks: number,

	state: Types.State,
	stateStart: number,
	stateEnds: number, -- Stagger and Broken only
	open: boolean, -- the next hit is a riposte
	moveId: string,
	move: Types.Move?,
	moveSpeed: number,
	touched: { [Model]: boolean },
	effectDone: boolean, -- the hit window was sampled, or the drink went down
	queued: { kind: string, seq: number }?,
	chain: number,
	chainEnded: number,
	wantBlock: boolean,
	wantRun: boolean,
	winded: boolean,

	lastSpend: number,
	lastPoiseHit: number,
	lastHurt: number,
	lastHurtBy: Fighter?,
	nextPublish: number,

	killed: (cause: string) -> (), -- must not yield
}

type Pending = { attacker: Fighter, victim: Fighter, move: Types.Move, power: number, at: number }

local fighters: { [Model]: Fighter } = {}
local pending: { Pending } = {}

local PLAYER_MOVES: { [string]: boolean } = { Light = true, Heavy = true, Dodge = true, Parry = true, Drink = true }
local WINDED_UNTIL = 20 -- stamina needed before running again after running dry

function Combat.now(): number
	return workspace:GetServerTimeNow()
end

function Combat.all(): { [Model]: Fighter }
	return fighters
end

local function set(f: Fighter, name: string, value: any)
	f.model:SetAttribute(name, value)
end

local function applyWalkSpeed(f: Fighter)
	if not f.player then
		return
	end
	local s = f.state
	local speed: number? = nil
	if s == "Idle" then
		speed = if f.wantRun and not f.winded then Config.RunSpeed else Config.WalkSpeed
	elseif s == "Block" then
		speed = Config.BlockWalkSpeed
	elseif s == "Drink" then
		speed = Config.BlockWalkSpeed
	elseif s ~= "Attack" and s ~= "Dodge" and s ~= "Parry" then
		speed = 0
	end
	-- Attack, dodge and parry travel belongs to the local client.
	if speed then
		f.humanoid.WalkSpeed = speed
	end
end

local function publish(f: Fighter)
	set(f, "HP", f.hp)
	set(f, "MaxHP", f.maxHp)
	set(f, "Stamina", math.floor(f.stamina * 10 + 0.5) / 10)
	set(f, "MaxStamina", f.maxStamina)
	set(f, "Poise", math.floor(f.poise * 10 + 0.5) / 10)
	set(f, "MaxPoise", f.maxPoise)
	if f.player then
		set(f, "Drinks", f.drinks)
		set(f, "MaxDrinks", f.maxDrinks)
	end
end
Combat.publish = publish

local function setState(f: Fighter, state: Types.State, seconds: number?)
	local now = Combat.now()
	if f.state == "Attack" and f.chain > 0 then
		f.chainEnded = now
	end
	f.state = state
	f.stateStart = now
	f.stateEnds = if seconds then now + seconds else 0
	f.open = false
	if state ~= "Attack" and state ~= "Dodge" and state ~= "Parry" and state ~= "Drink" then
		f.move = nil
		f.moveId = ""
		set(f, "MoveId", "")
	end
	set(f, "StateEnds", f.stateEnds)
	set(f, "Blocking", state == "Block")
	set(f, "State", state)
	if state ~= "Idle" then
		set(f, "Running", false)
	end
	applyWalkSpeed(f)
end

local function reject(f: Fighter, seq: number)
	if f.player then
		Net.event("Reject"):FireClient(f.player, seq)
	end
end

local function dropQueue(f: Fighter)
	local q = f.queued
	if q then
		f.queued = nil
		reject(f, q.seq)
	end
end

local function beginMove(f: Fighter, moveId: string, state: Types.State, speed: number)
	local move = Moves[moveId]
	assert(move, moveId)
	f.move = move
	f.moveId = moveId
	f.moveSpeed = speed
	f.touched = {}
	f.effectDone = false
	if move.stamina > 0 and f.player then
		f.stamina = CombatRules.pay(f.stamina, move.stamina)
		f.lastSpend = Combat.now()
		publish(f)
	end
	set(f, "MoveId", moveId)
	set(f, "MoveSpeed", speed)
	set(f, "MoveStart", Combat.now())
	setState(f, state)
end

-- Free to act and paid for: do it.
local function startPlayerMove(f: Fighter, kind: string)
	if kind == "Light" then
		f.chain = CombatRules.nextLight(f.chain, Combat.now() - f.chainEnded)
		beginMove(f, `Light{f.chain}`, "Attack", f.weaponSpeed)
		return
	end
	f.chain = 0
	if kind == "Heavy" then
		beginMove(f, "Heavy", "Attack", f.weaponSpeed)
	elseif kind == "Dodge" then
		beginMove(f, "Dodge", "Dodge", 1)
	elseif kind == "Parry" then
		beginMove(f, "Parry", "Parry", 1)
	else
		beginMove(f, "Drink", "Drink", 1)
	end
end

local function remaining(f: Fighter): number
	local now = Combat.now()
	if f.move then
		return CombatRules.duration(f.move, f.moveSpeed) - (now - f.stateStart)
	end
	return f.stateEnds - now
end

local function settleIdle(f: Fighter)
	setState(f, "Idle")
	local q = f.queued
	if q then
		f.queued = nil
		local needsStamina = q.kind ~= "Drink"
		if (needsStamina and f.stamina <= 0) or (q.kind == "Drink" and f.drinks <= 0) then
			reject(f, q.seq)
		else
			startPlayerMove(f, q.kind)
			return
		end
	end
	if f.wantBlock and (f.stamina > 0 or f.maxStamina <= 0) then
		setState(f, "Block")
	end
end

-- A checked request from a player.
function Combat.request(f: Fighter, kind: string, seq: number)
	if not f.alive then
		reject(f, seq)
		return
	end
	if kind == "BlockOn" then
		f.wantBlock = true
		if f.state == "Idle" and f.stamina > 0 then
			setState(f, "Block")
		end
	elseif kind == "BlockOff" then
		f.wantBlock = false
		if f.state == "Block" then
			setState(f, "Idle")
		end
	elseif kind == "RunOn" or kind == "RunOff" then
		f.wantRun = kind == "RunOn"
		applyWalkSpeed(f)
	elseif PLAYER_MOVES[kind] then
		if kind == "Drink" and f.drinks <= 0 then
			reject(f, seq)
			return
		end
		local answer = CombatRules.answer(f.state, remaining(f), f.stamina, kind ~= "Drink")
		if answer == "Start" then
			startPlayerMove(f, kind)
		elseif answer == "Queue" then
			dropQueue(f)
			f.queued = { kind = kind, seq = seq }
		else
			reject(f, seq)
		end
	else
		reject(f, seq)
	end
end

-- For the dead. force lets a combo cut the recovery of the move before it.
function Combat.startMove(f: Fighter, moveId: string, speed: number, force: boolean?): boolean
	if not f.alive then
		return false
	end
	if f.state ~= "Idle" and f.state ~= "Block" and not (force and f.state == "Attack") then
		return false
	end
	beginMove(f, moveId, "Attack", speed)
	return true
end

function Combat.setBlock(f: Fighter, on: boolean)
	f.wantBlock = on
	if on and f.state == "Idle" and f.stamina > 0 then
		setState(f, "Block")
	elseif not on and f.state == "Block" then
		setState(f, "Idle")
	end
end

-- Rest, Scene and back to Idle. Ignored once dead.
function Combat.setMode(f: Fighter, state: "Idle" | "Rest" | "Scene")
	if f.alive then
		dropQueue(f)
		f.wantBlock = false
		f.wantRun = false
		setState(f, state)
	end
end

function Combat.restore(f: Fighter)
	if f.alive then
		f.hp, f.stamina, f.poise, f.drinks = f.maxHp, f.maxStamina, f.maxPoise, f.maxDrinks
		f.winded = false
		publish(f)
	end
end

function Combat.applyStats(f: Fighter, c: Types.Character)
	local weapon = Config.Weapons[c.weapon]
	f.stats = c.stats
	f.maxHp = Rules.maxHealth(c.stats)
	f.maxStamina = Rules.maxStamina(c.stats)
	f.maxPoise = Rules.maxPoise(c.stats)
	f.power = Rules.power(c.stats, c.weapon, c.weapons[c.weapon] or 0)
	f.reach = weapon.reach
	f.weaponSpeed = weapon.speed
	f.maxDrinks = c.drinks
	f.hp = math.min(f.hp, f.maxHp)
	f.stamina = math.min(f.stamina, f.maxStamina)
	f.poise = math.min(f.poise, f.maxPoise)
	publish(f)
end

function Combat.kill(f: Fighter, cause: string)
	if not f.alive then
		return
	end
	f.alive = false
	f.hp = 0
	f.wantBlock = false
	dropQueue(f)
	setState(f, if f.yields then "Yield" else "Dead")
	publish(f)
	f.killed(cause)
end

export type Setup = {
	model: Model, root: BasePart, humanoid: Humanoid, player: Player?,
	team: string, kind: string, title: string, boss: boolean,
	hp: number, stamina: number, poise: number, power: number,
	killed: (cause: string) -> (),
	yields: boolean?,
}

function Combat.add(s: Setup): Fighter
	local f: Fighter = {
		model = s.model, root = s.root, humanoid = s.humanoid, player = s.player,
		team = s.team, kind = s.kind, title = s.title, boss = s.boss, yields = s.yields == true, alive = true,
		hp = s.hp, maxHp = s.hp, stamina = s.stamina, maxStamina = s.stamina,
		poise = s.poise, maxPoise = s.poise, power = s.power, reach = 0, weaponSpeed = 1,
		stats = nil, drinks = 0, maxDrinks = 0,
		state = "Idle", stateStart = 0, stateEnds = 0, open = false,
		moveId = "", move = nil, moveSpeed = 1, touched = {}, effectDone = false,
		queued = nil, chain = 0, chainEnded = 0,
		wantBlock = false, wantRun = false, winded = false,
		lastSpend = 0, lastPoiseHit = 0, lastHurt = 0, lastHurtBy = nil, nextPublish = 0,
		killed = s.killed,
	}
	set(f, "Team", s.team)
	set(f, "Title", s.title)
	set(f, "IsBoss", s.boss)
	set(f, "MoveSpeed", 1)
	set(f, "MoveStart", 0)
	fighters[s.model] = f
	setState(f, "Idle")
	publish(f)
	return f
end

function Combat.remove(f: Fighter)
	f.alive = false
	fighters[f.model] = nil
	for i = #pending, 1, -1 do
		if pending[i].attacker == f or pending[i].victim == f then
			table.remove(pending, i)
		end
	end
end

local function settleHit(p: Pending)
	local a, v = p.attacker, p.victim
	if not a.alive or not v.alive then
		return
	end
	local now = Combat.now()
	local from, to = a.root.Position, v.root.Position
	local dx, dz = from.X - to.X, from.Z - to.Z
	local look = v.root.CFrame.LookVector
	local outcome = CombatRules.resolve(p.power, p.move, {
		state = v.state,
		elapsed = now - v.stateStart,
		front = CombatRules.inFront(look.X, look.Z, dx, dz, Config.BlockAngle),
		open = v.open,
		hp = v.hp,
		stamina = v.stamina,
		poise = v.poise,
		maxPoise = v.maxPoise,
		stats = v.stats,
		yields = v.yields,
	})
	if not outcome then
		return
	end

	if outcome.poise ~= v.poise then
		v.lastPoiseHit = now
	end
	if outcome.stamina ~= v.stamina then
		v.lastSpend = now
	end
	if outcome.damage > 0 then
		v.lastHurt = now
		v.lastHurtBy = a
	end
	v.hp, v.stamina, v.poise = outcome.hp, outcome.stamina, outcome.poise
	publish(v)

	local flat = Vector3.new(dx, 0, dz)
	local toward = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zero
	local info: Types.HitInfo = {
		attacker = a.model,
		victim = v.model,
		result = outcome.result,
		damage = outcome.damage,
		position = to + toward * 1.2 + Vector3.new(0, 1, 0),
		heavy = CombatRules.isHeavy(p.move, outcome.result),
	}
	Net.event("Hit"):FireAllClients(info)

	if outcome.attackerBroken then
		a.wantBlock = false
		dropQueue(a)
		setState(a, "Broken", Config.ParryStagger)
		a.open = true
	end
	if outcome.victimState == "Dead" or outcome.victimState == "Yield" then
		Combat.kill(v, if not a.player and not a.boss then `a {a.title}` else a.title)
	elseif outcome.victimState then
		dropQueue(v)
		v.chain = 0
		setState(v, outcome.victimState, outcome.victimSeconds)
		-- A broken guard opens the dead to a riposte. The living only lose their footing.
		v.open = outcome.victimState == "Broken" and v.player == nil
	end
end

local function hitDelay(v: Fighter): number
	local player = v.player
	if not player then
		return 0
	end
	-- Judge the blow when the player's answer to it could have arrived.
	return math.clamp(player:GetNetworkPing() * 2, 0, CombatRules.MaxHitDelay)
end

local function sampleHits(f: Fighter, move: Types.Move, now: number)
	if move.damage <= 0 then
		return
	end
	local cf = f.root.CFrame
	local origin, look = cf.Position, cf.LookVector
	local range = move.range + f.reach + (if f.player then CombatRules.PlayerReach else 0)
	local arc = if move.radial then 360 else move.arc
	for model, v in fighters do
		if v.team ~= f.team and v.alive and not f.touched[model] then
			local reach = range + (if v.boss then 1.5 else 0)
			local at = v.root.Position
			if Rules.inArc(origin, look, at, reach, arc, move.height) and not WorldMap.shielded(origin, at) then
				f.touched[model] = true
				table.insert(pending, { attacker = f, victim = v, move = move, power = f.power, at = now + hitDelay(v) })
			end
		end
	end
end

local function stepMove(f: Fighter, move: Types.Move, now: number)
	local phase = CombatRules.phase(move, now - f.stateStart, f.moveSpeed)
	if phase == "Windup" then
		return
	end
	if f.state == "Drink" then
		if not f.effectDone then
			f.effectDone = true
			f.drinks = math.max(0, f.drinks - 1)
			f.hp = math.min(f.maxHp, math.floor(f.hp + f.maxHp * Config.DrinkHeal + 0.5))
			publish(f)
		end
	elseif f.state == "Attack" and (phase == "Active" or not f.effectDone) then
		-- After a long frame the window may already be over; it still counts once.
		f.effectDone = true
		sampleHits(f, move, now)
	end
	if phase == "Done" and f.move == move then
		settleIdle(f)
	end
end

local function stepResources(f: Fighter, now: number, dt: number)
	local player = f.player
	if player and f.state == "Idle" and f.wantRun and not f.winded then
		local v = f.root.AssemblyLinearVelocity
		local moving = v.X * v.X + v.Z * v.Z > 9
		set(f, "Running", moving)
		if moving then
			f.stamina = math.max(0, f.stamina - Config.RunStaminaPerSecond * dt)
			f.lastSpend = now
			if f.stamina <= 0 then
				f.winded = true
				set(f, "Running", false)
				applyWalkSpeed(f)
			end
		end
	elseif player and f.state == "Idle" then
		set(f, "Running", false)
	end
	f.stamina = CombatRules.regenStamina(f.stamina, f.maxStamina, f.state, now - f.lastSpend, dt)
	if f.winded and f.stamina >= WINDED_UNTIL then
		f.winded = false
		applyWalkSpeed(f)
	end
	if f.poise < f.maxPoise and now - f.lastPoiseHit > Config.PoiseRegenDelay then
		f.poise = f.maxPoise
	end
	if now >= f.nextPublish then
		f.nextPublish = now + 0.1
		publish(f)
	end
end

function Combat.step(dt: number)
	local now = Combat.now()
	for model, f in table.clone(fighters) do
		if f.alive and fighters[model] == f then
			local move = f.move
			if move then
				stepMove(f, move, now)
			elseif (f.state == "Stagger" or f.state == "Broken") and now >= f.stateEnds then
				settleIdle(f)
			end
			stepResources(f, now, dt)
		end
	end
	local due: { Pending } = {}
	for i = #pending, 1, -1 do
		if pending[i].at <= now then
			table.insert(due, 1, pending[i])
			table.remove(pending, i)
		end
	end
	for _, p in due do
		settleHit(p)
	end
end

return Combat
