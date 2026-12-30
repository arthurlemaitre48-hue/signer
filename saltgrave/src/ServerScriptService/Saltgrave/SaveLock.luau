--!strict
-- Pure transforms for UpdateAsync. One server at a time may write a profile.
local SaveLock = {}

export type Lock = { id: string, time: number }
export type Record = { data: any, lock: Lock?, broken: any }
export type Claim = "Claimed" | "Locked"

-- Longer than an autosave plus all its retries, so a living server never loses its lock.
SaveLock.Timeout = 300

local function readLock(record: { [any]: any }): Lock?
	local lock = record.lock
	if type(lock) == "table" and type(lock.id) == "string" and type(lock.time) == "number" then
		return lock :: Lock
	end
	return nil
end

-- Returns the record to write, or nil when nothing may be written.
function SaveLock.claim(old: any, id: string, now: number): (Record?, Claim)
	if old == nil then
		return { data = nil, lock = { id = id, time = now }, broken = nil }, "Claimed"
	end
	if type(old) ~= "table" then
		return { data = nil, lock = { id = id, time = now }, broken = old }, "Claimed"
	end
	local lock = readLock(old)
	-- A lock from the future (clock drift) counts as held, but only for one timeout.
	if lock and lock.id ~= id and math.abs(now - lock.time) < SaveLock.Timeout then
		return nil, "Locked"
	end
	return { data = old.data, lock = { id = id, time = now }, broken = old.broken }, "Claimed"
end

-- `broken` keeps whatever unreadable data was found, for repair by hand.
-- Writes only while we still hold the lock. nil means another server owns the data now.
function SaveLock.write(old: any, id: string, now: number, data: any, release: boolean, broken: any): Record?
	if type(old) ~= "table" then
		return nil
	end
	local lock = readLock(old)
	if not lock or lock.id ~= id then
		return nil
	end
	return { data = data, lock = if release then nil else { id = id, time = now }, broken = if old.broken ~= nil then old.broken else broken }
end

return SaveLock
