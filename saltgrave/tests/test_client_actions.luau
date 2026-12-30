-- The real client Actions talks to the real server Combat over a fake wire with delay.
-- What the client shows must end up being what the server did.
local loader = require("./loader")
local s = loader.suite("client actions")

local clock, latency = 100, 0.05
local wire = {} -- { at, fn } in order of sending
local function later(fn) table.insert(wire, { at = clock + latency, fn = fn }) end
local onServer, onReject = nil, nil

local server = loader.new({
	modules = {
		["ReplicatedStorage/Saltgrave/Net"] = { event = function(name)
			return {
				FireAllClients = function() end,
				FireClient = function(_, _, seq) if name == "Reject" then later(function() onReject(seq) end) end end,
			}
		end },
		["ServerScriptService/Saltgrave/WorldMap"] = { shielded = function() return false end },
	},
	env = { workspace = { GetServerTimeNow = function() return clock end } },
})
local Combat = server.require("ServerScriptService/Saltgrave/Combat")
local Rules = server.require("ReplicatedStorage/Saltgrave/Rules")
local Vector3, CFrame = server.env.Vector3, server.env.CFrame

local shown, cancels, bursts, deferred = {}, 0, 0, {}
local P = "StarterPlayerScripts/Saltgrave/"
local client = loader.new({
	services = { Workspace = { GetServerTimeNow = function() return clock end } },
	modules = {
		["ReplicatedStorage/Saltgrave/Net"] = { event = function()
			return { FireServer = function(_, kind, _, seq) later(function() onServer(kind, seq) end) end }
		end },
		[P .. "Play/Fx"] = { localMove = function() end },
		[P .. "Play/Movement"] = { burst = function() bursts += 1 end, stop = function() end, facing = function() return Vector3.new(0, 0, -1) end },
		[P .. "Play/Ports"] = {
			playLocal = function(id) table.insert(shown, id) end,
			cancelLocal = function() cancels += 1 end,
		},
		[P .. "Sound/Sfx"] = { play = function() end },
	},
	env = {
		os = { clock = function() return clock end },
		task = { defer = function(fn) table.insert(deferred, fn) end },
	},
})
local Actions = client.require(P .. "Play/Actions")
onReject = Actions.rejected
local forward = Vector3.new(0, 0, -1)

local fighter
local function start(delay)
	latency, wire, deferred = delay, {}, {}
	for _, f in table.clone(Combat.all()) do Combat.remove(f) end
	-- Server model whose attributes reach a client model later, as replication does.
	local copy, signals = {}, {}
	local mirror = {
		GetAttribute = function(_, k) return copy[k] end,
		GetAttributeChangedSignal = function(_, k)
			return { Connect = function(_, fn)
				signals[k] = signals[k] or {}
				table.insert(signals[k], fn)
				return { Disconnect = function() signals[k] = nil end }
			end }
		end,
	}
	local truth = {}
	local model = {
		GetAttribute = function(_, k) return truth[k] end,
		SetAttribute = function(_, k, v)
			if truth[k] == v then return end
			truth[k] = v
			later(function()
				copy[k] = v
				for _, fn in signals[k] or {} do fn() end
			end)
		end,
	}
	fighter = Combat.add({ model = model, root = { CFrame = CFrame.new(0, 0, 0), Position = Vector3.new(0, 0, 0), AssemblyLinearVelocity = Vector3.new(0, 0, 0) }, humanoid = {}, player = { GetNetworkPing = function() return delay end },
		team = "Living", kind = "Player", title = "Ylva", boss = false, hp = 1, stamina = 1, poise = 1, power = 1, killed = function() end })
	Combat.applyStats(fighter, { stats = Rules.newStats(), weapon = "Axe", weapons = { Axe = 0 }, drinks = 3 })
	Combat.restore(fighter)
	model:SetAttribute("Weapon", "Axe")
	onServer = function(kind, seq) Combat.request(fighter, kind, seq) end
	Actions.bind(mirror)
	Actions.setHeld(false, false)
