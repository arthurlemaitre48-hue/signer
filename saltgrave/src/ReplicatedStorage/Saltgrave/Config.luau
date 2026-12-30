--!strict
-- Every tunable number that is not a move lives here.
local Config = {
	ProfileVersion = 1,
	DataStoreName = "SaltgraveProfiles",
	AutosaveSeconds = 90,
	MaxFallen = 12,

	SeaLevel = 0,

	-- Player base values at stat 1
	BaseHealth = 100,
	HealthPerVigor = 14,
	BaseStamina = 90,
	StaminaPerBreath = 7,
	BasePower = 20,
	PowerPerMight = 0.07, -- +7% each
	BasePoise = 30,
	PoisePerResolve = 3,
	BlockPerResolve = 0.01,
	MaxStat = 40,

	-- Levelling: cost = LevelCostBase * LevelCostGrowth ^ (level - 1)
	LevelCostBase = 60,
	LevelCostGrowth = 1.13,

	-- Combat
	StaminaRegen = 32,
	StaminaRegenBlocking = 10,
	StaminaRegenDelay = 0.7,
	BlockAngle = 130,
	BlockReduction = 0.72,
	BlockStaminaPerDamage = 0.9,
	ParryWindow = 0.22, -- seconds the parry catches a blow
	ParryStagger = 2.2, -- attacker left open
	RiposteMultiplier = 2.4,
	DodgeInvulnerable = 0.3,
	DodgeDistance = 13,
	StaggerSeconds = 0.55,
	GuardBreakSeconds = 1.5,
	PoiseRegenDelay = 4,
	DrinkHeal = 0.45, -- of max health
	StartDrinks = 3,

	WalkSpeed = 11,
	RunSpeed = 19,
	RunStaminaPerSecond = 9,
	BlockWalkSpeed = 6,

	LockOnRange = 60,

	RespawnSeconds = 5,

	Weapons = {
		-- "Iron" upgrades: power * (1 + 0.12 * level)
		Axe = { title = "Bearded Axe", power = 1, speed = 1, reach = 0, model = "Axe" },
		Oar = { title = "Hallvard's Oar", power = 1.35, speed = 0.82, reach = 2, model = "Oar" },
	} :: { [string]: { title: string, power: number, speed: number, reach: number, model: string } },
	WeaponUpgradeBonus = 0.12,
	WeaponMaxLevel = 5,
	WeaponCostBase = 120,

	Enemies = {
		Draugr = { title = "Rower", rig = "Draugr", health = 70, power = 16, poise = 20, speed = 9, toll = 28, aggro = 38, leash = 70 },
		Shieldman = { title = "Shield-Rower", rig = "Shieldman", health = 110, power = 20, poise = 45, speed = 8, toll = 55, aggro = 34, leash = 60 },
		Guard = { title = "Hall Guard", rig = "Guard", health = 120, power = 21, poise = 40, speed = 10, toll = 60, aggro = 30, leash = 55, yields = true },
		Canvas = { title = "The One in Canvas", rig = "Canvas", health = 980, power = 31, poise = 130, speed = 9, toll = 1500, aggro = 80, leash = 400 },
		Hallvard = { title = "Hallvard, First at the Oar", rig = "Hallvard", health = 760, power = 27, poise = 110, speed = 11, toll = 900, aggro = 80, leash = 400 },
	} :: { [string]: { title: string, rig: string, health: number, power: number, poise: number, speed: number, toll: number, aggro: number, leash: number, yields: boolean? } },
}

return Config
