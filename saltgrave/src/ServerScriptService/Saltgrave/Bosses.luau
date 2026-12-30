--!strict
-- Who waits at the end of each chapter. BossAI moves them; everything that differs stands here.
local AiRules = require(script.Parent.AiRules)
local Chapters = require(script.Parent.Chapters)

export type Scene = { scene: string, flag: string }
export type Def = {
	kind: string, -- in Config.Enemies
	chapter: number,
	flag: string, -- set when he is beaten; he does not return
	intro: Scene,
	ending: Scene,
	unlocked: (flags: { [string]: boolean }) -> boolean,
	rewardFlags: { string },
	rewardWeapon: string?,

	blind: boolean, -- goes by Hearing instead of sight
	circles: boolean, -- walks round his target between blows
	reach: number, -- comes this close before he waits for his moment
	phaseTwoAt: number, -- share of health
	hurry: number, -- walking speed factor in phase two
	pace: { number }, -- move speed per phase
	turn: { number }, -- radians per second while striking, per phase
	great: string, -- the radial blow phase two opens with

	move: (v: AiRules.BossView, roll: number) -> string?,
	followUp: (move: string, phase: number, distance: number, chained: number, roll: number) -> string?,
	pause: (phase: number, roll: number) -> number,
	punishDrink: (distance: number, angle: number, since: number, roll: number) -> string?,
	search: ((roll: number) -> string)?, -- blows into the dark
	secondPhase: ((model: Model) -> ())?,
}

local Bosses = {}

-- The coals he carries take light.
local function kindle(model: Model)
	model:SetAttribute("Burning", true)
	local basket = model:FindFirstChild("Basket", true)
	if not basket or not basket:IsA("BasePart") then
		return
	end
	local fire = Instance.new("Fire")
	fire.Name = "BasketFire"
	fire.Size = 5
	fire.Heat = 7
	fire.Parent = basket
	local glow = basket:FindFirstChildOfClass("PointLight")
	if glow then
		glow.Brightness = 3.2
		glow.Range = 30
	end
end

Bosses.List = {
	-- He does not hate anyone. He is keeping his place.
	Hallvard = {
		kind = "Hallvard", chapter = 1, flag = "hallvard",
		intro = { scene = "BossIntro", flag = "bossIntro" },
		ending = { scene = "Ending", flag = "ending" },
		unlocked = function() return true end,
		rewardFlags = {}, rewardWeapon = "Oar",
		blind = false, circles = true, reach = 10, phaseTwoAt = 0.55, hurry = 1.15,
		pace = { 1, 1.18 }, turn = { 2.1, 2.6 }, great = "BossGrief",
		move = AiRules.bossMove, followUp = AiRules.bossFollowUp, pause = AiRules.bossPause,
		punishDrink = AiRules.bossPunishesDrink,
	},
	-- One of nineteen. He goes toward warmth, because that is where a harbour would be.
	Canvas = {
		kind = "Canvas", chapter = 2, flag = "canvas",
		intro = { scene = "CanvasIntro", flag = "canvasIntro" },
		ending = { scene = "Ending2", flag = "ending2" },
		unlocked = Chapters.allHeard,
		rewardFlags = { "redsocks" },
		blind = true, circles = false, reach = 12, phaseTwoAt = 0.5, hurry = 1.2,
		pace = { 1, 1.12 }, turn = { 1.7, 2.1 }, great = "CanvasEmbers",
		move = AiRules.canvasMove, followUp = AiRules.canvasFollowUp, pause = AiRules.canvasPause,
		punishDrink = AiRules.canvasSeeksWarmth, search = AiRules.canvasSearch,
		secondPhase = kindle,
	},
} :: { [string]: Def }

function Bosses.ofChapter(chapter: number): Def?
	for _, def in Bosses.List do
		if def.chapter == chapter then
			return def
		end
	end
	return nil
end

return Bosses
