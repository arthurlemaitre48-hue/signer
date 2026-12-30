--!strict
-- Shapes shared by server and client. No logic here.

export type Mode = "Normal" | "Hardcore" | "Online"
export type StatName = "Vigor" | "Breath" | "Might" | "Resolve"
export type Stats = { Vigor: number, Breath: number, Might: number, Resolve: number }
export type WeaponId = "Axe" | "Oar"
export type State =
	"Idle" | "Attack" | "Dodge" | "Block" | "Parry" | "Stagger" | "Broken" | "Drink" | "Rest" | "Dead" | "Scene"

-- The one character, used in every mode.
export type Character = {
	name: string,
	generation: number, -- 1 is Ylva. Each Hardcore death passes the oar on.
	stats: Stats,
	toll: number, -- XP in hand. Coins the dead carried for the crossing.
	weapon: WeaponId,
	weapons: { [string]: number }, -- weapon id -> upgrade level, 0 when new
	drinks: number, -- maximum horn drinks
	fires: { string }, -- fires lit
	lastFire: string, -- id of the fire to wake at
	flags: { [string]: boolean }, -- story flags and beaten bosses
	dropped: { toll: number, x: number, y: number, z: number }?, -- lost toll
	playSeconds: number,
}

export type Fallen = { name: string, level: number, cause: string, generation: number }

export type Profile = {
	version: number,
	character: Character?,
	fallen: { Fallen }, -- newest first, at most Config.MaxFallen
	settings: { [string]: number },
}

-- What the client may see (server -> client, read only).
export type ProfileView = {
	character: Character?,
	fallen: { Fallen },
	settings: { [string]: number },
	level: number,
	nextCost: number,
	mode: Mode?, -- nil while in the menu
	saving: boolean, -- false: DataStores unavailable, progress is lost on leave
}

export type MoveId =
	"Light1" | "Light2" | "Light3" | "Heavy" | "Dodge" | "Parry" | "Drink"
	| "DraugrSwipe" | "DraugrLunge" | "DraugrOverhead"
	| "ShieldBash" | "ShieldChop"
	| "BossSweep" | "BossReturn" | "BossSlam" | "BossThrust" | "BossGrief"

export type Move = {
	clip: string, -- pose clip in the animator, same name as the move
	windup: number, -- seconds until the hit window opens
	active: number, -- seconds the hit window stays open
	recover: number, -- seconds until free again
	damage: number, -- multiplier on the attacker's power
	poise: number, -- poise damage
	stamina: number, -- cost, 0 for enemies
	range: number, -- studs from root to the far edge of the arc
	arc: number, -- full angle in degrees
	height: number, -- half height of the hit volume
	lunge: number, -- studs travelled forward during windup + active
	parryable: boolean,
	blockable: boolean,
	radial: boolean?, -- hits all around the attacker, arc is ignored
}

export type HitResult = "Hit" | "Blocked" | "Parried" | "GuardBreak" | "Dodged" | "Killed" | "Riposte"

export type HitInfo = {
	attacker: Model?,
	victim: Model,
	result: HitResult,
	damage: number,
	position: Vector3,
	heavy: boolean,
}

export type SceneLine = {
	speaker: string?, -- nil for narration
	text: string,
	seconds: number, -- subtitle time, also the fallback when no voice plays
}

export type SceneShot = {
	from: string, -- marker name, camera start
	to: string?, -- marker name, camera end (slow dolly)
	fov: number?,
	fade: boolean?, -- open this shot from black
	lines: { SceneLine },
}

export type Scene = { id: string, title: string?, subtitle: string?, shots: { SceneShot }, skippable: boolean }

return {}
