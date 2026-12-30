--!strict
-- Loading and saving with a session lock. A profile that failed to load is never written.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Saltgrave.Config)
local Types = require(ReplicatedStorage.Saltgrave.Types)
local Profiles = require(script.Parent.Profiles)
local SaveLock = require(script.Parent.SaveLock)

local ProfileStore = {}

export type Handle = {
	key: string,
	id: string, -- lock id, unique per load
	profile: Types.Profile,
	saving: boolean,
	busy: boolean,
	wanted: number, -- save requests asked for
	saved: number, -- newest request that is on disk
	released: boolean,
	releasing: boolean,
	broken: any, -- unreadable data found on load, kept beside the new profile
}
export type SaveResult = "Saved" | "Failed" | "Off"

ProfileStore.RetryDelays = { 0.5, 1, 2, 4 } -- seconds between attempts
ProfileStore.LockWait = 45 -- seconds to wait for another server to let go
ProfileStore.LockPoll = 5

local store: GlobalDataStore? = nil
local storeTried = false
local loads = 0

local function getStore(): GlobalDataStore?
	if not storeTried then
		storeTried = true
		local ok, result = pcall(function(): GlobalDataStore
			return DataStoreService:GetDataStore(Config.DataStoreName)
		end)
		if ok then
			store = result
		else
			warn(`[Saltgrave] DataStores unavailable, progress will not be kept: {result}`)
		end
	end
	return store
end

-- Errors that no amount of retrying will fix.
local function hopeless(message: string): boolean
	return message:find("StudioAccessToApisNotAllowed") ~= nil
		or message:find("publish this place") ~= nil
		or message:find("API Services rejected") ~= nil
		or message:find("^403") ~= nil
end

local function waitForBudget()
	for _ = 1, 20 do
		local ok, budget = pcall(function(): number
			return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.UpdateAsync)
		end)
		if not ok or budget > 0 then
			return
		end
		task.wait(0.5)
	end
end

-- Second result: false when trying again is pointless.
local function update(key: string, transform: (old: any) -> any): (boolean, boolean)
	local ds = getStore()
	if not ds then
		return false, false
	end
	for attempt = 1, #ProfileStore.RetryDelays + 1 do
		waitForBudget()
		local ok, err = pcall(function()
			ds:UpdateAsync(key, transform)
		end)
		if ok then
			return true, true
		end
		warn(`[Saltgrave] UpdateAsync {key} attempt {attempt}: {err}`)
		if hopeless(tostring(err)) then
			return false, false
		end
		local pause = ProfileStore.RetryDelays[attempt]
		if pause then
			task.wait(pause)
		end
	end
	return false, true
end

local function handleFor(key: string, id: string, profile: Types.Profile, saving: boolean): Handle
	return {
		key = key, id = id, profile = profile, saving = saving,
		busy = false, wanted = 0, saved = 0, released = false, releasing = false, broken = nil,
	}
end

-- Yields. nil means another server still holds the profile. stillHere stops the wait early.
function ProfileStore.load(userId: number, stillHere: () -> boolean): Handle?
	local key = `player_{userId}`
	loads += 1
	local id = `{if game.JobId ~= "" then game.JobId else "studio"}:{os.time()}:{loads}`
	local waited = 0
	while true do
		local claim: SaveLock.Claim = "Locked"
		local data: any = nil
		local reached, again = update(key, function(old: any): any
			local record, result = SaveLock.claim(old, id, os.time())
			claim = result
			data = if record then record.data else nil
			return record
		end)
		if not reached then
			local handle = handleFor(key, id, Profiles.new(), false)
			if again then
				-- An attempt may have gone through although it reported an error. Give the lock back.
				ProfileStore.abandon(handle)
			end
			return handle
		end
		if claim == "Claimed" then
			local profile, status = Profiles.migrate(data)
			local handle = handleFor(key, id, profile, true)
			if status == "Newer" then
				warn(`[Saltgrave] {key} was written by a newer version; this visit is not saved`)
				ProfileStore.abandon(handle)
			elseif status == "Broken" then
				warn(`[Saltgrave] {key} was damaged; what could be read is kept, the rest is set aside`)
				handle.broken = data
			end
			return handle
		end
		if waited >= ProfileStore.LockWait or not stillHere() then
			return nil
		end
		task.wait(ProfileStore.LockPoll)
		waited += ProfileStore.LockPoll
	end
end

-- Drops the lock, leaves the stored data as it is and stops saving.
function ProfileStore.abandon(handle: Handle)
	handle.saving = false
	handle.released = true
	task.spawn(update, handle.key, function(old: any): any
		return if type(old) == "table" then SaveLock.write(old, handle.id, os.time(), old.data, true, nil) else nil
	end)
end

local function write(handle: Handle, release: boolean): SaveResult
	if not handle.saving then
		return "Off"
	end
	handle.wanted += 1
	local mine = handle.wanted
	while handle.busy do
		task.wait(0.05)
	end
	if handle.released or not handle.saving then
		return if handle.saved >= mine then "Saved" else "Off"
	end
	if handle.saved >= mine and not release then
		return "Saved"
	end
	handle.busy = true
	local target = handle.wanted
	local snapshot = Profiles.copy(handle.profile)
	local lost = false
	local ok = update(handle.key, function(old: any): any
		local record = SaveLock.write(old, handle.id, os.time(), snapshot, release, handle.broken)
		lost = record == nil
		return record
	end)
	handle.busy = false
	if ok and lost then
		warn(`[Saltgrave] {handle.key} belongs to another server now; saving stopped`)
		handle.saving = false
		return "Off"
	end
	if ok then
		handle.saved = math.max(handle.saved, target)
		handle.released = handle.released or release
		return "Saved"
	end
	return "Failed"
end

-- Yields until everything changed before this call is stored, or gives up after its retries.
function ProfileStore.save(handle: Handle): SaveResult
	return write(handle, false)
end

-- Last save. Safe to call twice: the second caller waits for the first.
function ProfileStore.release(handle: Handle): SaveResult
	if handle.releasing then
		while handle.releasing and not handle.released do
			task.wait(0.05)
		end
		return if handle.released then "Saved" else "Failed"
	end
	handle.releasing = true
	local result = write(handle, true)
	if result == "Failed" then
		result = write(handle, true)
	end
	handle.releasing = false
	return result
end

return ProfileStore
