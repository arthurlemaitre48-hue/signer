--!strict
-- What the local fighter is doing. Starts moves at once, asks the server, and bows to its answer.
--
-- One move runs at a time (`current`) and one press may wait (`queued`). A waiting press is sent the
-- moment it is made, because the server keeps one too, but it is only shown when its turn comes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Saltgrave
local Config = require(Shared.Config)
local Moves = require(Shared.Moves)
local Net = require(Shared.Net)

local Fx = require(script.Parent.Fx)
local Movement = require(script.Parent.Movement)
local Ports = require(script.Parent.Ports)
local Sfx = require(script.Parent.Parent.Sound.Sfx)

export type Kind = "Light" | "Heavy" | "Dodge" | "Parry" | "Drink"

type Current = {
	kind: Kind,
	moveId: string,
	seq: number, -- 0: the server started it, not us
	started: number,
	speed: number,
	seconds: number,
	confirmed: boolean,
	direction: Vector3,
}
type Queued = { kind: Kind, direction: Vector3, seq: number, at: number }

local Actions = {}

local BUFFER = 0.23 -- a hair under the server's 0.25
local CHAIN_RESET = 0.55 -- a hair under the server's 0.6
local RESEND = 0.4
local HARD: { [string]: boolean } = { Stagger = true, Broken = true, Rest = true, Dead = true, Scene = true }
local MOVING: { [string]: boolean } = { Attack = true, Dodge = true, Parry = true, Drink = true }
local KIND_OF: { [string]: Kind } = {
	Light1 = "Light", Light2 = "Light", Light3 = "Light",
	Heavy = "Heavy", Dodge = "Dodge", Parry = "Parry", Drink = "Drink",
}

local model: Model? = nil
local current: Current? = nil
local queued: Queued? = nil
local seq = 0
local chain, chainEnded = 0, 0
local seenStart = 0
local wantBlock, wantRun = false, false
local toldBlock, toldRun = false, false
local blockAt, runAt = 0, 0
local links: { RBXScriptConnection } = {}
local action = Net.event("Action")

local function number(name: string): number
	local v = if model then model:GetAttribute(name) else nil
	return if typeof(v) == "number" then v else 0
end

local function text(name: string): string
	local v = if model then model:GetAttribute(name) else nil
	return if typeof(v) == "string" then v else ""
end

local function send(kind: string, direction: Vector3?): number
	seq += 1
	action:FireServer(kind, direction, seq)
	return seq
end

function Actions.current(): (Kind?, number)
	local c = current
	if c then
		return c.kind, (os.clock() - c.started) * c.speed
	end
	return nil, 0
end

function Actions.direction(): Vector3
	return if current then current.direction else Movement.facing()
end

function Actions.steer(direction: Vector3)
	if current then
		current.direction = direction
	end
end

-- True while the server has taken control away: reeling, resting, dead.
function Actions.helpless(): boolean
	return HARD[text("State")] == true
end

local function speedOf(kind: Kind): number
	if kind == "Light" or kind == "Heavy" then
		local weapon = Config.Weapons[text("Weapon")]
		return if weapon then weapon.speed else 1
	end
	return 1
end

local function drop()
	if current then
		Ports.cancelLocal()
		Fx.localMove(nil, 1)
		Movement.stop()
		current = nil
	end
end

local travel: (Current) -> number = function()
	return 0
end

-- PlayController decides how far a lunge may go before it runs into its target.
function Actions.setLunge(fn: (direction: Vector3, wanted: number) -> number)
	travel = function(c: Current)
		return fn(c.direction, Moves[c.moveId].lunge)
	end
end

local function show(c: Current)
	local move = Moves[c.moveId]
	Ports.playLocal(c.moveId, c.speed)
	Fx.localMove(c.moveId, c.speed)
	if c.kind == "Dodge" then
		Movement.burst(c.direction, Config.DodgeDistance, 0.44, 0, true, false)
		Sfx.play("dodge", if model then model.PrimaryPart else nil)
	elseif move.lunge > 0 then
		local delay = move.windup * 0.45 / c.speed
		Movement.burst(c.direction, travel(c), (move.windup + move.active) / c.speed - delay, delay, false, true)
	end
end

local function begin(kind: Kind, direction: Vector3, id: number, forced: string?)
	local moveId: string = kind
	if kind == "Light" then
		chain = if chain >= 1 and chain < 3 and os.clock() - chainEnded <= CHAIN_RESET then chain + 1 else 1
		moveId = `Light{chain}`
	else
		chain = 0
	end
	if forced then
		moveId = forced
		chain = tonumber(string.match(forced, "^Light(%d)$")) or 0
	end
	local move = Moves[moveId]
	local speed = speedOf(kind)
	local c: Current = {
		kind = kind, moveId = moveId, seq = id, started = os.clock(), speed = speed,
		seconds = (move.windup + move.active + move.recover) / speed,
		confirmed = forced ~= nil, direction = direction,
	}
	current = c
	show(c)
end

-- Stamina as the server will see it: what we were told, less what it has not answered yet.
local function stamina(): number
	local c = current
	local owed = if c and not c.confirmed then Moves[c.moveId].stamina else 0
	return number("Stamina") - owed
