--!strict
-- Timing for every action. The server uses it for hits, the client for poses.
local Types = require(script.Parent.Types)

type M = Types.Move

local function move(clip: string, windup: number, active: number, recover: number, damage: number, poise: number, stamina: number, range: number, arc: number, lunge: number, parryable: boolean, blockable: boolean, radial: boolean?): M
	return {
		clip = clip, windup = windup, active = active, recover = recover, damage = damage, poise = poise,
		stamina = stamina, range = range, arc = arc, height = 6, lunge = lunge,
		parryable = parryable, blockable = blockable, radial = radial,
	}
end

--                          clip            wind  act   rec   dmg   poise stam rng  arc  lunge parry  block
local Moves: { [string]: M } = {
	Light1 = move("Light1", 0.24, 0.14, 0.26, 1.0, 14, 14, 8, 110, 3, true, true),
	Light2 = move("Light2", 0.20, 0.14, 0.28, 1.05, 14, 14, 8, 120, 3, true, true),
	Light3 = move("Light3", 0.32, 0.16, 0.42, 1.45, 24, 18, 8.5, 90, 4.5, true, true),
	Heavy = move("Heavy", 0.58, 0.18, 0.52, 2.3, 42, 30, 9, 80, 5, true, true),
	Dodge = move("Dodge", 0, 0.36, 0.16, 0, 0, 20, 0, 0, 0, false, false),
	Parry = move("Parry", 0, 0.2, 0.38, 0, 0, 12, 0, 0, 0, false, false),
	Drink = move("Drink", 0.7, 0.05, 0.55, 0, 0, 0, 0, 0, 0, false, false),

	DraugrSwipe = move("DraugrSwipe", 0.62, 0.18, 0.8, 1.0, 14, 0, 7.5, 110, 2, true, true),
	DraugrLunge = move("DraugrLunge", 0.85, 0.24, 1.1, 1.35, 22, 0, 8, 60, 10, true, true),
	DraugrOverhead = move("DraugrOverhead", 1.0, 0.18, 1.0, 1.7, 30, 0, 8, 50, 3, true, true),
	ShieldBash = move("ShieldBash", 0.5, 0.16, 0.8, 0.7, 34, 0, 6.5, 70, 6, true, true),
	ShieldChop = move("ShieldChop", 0.75, 0.18, 0.9, 1.3, 22, 0, 8, 90, 3, true, true),

	GuardThrust = move("GuardThrust", 0.6, 0.16, 0.85, 1.0, 16, 0, 10, 36, 3, true, true),
	GuardCut = move("GuardCut", 0.8, 0.2, 0.95, 1.25, 22, 0, 9, 120, 3, true, true),

	-- An iron beacon basket on a chain: long reach, slow to come back.
	CanvasSwing = move("CanvasSwing", 0.95, 0.28, 0.75, 1.0, 26, 0, 17, 200, 2, true, true),
	CanvasBack = move("CanvasBack", 0.6, 0.26, 1.15, 1.1, 26, 0, 17, 200, 2, true, true),
	CanvasDrag = move("CanvasDrag", 0.9, 0.3, 1.25, 1.35, 34, 0, 11, 70, 16, true, true),
	CanvasSlam = move("CanvasSlam", 1.3, 0.2, 1.6, 1.8, 50, 0, 18, 40, 4, false, true),
	CanvasEmbers = move("CanvasEmbers", 1.8, 0.35, 1.8, 1.5, 60, 0, 22, 360, 0, false, false, true),

	BossSweep = move("BossSweep", 0.85, 0.24, 0.7, 1.0, 26, 0, 14, 170, 4, true, true),
	BossReturn = move("BossReturn", 0.5, 0.22, 1.0, 1.1, 26, 0, 14, 170, 4, true, true),
	BossSlam = move("BossSlam", 1.2, 0.2, 1.5, 1.8, 50, 0, 15, 50, 7, false, true),
	BossThrust = move("BossThrust", 0.75, 0.2, 1.0, 1.3, 30, 0, 17, 32, 9, true, true),
	BossGrief = move("BossGrief", 1.7, 0.3, 1.7, 1.6, 60, 0, 20, 360, 0, false, false, true),
}

return Moves
