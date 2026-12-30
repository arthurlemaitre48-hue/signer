-- ProfileStore against a fake DataStore that can fail, lie and be shared by two servers.
local task = require("@lune/task")
local loader = require("./loader")
local s = loader.suite("profile store")
local now = 1000

local function copy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = copy(x)
	end
	return out
end

local function database()
	local db = { data = {}, fail = 0, lie = 0, writes = 0 }
	function db:UpdateAsync(key, transform)
		task.wait(0.002)
		if db.fail > 0 then
			db.fail -= 1
			error("502: down")
		end
		local new = transform(copy(db.data[key]))
		if new ~= nil then
			db.data[key] = copy(new)
			db.writes += 1
		end
		if db.lie > 0 then
			db.lie -= 1
			error("502: written, but the answer was lost")
		end
	end
	return db
end

local servers = 0
local function server(db, message)
	servers += 1
	local w = loader.new({
		jobId = `job{servers}`,
		services = {
			DataStoreService = {
				GetDataStore = function()
					if not db then
						error(message)
					end
					return db
				end,
				GetRequestBudgetForRequestType = function()
					return 10
				end,
			},
		},
		env = {
			warn = function() end,
			os = { time = function() return now end, clock = os.clock },
			task = { wait = function(t) return task.wait((t or 0) * 0.002) end, spawn = task.spawn, delay = task.delay },
			Enum = { DataStoreRequestType = { UpdateAsync = 1 } },
		},
	})
	return w.require("ServerScriptService/Saltgrave/ProfileStore"), w.require("ServerScriptService/Saltgrave/Profiles")
end
local function here() return true end

s.test("saves, releases, loads again elsewhere", function()
	local db = database()
	local A, P = server(db)
	local h = A.load(1, here)
	assert(h.saving)
	P.ensureCharacter(h.profile, 0)
	h.profile.character.toll = 77
	s.equal(A.save(h), "Saved")
	h.profile.character.toll = 78
	s.equal(A.release(h), "Saved")
	s.equal(db.data.player_1.lock, nil)
	local B = server(db)
	s.equal(B.load(1, here).profile.character.toll, 78)
end)
s.test("a second server is locked out until release or timeout", function()
	local db = database()
	local A, P = server(db)
	local a = A.load(1, here)
	P.ensureCharacter(a.profile, 0)
	A.save(a)
	local B = server(db)
	s.equal(B.load(1, here), nil)
	now += 400 -- server A is silent for too long
	local b = B.load(1, here)
	assert(b and b.saving)
	b.profile.character.toll = 9
	s.equal(B.save(b), "Saved")
	a.profile.character.toll = 1
	s.equal(A.save(a), "Off", "the old server must not write")
	s.equal(a.saving, false)
	s.equal(db.data.player_1.data.character.toll, 9)
end)
s.test("rejoining the same server waits for the old visit to finish", function()
	local db = database()
	local A = server(db)
	local first = A.load(1, here)
	first.profile.settings.Master = 0.3
	task.delay(0.02, function() A.release(first) end)
	local second = A.load(1, here)
	s.equal(second.profile.settings.Master, 0.3)
	s.equal(A.save(second), "Saved")
end)
s.test("a failed load never writes over good data", function()
	local db = database()
	db.data.player_1 = { data = { version = 1, settings = { Master = 0.2 }, fallen = {} } }
	db.fail = 5
	local A, P = server(db)
	local h = A.load(1, here)
	s.equal(h.saving, false)
	P.ensureCharacter(h.profile, 0)
	s.equal(A.save(h), "Off")
	A.release(h)
	task.wait(0.05)
	s.equal(db.data.player_1.data.settings.Master, 0.2)
	s.equal(db.data.player_1.data.character, nil)
end)
s.test("short outages are ridden out, long ones reported and repairable", function()
	local db = database()
	local A = server(db)
	local h = A.load(1, here)
	db.fail = 4
	s.equal(A.save(h), "Saved")
	db.fail = 5
	s.equal(A.save(h), "Failed")
	s.equal(h.saving, true)
	s.equal(A.save(h), "Saved")
end)
s.test("written but reported as failed: no data lost, release still clean", function()
	local db = database()
	db.lie = 1
	local A = server(db)
	local h = A.load(1, here)
	assert(h.saving)
	h.profile.settings.Music = 0.1
	db.lie = 1
	A.release(h)
	s.equal(db.data.player_1.data.settings.Music, 0.1)
	s.equal(db.data.player_1.lock, nil)
end)
s.test("newer data is left alone; damaged data is set aside", function()
	local db = database()
	db.data.player_1 = { data = { version = 99, secret = "keep" } }
	db.data.player_2 = { data = "scratched" }
	local A = server(db)
	local h = A.load(1, here)
	s.equal(h.saving, false)
	task.wait(0.02)
	s.equal(db.data.player_1.data.secret, "keep")
	s.equal(db.data.player_1.lock, nil)
	local d = A.load(2, here)
	s.equal(A.save(d), "Saved")
	s.equal(db.data.player_2.broken, "scratched")
	s.equal(A.release(d), "Saved")
	s.equal(db.data.player_2.broken, "scratched")
end)
s.test("no DataStores: plays from memory", function()
	local A = server(nil, "You must publish this place to the web to access DataStore.")
	local h = A.load(1, here)
	s.equal(h.saving, false)
	s.equal(A.save(h), "Off")
	A.release(h)
end)
s.test("many saves at once are few writes, and the last state wins", function()
	local db = database()
	local A = server(db)
	local h = A.load(1, here)
	local done = 0
	for i = 1, 20 do
		h.profile.settings.Voice = i / 20
		task.spawn(function()
			s.equal(A.save(h), "Saved")
			done += 1
		end)
	end
	while done < 20 do task.wait() end
	s.equal(db.data.player_1.data.settings.Voice, 1)
	assert(db.writes <= 5, `writes {db.writes}`)
end)
s.done()