end

function Actions.request(kind: Kind, direction: Vector3)
	if not model or number("HP") <= 0 then
		return
	end
	if kind == "Drink" then
		if number("Drinks") <= 0 then
			return
		end
	elseif stamina() <= 0 then
		return
	end

	local now = os.clock()
	local wait = 0
	local state = text("State")
	if HARD[state] then
		if state ~= "Stagger" and state ~= "Broken" then
			return
		end
		wait = number("StateEnds") - Workspace:GetServerTimeNow()
	elseif current then
		wait = current.started + current.seconds - now
	end
	if wait > BUFFER then
		return
	end
	if wait <= 0 and not HARD[state] then
		begin(kind, direction, send(kind, direction))
	elseif not queued or queued.kind ~= kind then
		-- The newest wish wins, here and on the server.
		queued = { kind = kind, direction = direction, seq = send(kind, direction), at = now + math.max(wait, 0) }
	end
end

function Actions.setHeld(block: boolean, run: boolean)
	wantBlock, wantRun = block, run
end

function Actions.wantsRun(): boolean
	return wantRun
end

local function stepHeld(now: number)
	local state = text("State")
	local blocking = model ~= nil and model:GetAttribute("Blocking") == true
	if wantBlock ~= toldBlock and not (wantBlock and HARD[state]) then
		toldBlock, blockAt = wantBlock, now
		send(if wantBlock then "BlockOn" else "BlockOff")
	elseif now - blockAt > RESEND and not current and not queued then
		-- The server forgets a held guard when it is broken or a scene plays. Say it again.
		if (wantBlock and not blocking and state == "Idle" and number("Stamina") > 0) or (not wantBlock and blocking) then
			blockAt = now
			send(if wantBlock then "BlockOn" else "BlockOff")
		end
	end
	if wantRun ~= toldRun then
		toldRun, runAt = wantRun, now
		send(if wantRun then "RunOn" else "RunOff")
	elseif wantRun and now - runAt > 1 and state == "Idle" and not current and model and model:GetAttribute("Running") ~= true and number("Stamina") > 20 then
		runAt = now
		send("RunOn")
	end
end

function Actions.update()
	if not model then
		return
	end
	local now = os.clock()
	local c = current
	if c and now >= c.started + c.seconds then
		if c.kind == "Light" then
			chainEnded = now
		end
		Fx.localMove(nil, 1)
		current = nil
	end
	local q = queued
	if q and not current then
		if HARD[text("State")] then
			if now > q.at + 0.5 then
				queued = nil
			end
		elseif now >= q.at then
			queued = nil
			begin(q.kind, q.direction, q.seq)
		end
	end
	stepHeld(now)
end

-- The server began a move on our body. Usually it is the one we already show.
local function heard()
	local moveId, start = text("MoveId"), number("MoveStart")
	local kind = KIND_OF[moveId]
	if not kind or start == seenStart or not MOVING[text("State")] then
		return
	end
	seenStart = start
	local c, q = current, queued
	if c and not c.confirmed then
		if c.moveId == moveId then
			c.confirmed = true
		else
			-- Same press, another link of the chain. Swap the pose, keep the ground already covered.
			c.moveId, c.kind, c.confirmed = moveId, kind, true
			local move = Moves[moveId]
			c.seconds = (move.windup + move.active + move.recover) / c.speed
			chain = tonumber(string.match(moveId, "^Light(%d)$")) or 0
			Ports.playLocal(moveId, c.speed)
			Fx.localMove(moveId, c.speed)
		end
		return
	end
	if q and q.kind == kind then
		-- It took the waiting press a moment before our own clock did.
		queued = nil
		if c and c.kind == "Light" then
			chainEnded = os.clock()
		end
		begin(kind, q.direction, q.seq, moveId)
		return
	end
	if Workspace:GetServerTimeNow() - start < 0.3 then
		begin(kind, Movement.facing(), 0, moveId)
	end
end

local function stateChanged()
	local state = text("State")
	if HARD[state] then
		if state ~= "Stagger" and state ~= "Broken" then
			queued = nil
		end
		chain = 0
		drop()
	else
		heard()
	end
end

function Actions.rejected(id: number)
	if queued and queued.seq == id then
		queued = nil
	end
	local c = current
	if c and c.seq == id and not c.confirmed then
		chain = 0
		drop()
	end
end

function Actions.unbind()
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	drop()
	model, queued = nil, nil
	chain, seenStart = 0, 0
	wantBlock, wantRun, toldBlock, toldRun = false, false, false, false
end

function Actions.bind(body: Model)
	Actions.unbind()
	model = body
	seenStart = number("MoveStart")
	-- Deferred: the attributes of one move arrive one by one within the same frame.
	table.insert(links, body:GetAttributeChangedSignal("MoveStart"):Connect(function()
		task.defer(heard)
	end))
	table.insert(links, body:GetAttributeChangedSignal("State"):Connect(function()
		task.defer(stateChanged)
	end))
end

return Actions
