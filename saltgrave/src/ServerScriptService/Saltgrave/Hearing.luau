--!strict
-- What a blind man knows. Every loud act leaves one mark where it was made; quiet feet leave none.
local Hearing = {}

Hearing.Forget = 2 -- seconds until a mark is cold
Hearing.LoudSpeed = 14 -- between walking (11) and running (19)

export type Memory = {
	mark: Vector3?, -- the last place he heard or felt somebody
	at: number,
	acts: { [Model]: number }, -- start of the act already heard, so that it counts once
}
export type Act = { who: Model, state: string, since: number, speed: number, position: Vector3 }

function Hearing.new(): Memory
	return { mark = nil, at = -math.huge, acts = {} }
end

function Hearing.note(m: Memory, position: Vector3, now: number)
	m.mark, m.at = position, now
end

-- True when this act was heard just now.
function Hearing.listen(m: Memory, a: Act, now: number): boolean
	if a.state == "Attack" or a.state == "Dodge" then
		-- Heard where it begins. A roll ends somewhere else, and he does not know where.
		if m.acts[a.who] == a.since then
			return false
		end
		m.acts[a.who] = a.since
	elseif a.state ~= "Drink" and not (a.state == "Idle" and a.speed > Hearing.LoudSpeed) then
		return false
	end
	-- Running feet and warm mead are followed for as long as they last.
	Hearing.note(m, a.position, now)
	return true
end

function Hearing.knows(m: Memory, now: number): boolean
	return m.mark ~= nil and now - m.at < Hearing.Forget
end

return Hearing
