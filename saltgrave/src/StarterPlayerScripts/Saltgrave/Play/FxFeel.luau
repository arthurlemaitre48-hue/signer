--!strict
-- What a blow does to the eye: shake, a short push in, a moment of grey.
local FxFeel = {}

local trauma, push, pain = 0, 0, 0
local scale = 1

function FxFeel.setScale(value: number)
	scale = math.clamp(value, 0, 1)
end

function FxFeel.shake(amount: number)
	if amount == amount then
		trauma = math.min(1, math.max(trauma, math.clamp(amount, 0, 1)) + math.clamp(amount, 0, 1) * 0.15)
	end
end

function FxFeel.punch(amount: number)
	push = math.max(push, math.clamp(amount, 0, 1))
end

function FxFeel.hurt(amount: number)
	pain = math.max(pain, math.clamp(amount, 0, 1))
end

function FxFeel.punchAmount(): number
	return push * scale
end

function FxFeel.pain(): number
	return pain
end

function FxFeel.update(dt: number)
	trauma = math.max(0, trauma - dt * 2.6)
	push *= math.exp(-13 * dt)
	pain *= math.exp(-3.2 * dt)
end

function FxFeel.shakeCFrame(): CFrame
	local s = trauma * trauma * scale
	if s < 0.0005 then
		return CFrame.identity
	end
	local t = os.clock() * 17
	return CFrame.new(math.noise(t, 1) * 0.35 * s, math.noise(t, 2) * 0.35 * s, 0)
		* CFrame.Angles(math.noise(t, 3) * 0.075 * s, math.noise(t, 4) * 0.06 * s, math.noise(t, 5) * 0.09 * s)
end

return FxFeel
