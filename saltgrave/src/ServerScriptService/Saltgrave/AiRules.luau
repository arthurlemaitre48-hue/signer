--!strict
-- Pure choices for the dead. Rolls are passed in, so the tests can fix them.
local AiRules = {}

export type Option = { move: string, weight: number }

local function pick(options: { Option }, roll: number): string?
	local total = 0
	for _, o in options do
		total += o.weight
	end
	if total <= 0 then
		return nil
	end
	local at = roll * total
	for _, o in options do
		at -= o.weight
		if at < 0 then
			return o.move
		end
	end
	return options[#options].move
end

-- angle: degrees between facing and target, 0..180.
function AiRules.enemyMove(kind: string, distance: number, angle: number, roll: number): string?
	if angle > 60 then
		return nil
	end
	local options: { Option } = {}
	if kind == "Shieldman" then
		if distance <= 9 then
			table.insert(options, { move = "ShieldBash", weight = 45 })
		end
		if distance <= 8 then
			table.insert(options, { move = "ShieldChop", weight = 55 })
		end
	elseif kind == "Guard" then
		-- The point is quick and narrow, the cut slow and wide.
		if distance <= 11 and angle <= 25 then
			table.insert(options, { move = "GuardThrust", weight = 60 })
		end
		if distance <= 10.5 then
			table.insert(options, { move = "GuardCut", weight = 40 })
		end
	else
		if distance <= 7.5 then
			table.insert(options, { move = "DraugrSwipe", weight = 60 })
			table.insert(options, { move = "DraugrOverhead", weight = 25 })
		elseif distance <= 14 then
			table.insert(options, { move = "DraugrLunge", weight = 45 })
		end
	end
	return pick(options, roll)
end

-- How far they stand: to strike, and to wait. A spear is kept long.
function AiRules.ring(kind: string, ready: boolean): number
	if kind == "Guard" then
		return if ready then 8.5 else 12.5
	end
	return if ready then 5 else 9.5
end

-- Can it be noticed? Behind its back the dead hear less.
function AiRules.notices(distance: number, angle: number, height: number, aggro: number): boolean
	if height > 16 then
		return false
	end
	return distance <= (if angle <= 100 then aggro else aggro * 0.45)
end

export type BossView = {
	distance: number,
	angle: number,
	phase: number,
	last: string,
	sinceGrief: number, -- seconds
	forceGrief: boolean, -- the second phase opens with it
}

function AiRules.bossMove(v: BossView, roll: number): string?
	if v.forceGrief then
		return "BossGrief"
	end
	local options: { Option } = {}
	local function add(move: string, weight: number)
		table.insert(options, { move = move, weight = if move == v.last then weight * 0.35 else weight })
	end
	if v.phase == 2 and v.sinceGrief > 14 and v.distance <= 17 then
		add("BossGrief", 40)
	end
	if v.angle <= 75 and v.distance <= 14 then
		add("BossSweep", 45)
	end
	if v.angle <= 30 then
		if v.distance <= 16 then
			add("BossSlam", 25)
		end
		if v.distance >= 9 and v.distance <= 22 then
			add("BossThrust", 40)
		end
	end
	-- Someone hugging his back gets the backswing.
	if v.angle > 75 and v.distance <= 12 then
		add("BossReturn", 30)
	end
	return pick(options, roll)
end

-- The follow-up to a finished blow, if any.
function AiRules.bossFollowUp(move: string, phase: number, distance: number, chained: number, roll: number): string?
	if move == "BossSweep" and distance <= 18 then
		return if roll < (if phase == 2 then 0.8 else 0.5) then "BossReturn" else nil
	end
	if phase == 2 and move == "BossReturn" and chained >= 1 and distance <= 22 then
		return if roll < 0.3 then "BossThrust" else nil
	end
	return nil
end

-- Seconds of quiet between his attacks.
function AiRules.bossPause(phase: number, roll: number): number
	return if phase == 2 then 0.5 + roll * 0.6 else 0.9 + roll * 0.9
end

function AiRules.bossPunishesDrink(distance: number, angle: number, sincePunish: number, roll: number): string?
	if distance < 7 or distance > 23 or angle > 35 or sincePunish < 9 or roll > 0.5 then
		return nil
	end
	return "BossThrust"
end

-- The One in Canvas. Distances are to the place he heard, not to anybody he sees.
function AiRules.canvasMove(v: BossView, roll: number): string?
	if v.forceGrief then
		return "CanvasEmbers"
	end
	local options: { Option } = {}
	local function add(move: string, weight: number)
		table.insert(options, { move = move, weight = if move == v.last then weight * 0.35 else weight })
	end
	if v.phase == 2 and v.sinceGrief > 15 and v.distance <= 17 then
		add("CanvasEmbers", 35)
	end
	if v.angle <= 85 and v.distance <= 16 then
		add("CanvasSwing", 45)
	end
	if v.angle <= 25 then
		if v.distance <= 17 then
			add("CanvasSlam", 25)
		end
		if v.distance >= 9 and v.distance <= 25 then
			add("CanvasDrag", 40)
		end
	end
	if v.angle > 85 and v.distance <= 15 then
		add("CanvasBack", 30)
	end
	return pick(options, roll)
end

function AiRules.canvasFollowUp(move: string, phase: number, distance: number, chained: number, roll: number): string?
	if move == "CanvasSwing" and distance <= 19 then
		return if roll < (if phase == 2 then 0.75 else 0.5) then "CanvasBack" else nil
	end
	if phase == 2 and move == "CanvasBack" and chained >= 1 and distance <= 18 then
		return if roll < 0.25 then "CanvasSlam" else nil
	end
	return nil
end

function AiRules.canvasPause(phase: number, roll: number): number
	return if phase == 2 then 0.7 + roll * 0.7 else 1 + roll * 0.9
end

function AiRules.canvasSeeksWarmth(distance: number, angle: number, sincePunish: number, roll: number): string?
	if distance < 7 or distance > 25 or angle > 45 or sincePunish < 8 or roll > 0.6 then
		return nil
	end
	return "CanvasDrag"
end

-- Lost: wide, or along the ground.
function AiRules.canvasSearch(roll: number): string
	return if roll < 0.55 then "CanvasSwing" else "CanvasDrag"
end

function AiRules.searchPause(roll: number): number
	return 1.4 + roll * 1.1
end

return AiRules
