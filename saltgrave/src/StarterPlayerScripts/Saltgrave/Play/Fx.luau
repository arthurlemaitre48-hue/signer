--!strict
-- The front door to everything that is only seen. Each part runs on its own; a broken one is put out.
local RunService = game:GetService("RunService")

local FxCanvas = require(script.Parent.FxCanvas)
local FxCombat = require(script.Parent.FxCombat)
local FxFeel = require(script.Parent.FxFeel)
local FxGate = require(script.Parent.FxGate)
local FxLight = require(script.Parent.FxLight)
local FxWeather = require(script.Parent.FxWeather)

local Fx = {}

local started = false

Fx.shake = FxFeel.shake
Fx.punchAmount = FxFeel.punchAmount
Fx.shakeCFrame = FxFeel.shakeCFrame -- multiply a scene camera by this to let it shake too
Fx.setShakeScale = FxFeel.setScale
Fx.localMove = FxCombat.localMove
Fx.footstep = FxWeather.footstep
Fx.setFocusTarget = FxLight.setTarget
Fx.setPlaying = FxLight.setPlaying

type Part = { name: string, begin: (() -> ())?, step: ((number) -> ())? }

local PARTS: { Part } = {
	{ name = "feel", step = FxFeel.update },
	{ name = "combat", begin = FxCombat.start, step = function(dt)
		FxCombat.update()
		FxCombat.lights(dt)
	end },
	{ name = "canvas", step = FxCanvas.update },
	{ name = "gate", begin = FxGate.start, step = FxGate.update },
	{ name = "light", begin = FxLight.start, step = FxLight.update },
	{ name = "weather", begin = FxWeather.start, step = function()
		FxWeather.setShelter(FxLight.sky())
		FxWeather.update()
	end },
}

function Fx.start()
	if started then
		return
	end
	started = true
	local running: { Part } = {}
	for _, part in PARTS do
		local ok, err = pcall(function()
			if part.begin then
				part.begin()
			end
			return nil
		end)
		if ok then
			table.insert(running, part)
		else
			warn(`[Saltgrave] effects: {part.name} did not start: {err}`)
		end
	end
	RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 0.1)
		for i = #running, 1, -1 do
			local step = running[i].step
			if step then
				local ok, err = pcall(step, dt)
				if not ok then
					warn(`[Saltgrave] effects: {running[i].name} stopped: {err}`)
					table.remove(running, i)
				end
			end
		end
	end)
end

return Fx