end
local begun = {}
local function run(seconds)
	for _ = 1, math.floor(seconds * 60 + 0.5) do
		clock += 1 / 60
		while wire[1] and wire[1].at <= clock do table.remove(wire, 1).fn() end
		local was = fighter.model:GetAttribute("MoveStart")
		Combat.step(1 / 60)
		local now = fighter.model:GetAttribute("MoveStart")
		if now ~= was then table.insert(begun, fighter.moveId) end
		local list = deferred
		deferred = {}
		for _, fn in list do fn() end
		Actions.update()
	end
end
local function fresh(delay)
	start(delay)
	run(0.5)
	shown, cancels, bursts, begun = {}, 0, 0, {}
end
local original = Combat.request
Combat.request = function(f, kind, seq)
	local was = fighter.model:GetAttribute("MoveStart")
	original(f, kind, seq)
	if fighter.model:GetAttribute("MoveStart") ~= was then table.insert(begun, fighter.moveId) end
end

for _, delay in { 0, 0.04, 0.1, 0.18 } do
	local tag = ` at {delay * 2000} ms`
	s.test("one press, one move" .. tag, function()
		fresh(delay)
		Actions.request("Light", forward)
		s.equal(shown[1], "Light1", "shown at once")
		run(1.5)
		s.equal(table.concat(shown, " "), "Light1") s.equal(table.concat(begun, " "), "Light1") s.equal(cancels, 0)
	end)
	s.test("waiting presses chain 1 2 3 on both sides" .. tag, function()
		fresh(delay)
		Actions.request("Light", forward)
		run(0.5) Actions.request("Light", forward) Actions.request("Light", forward)
		run(0.62) Actions.request("Light", forward)
		run(2)
		s.equal(table.concat(begun, " "), "Light1 Light2 Light3")
		s.equal(table.concat(shown, " "), "Light1 Light2 Light3") s.equal(cancels, 0) s.equal(bursts, 3)
	end)
	s.test("mashing never leaves the two apart" .. tag, function()
		fresh(delay)
		local kinds = { "Light", "Dodge", "Light", "Heavy", "Parry", "Light" }
		for i = 1, 70 do
			Actions.request(kinds[i % #kinds + 1], forward)
			run(0.07)
		end
		run(2)
		s.equal((Actions.current()), nil) s.equal(fighter.state, "Idle")
		-- Every move the server did was shown, in order. A shown move it refused must have been cancelled.
		local at = 1
		for _, id in shown do if begun[at] == id then at += 1 end end
		s.equal(at, #begun + 1, `begun {table.concat(begun, " ")} / shown {table.concat(shown, " ")}`)
		if #shown > #begun + cancels then
			error(`shown {#shown}, begun {#begun}, cancelled {cancels}`)
		end
	end)
	s.test("held guard comes back after a blow and drops when let go" .. tag, function()
		fresh(delay)
		Actions.setHeld(true, false) run(0.5)
		s.equal(fighter.state, "Block")
		Actions.request("Light", forward) run(1.3)
		s.equal(fighter.state, "Block")
		Combat.setMode(fighter, "Idle") run(1)
		s.equal(fighter.state, "Block", "said again after the server forgot")
		Actions.setHeld(false, false) run(0.5)
		s.equal(fighter.state, "Idle")
	end)
	s.test("no breath: no move, no pose left behind" .. tag, function()
		fresh(delay)
		fighter.stamina, fighter.maxStamina = 0, 0 -- the client has not heard yet
		Actions.request("Heavy", forward)
		run(1)
		s.equal(#begun, 0) s.equal(#shown, cancels) s.equal((Actions.current()), nil)
	end)
end
s.test("a server that takes over ends the local move", function()
	fresh(0.05)
	Actions.request("Heavy", forward) run(0.2)
	Combat.setMode(fighter, "Rest") run(0.1)
	s.equal((Actions.current()), nil) s.equal(cancels, 1) s.equal(Actions.helpless(), true)
	Actions.request("Light", forward) run(0.3)
	s.equal(#shown, 1)
end)
s.done()
