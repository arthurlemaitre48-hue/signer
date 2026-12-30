--!strict
-- Pure game rules. No Instances, no services: the tests run this file as is.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local Rules = {}

Rules.StatNames = { "Vigor", "Breath", "Might", "Resolve" } :: { Types.StatName }

function Rules.newStats(): Types.Stats
	return { Vigor = 1, Breath = 1, Might = 1, Resolve = 1 }
end

function Rules.level(s: Types.Stats): number
	return s.Vigor + s.Breath + s.Might + s.Resolve - 3
end

function Rules.levelCost(level: number): number
	return math.floor(Config.LevelCostBase * Config.LevelCostGrowth ^ (level - 1) + 0.5)
end

function Rules.weaponCost(level: number): number
	return Config.WeaponCostBase * (level + 1) * (level + 1)
end

function Rules.maxHealth(s: Types.Stats): number
	return Config.BaseHealth + Config.HealthPerVigor * (s.Vigor - 1)
end

function Rules.maxStamina(s: Types.Stats): number
	return Config.BaseStamina + Config.StaminaPerBreath * (s.Breath - 1)
end

function Rules.maxPoise(s: Types.Stats): number
	return Config.BasePoise + Config.PoisePerResolve * (s.Resolve - 1)
end

function Rules.power(s: Types.Stats, weapon: string, weaponLevel: number): number
	local w = Config.Weapons[weapon] or Config.Weapons.Axe
	return Config.BasePower * (1 + Config.PowerPerMight * (s.Might - 1)) * w.power * (1 + Config.WeaponUpgradeBonus * weaponLevel)
end

-- Fraction of damage a block takes away.
function Rules.blockReduction(s: Types.Stats?): number
	local extra = if s then Config.BlockPerResolve * (s.Resolve - 1) else 0
	return math.min(0.95, Config.BlockReduction + extra)
end

-- Is `target` inside a flat arc? All angles are full angles in degrees.
function Rules.inArc(origin: Vector3, facing: Vector3, target: Vector3, range: number, arc: number, height: number): boolean
	local dx, dy, dz = target.X - origin.X, target.Y - origin.Y, target.Z - origin.Z
	if math.abs(dy) > height then
		return false
	end
	local dist = math.sqrt(dx * dx + dz * dz)
	if dist > range then
		return false
	end
	if arc >= 360 or dist < 1.5 then
		return true
	end
	local fl = math.sqrt(facing.X * facing.X + facing.Z * facing.Z)
	if fl < 1e-4 then
		return false
	end
	local dot = (dx * facing.X + dz * facing.Z) / (dist * fl)
	return dot >= math.cos(math.rad(arc / 2))
end

return Rules
