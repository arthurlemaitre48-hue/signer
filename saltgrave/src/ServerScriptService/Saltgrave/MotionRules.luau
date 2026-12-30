--!strict
-- A generous speed budget. It must never trip on dodges, lunges or a two second lag spike.
local MotionRules = {}

export type Track = { x: number, y: number, z: number, budget: number }

MotionRules.PerSecond = 32 -- chained dodges reach about 28
MotionRules.Capacity = 70
MotionRules.Climb = 60 -- studs upward in one check

function MotionRules.new(x: number, y: number, z: number): Track
	return { x = x, y = y, z = z, budget = MotionRules.Capacity }
end

-- True when the step is believable; the track then moves along. False: put them back at the track.
function MotionRules.check(t: Track, x: number, y: number, z: number, dt: number): boolean
	t.budget = math.min(MotionRules.Capacity, t.budget + MotionRules.PerSecond * dt)
	local dx, dz = x - t.x, z - t.z
	local distance = math.sqrt(dx * dx + dz * dz)
	-- Written so that NaN fails.
	if not (distance <= t.budget and y - t.y <= MotionRules.Climb) then
		return false
	end
	t.budget -= distance
	t.x, t.y, t.z = x, y, z
	return true
end

return MotionRules
