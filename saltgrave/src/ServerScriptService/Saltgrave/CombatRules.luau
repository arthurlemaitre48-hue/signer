--!strict
-- Pure combat decisions. Combat.luau feeds this and applies what comes back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Saltgrave.Config)
local Rules = require(ReplicatedStorage.Saltgrave.Rules)
local Types = require(ReplicatedStorage.Saltgrave.Types)

local CombatRules = {}

CombatRules.Buffer = 0.25 -- a press this close to the end of a move is kept
CombatRules.ChainReset = 0.6 -- seconds after a light before the chain starts over
CombatRules.PlayerReach = 1 -- studs of help against lag
CombatRules.MaxHitDelay = 0.12 -- longest wait for a late dodge or parry to arrive

export type Phase = "Windup" | "Active" | "Recover" | "Done"

function CombatRules.phase(move: Types.Move, elapsed: number, speed: number): Phase
	local t = elapsed * speed
	if t < move.windup then
		return "Windup"
	elseif t < move.windup + move.active then
		return "Active"
	elseif t < move.windup + move.active + move.recover then
		return "Recover"
	end
	return "Done"
end

function CombatRules.duration(move: Types.Move, speed: number): number
	return (move.windup + move.active + move.recover) / speed
end

-- chain is the last light used (0 for none), sinceEnd the seconds since it ended.
function CombatRules.nextLight(chain: number, sinceEnd: number): number
	if chain < 1 or chain >= 3 or sinceEnd > CombatRules.ChainReset then
		return 1
	end
	return chain + 1
end

export type Answer = "Start" | "Queue" | "Reject"

-- What to do with a press right now. remaining is the time left in a timed state.
function CombatRules.answer(state: Types.State, remaining: number, stamina: number, needsStamina: boolean): Answer
	if state == "Idle" or state == "Block" then
		return if needsStamina and stamina <= 0 then "Reject" else "Start"
	elseif state == "Dead" or state == "Yield" or state == "Rest" or state == "Scene" then
		return "Reject"
	end
	return if remaining <= CombatRules.Buffer then "Queue" else "Reject"
end

function CombatRules.pay(stamina: number, cost: number): number
	return math.max(0, stamina - cost)
end

function CombatRules.regenStamina(stamina: number, maximum: number, state: Types.State, sinceSpend: number, dt: number): number
	if sinceSpend < Config.StaminaRegenDelay or state == "Attack" or state == "Dodge" or state == "Parry" then
		return stamina
	end
	local rate = if state == "Block" then Config.StaminaRegenBlocking else Config.StaminaRegen
	return math.min(maximum, stamina + rate * dt)
end

-- Is the threat inside the guard? Flat angle between facing and the direction to the attacker.
function CombatRules.inFront(fx: number, fz: number, dx: number, dz: number, fullAngle: number): boolean
	local fl, dl = math.sqrt(fx * fx + fz * fz), math.sqrt(dx * dx + dz * dz)
	if fl < 1e-4 or dl < 1e-4 then
		return true
	end
	return (fx * dx + fz * dz) / (fl * dl) >= math.cos(math.rad(fullAngle / 2))
end

export type Defence = {
	state: Types.State,
	elapsed: number, -- seconds in this state
	front: boolean, -- attacker is inside BlockAngle
	open: boolean, -- parried or guard-broken by a player: the next hit is a riposte
	hp: number,
	stamina: number,
	poise: number,
	maxPoise: number,
	stats: Types.Stats?,
	yields: boolean?, -- living: beaten, they kneel instead of dying
}

export type Outcome = {
	result: Types.HitResult,
	damage: number,
	hp: number,
	stamina: number,
	poise: number,
	victimState: ("Stagger" | "Broken" | "Dead" | "Yield")?,
	victimSeconds: number,
	attackerBroken: boolean,
}

-- nil: the blow does not touch this victim at all.
function CombatRules.resolve(power: number, move: Types.Move, d: Defence): Outcome?
	if d.state == "Dead" or d.state == "Yield" or d.state == "Scene" or d.state == "Rest" or d.hp <= 0 then
		return nil
	end
	local out: Outcome = {
		result = "Hit", damage = 0, hp = d.hp, stamina = d.stamina, poise = d.poise,
		victimState = nil, victimSeconds = 0, attackerBroken = false,
	}
	if d.state == "Dodge" and d.elapsed < Config.DodgeInvulnerable then
		out.result = "Dodged"
		return out
	end
	if d.state == "Parry" and d.elapsed <= Config.ParryWindow and d.front and move.parryable then
		out.result = "Parried"
		out.attackerBroken = true
		return out
	end

	local damage = power * move.damage
	if d.state == "Block" and d.front and move.blockable then
		out.stamina = CombatRules.pay(d.stamina, damage * Config.BlockStaminaPerDamage)
		out.result = "Blocked"
		if out.stamina <= 0 then
			out.result = "GuardBreak"
			out.victimState = "Broken"
			out.victimSeconds = Config.GuardBreakSeconds
		end
		damage *= 1 - Rules.blockReduction(d.stats)
	elseif d.state == "Broken" and d.open then
		damage *= Config.RiposteMultiplier
		out.result = "Riposte"
		out.poise = d.maxPoise
		out.victimState = "Stagger"
		out.victimSeconds = Config.StaggerSeconds
	elseif d.state ~= "Stagger" and d.state ~= "Broken" then
		-- No poise damage while already reeling, so nobody is held down for good.
		out.poise = d.poise - move.poise
		if out.poise <= 0 then
			out.poise = d.maxPoise
			out.victimState = "Stagger"
			out.victimSeconds = Config.StaggerSeconds
		end
	end

	out.damage = math.max(1, math.floor(damage + 0.5))
	out.hp = math.max(0, d.hp - out.damage)
	if out.hp <= 0 then
		if d.yields then
			-- The blow counts as what it was. Nobody is killed.
			out.victimState = "Yield"
		else
			out.result = "Killed"
			out.victimState = "Dead"
		end
		out.victimSeconds = 0
	end
	return out
end

function CombatRules.isHeavy(move: Types.Move, result: Types.HitResult): boolean
	return move.poise >= 30 or result == "Riposte" or result == "GuardBreak"
end

return CombatRules
