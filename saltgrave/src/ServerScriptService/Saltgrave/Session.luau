--!strict
-- One visit of one player: menu, play, fire, death, and back.
-- Every flow checks `life` after it yields. Whoever raises `life` owns the session from then on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Saltgrave.Config)
local Net = require(ReplicatedStorage.Saltgrave.Net)
local Rules = require(ReplicatedStorage.Saltgrave.Rules)
local Types = require(ReplicatedStorage.Saltgrave.Types)
local BossAI = require(script.Parent.BossAI)
local Combat = require(script.Parent.Combat)
local DropToll = require(script.Parent.DropToll)
local EnemyAI = require(script.Parent.EnemyAI)
local MotionRules = require(script.Parent.MotionRules)
local Profiles = require(script.Parent.Profiles)
local ProfileStore = require(script.Parent.ProfileStore)
local RateLimit = require(script.Parent.RateLimit)
local Spawner = require(script.Parent.Spawner)
local WorldMap = require(script.Parent.WorldMap)

local Session = {}

type PhaseName = "Loading" | "Menu" | "Busy" | "Play" | "Fire" | "Dead"
type Visit = {
	player: Player,
	limiter: RateLimit.Limiter,
	handle: ProfileStore.Handle?,
	phase: PhaseName,
	mode: Types.Mode?,
	life: number,
	fighter: Combat.Fighter?,
	scene: { id: string, done: boolean }?,
	track: MotionRules.Track?,
	safe: Vector3, -- last dry ground under their feet
	cold: number, -- seconds in deep water
	nextTick: number,
	lastSave: number,
	gone: boolean,
}

Session.SceneTimeout = 150
Session.FirstSaveWait = 1.5 -- how long a fallen body lies before the death screen, at most
Session.BossRest = 3.5 -- quiet between Hallvard's fall and the ending

local FIRE_REACH = 12
local TOLL_REACH = 9
local KILL_Y = -6
local COLD_SECONDS = 5
local TICK = 0.2

local visits: { [Player]: Visit } = {}
local ready = false
local bossStarting = false
local rng = Random.new()

function Session.setReady()
	ready = true
end

local function character(v: Visit): Types.Character?
	return if v.handle then v.handle.profile.character else nil
end

local function sendProfile(v: Visit)
	local h = v.handle
	if h and not v.gone then
		Net.event("Profile"):FireClient(v.player, Profiles.view(h.profile, v.mode, h.saving))
	end
end

local function sendPhase(v: Visit, phase: "Menu" | "Play" | "Dead" | "Fire", data: { [string]: any }?)
	v.phase = phase
	if not v.gone then
		Net.event("Phase"):FireClient(v.player, phase, data or {})
	end
end

local function toast(v: Visit, key: string, value: string?)
	if not v.gone then
		Net.event("Toast"):FireClient(v.player, key, value)
	end
end

local function save(v: Visit): ProfileStore.SaveResult
	local h = v.handle
	if not h then
		return "Off"
	end
	v.lastSave = os.clock()
	local result = ProfileStore.save(h)
	if result ~= "Saved" then
		sendProfile(v) -- `saving` may have changed
	end
	return result
end

local function saveSoon(v: Visit)
	task.spawn(save, v)
end

-- For what must not be lost: keeps trying until it is stored or the final save takes over.
local function saveStubbornly(v: Visit)
	local h = v.handle
	if not h then
		return
	end
	local pause = 5
	while h.saving and not h.released and not h.releasing do
		task.wait(pause)
		if h.releasing or save(v) ~= "Failed" then
			return
		end
		pause = math.min(60, pause * 2)
	end
end

local function despawn(v: Visit)
	local f = v.fighter
	v.fighter = nil
	v.track = nil
	if f then
		Spawner.despawn(f)
	end
end

local function resetTrack(v: Visit)
	local f = v.fighter
	if f then
		local p = f.root.Position
		v.track = MotionRules.new(p.X, p.Y, p.Z)
	end
end

local function anyoneFighting(except: Visit): boolean
	for _, other in visits do
		if other ~= except and other.fighter and other.fighter.alive then
			return true
		end
	end
	return false
end

local function endBossFight()
	for _, v in visits do
		if not v.gone then
			Net.event("Boss"):FireClient(v.player, nil, "")
		end
	end
end

-- The shore as it was before they came.
local function resetWorld(v: Visit)
	if anyoneFighting(v) then
		return
	end
	if BossAI.engaged() then
		endBossFight()
	end
	EnemyAI.reset()
	local c = character(v)
	if c and not c.flags.hallvard then
		BossAI.reset()
	else
		BossAI.remove()
	end
end

-- Yields until the client is done or time runs out. False when the session moved on meanwhile.
local function playScene(v: Visit, id: string): boolean
	local life = v.life
	local scene = { id = id, done = false }
	v.scene = scene
	Net.event("PlayScene"):FireClient(v.player, id)
	local ends = os.clock() + Session.SceneTimeout
	while not scene.done and os.clock() < ends and v.life == life and not v.gone do
		task.wait(0.1)
	end
	if v.scene == scene then
		v.scene = nil
	end
	return v.life == life and not v.gone
end

local function onKilled(v: Visit, cause: string)
	local h = v.handle
	local mode = v.mode
	if not h or not mode or v.phase == "Dead" then
		return
	end
	v.life += 1
	local life = v.life
	v.phase = "Dead"
	local older = if h.profile.character then h.profile.character.dropped else nil
	-- Decided here and now. Leaving after this line changes nothing.
	local death = Profiles.die(h.profile, mode, cause, { x = v.safe.X, y = v.safe.Y, z = v.safe.Z })
	if not death then
		return
	end

	task.spawn(function()
		local result: ProfileStore.SaveResult? = nil
		task.spawn(function()
			result = save(v)
		end)
		local shown = os.clock() + Session.FirstSaveWait
		while result == nil and os.clock() < shown do
			task.wait(0.05)
		end
		if v.life ~= life or v.gone then
			return
		end
		Net.event("Boss"):FireClient(v.player, nil, "")
		sendPhase(v, "Dead", {
			mode = mode, seconds = Config.RespawnSeconds, name = death.name, cause = cause, toll = death.toll,
		})
		task.wait(Config.RespawnSeconds)

		if death.forever then
			while result == nil do
				task.wait(0.1)
			end
			if result == "Failed" then
				task.spawn(saveStubbornly, v)
			end
		end
		if v.life ~= life or v.gone then
			return
		end
		if death.forever then
			despawn(v)
			DropToll.hide(v.player.UserId)
			resetWorld(v)
			v.mode = nil
			sendProfile(v)
			sendPhase(v, "Menu")
		else
			Session.wake(v)
			if older then
				toast(v, "TollLost", tostring(older.toll))
			end
		end
	end)
end

-- Puts them on their feet at the last fire, or at Spawn when none is lit.
function Session.wake(v: Visit)
	local c = character(v)
	if not c or v.gone then
		return
	end
	despawn(v)
	resetWorld(v)
	local fire = if c.lastFire ~= "" then WorldMap.fire(c.lastFire) else nil
	local at = if fire then fire.stand else WorldMap.marker("Spawn")
	local fighter = Spawner.player(v.player, c, at, function(cause)
		onKilled(v, cause)
	end)
	v.fighter = fighter
	v.safe = fighter.root.Position
	v.cold = 0
	resetTrack(v)
	-- The Reset button and the engine's own idea of death do not count here.
	fighter.humanoid.Died:Connect(function()
		if v.fighter == fighter and fighter.alive and not v.gone then
			warn("[Saltgrave] humanoid died outside combat; standing them up again")
			Session.wake(v)
		end
	end)
	DropToll.show(v.player.UserId, c)
	sendProfile(v)
	sendPhase(v, "Play", { mode = v.mode })
	-- They left or died between his fall and the last scene: it is still owed to them.
	if c.flags.hallvard and not c.flags.ending then
		task.spawn(Session.playEnding, v)
	end
end

function Session.playEnding(v: Visit)
	local c = character(v)
	local f = v.fighter
	if not c or not f or not f.alive then
		return
	end
	if v.phase == "Fire" then
		sendPhase(v, "Play", { mode = v.mode })
	end
	Combat.setMode(f, "Scene")
	if not playScene(v, "Ending") then
		return
	end
	c.flags.ending = true
	saveSoon(v)
	if f.alive then
		Combat.setMode(f, "Idle")
		sendPhase(v, "Play", { mode = v.mode })
	end
end

local function enter(v: Visit, life: number)
	while not ready do
		task.wait(0.1)
		if v.gone or v.life ~= life then
			return
		end
	end
	local c = character(v)
	if not c then
		return
	end
	if not c.flags.opening then
		if not playScene(v, "Opening") then
			return
		end
		c.flags.opening = true
		saveSoon(v)
	end
	Session.wake(v)
	if v.handle and not v.handle.saving then
		toast(v, "NotSaving")
	end
end

function Session.begin(player: Player, mode: unknown): (boolean, string?)
	local v = visits[player]
	if not v or v.gone or not RateLimit.allow(v.limiter, "Begin", os.clock(), 1, 3) then
		return false, "Not yet"
	end
	if mode == "Online" then
		return false, "Online opens in a later chapter"
	end
	if mode ~= "Normal" and mode ~= "Hardcore" then
		return false, "Unknown mode"
	end
	local h = v.handle
	if v.phase ~= "Menu" or not h then
		return false, "Not yet"
	end
	v.phase = "Busy"
	v.life += 1
	v.mode = mode :: Types.Mode
	if Profiles.ensureCharacter(h.profile, rng:NextNumber()) then
		saveSoon(v)
	end
	sendProfile(v)
	task.spawn(enter, v, v.life)
	return true, nil
end

function Session.toMenu(player: Player)
	local v = visits[player]
	if not v or v.gone or (v.phase ~= "Play" and v.phase ~= "Fire" and v.phase ~= "Busy") then
		return
	end
	v.life += 1
	despawn(v)
	DropToll.hide(player.UserId)
	resetWorld(v)
	v.mode = nil
	sendProfile(v)
	sendPhase(v, "Menu")
	saveSoon(v)
end

function Session.sceneDone(player: Player, sceneId: unknown)
	local v = visits[player]
	local scene = if v then v.scene else nil
	if scene and scene.id == sceneId then
		scene.done = true
	end
end

local function free(v: Visit): Combat.Fighter?
	local f = v.fighter
	if v.phase == "Play" and f and f.alive and (f.state == "Idle" or f.state == "Block") then
		return v.fighter
	end
	return nil
end

function Session.interact(player: Player, target: unknown)
	local v = visits[player]
	if not v or type(target) ~= "string" or #target > 40 or not RateLimit.allow(v.limiter, "Interact", os.clock(), 4, 8) then
		return
	end
	local f = free(v)
	local c = character(v)
	if not f or not c then
		return
	end
	local here = f.root.Position
	if target == "toll" then
		local at = DropToll.position(player.UserId)
		if at and (at - here).Magnitude <= TOLL_REACH then
			local amount = Profiles.collectDropped(c)
			DropToll.hide(player.UserId)
			sendProfile(v)
			toast(v, "TollFound", tostring(amount))
			saveSoon(v)
		end
		return
	end
	local fire = WorldMap.fire(target)
	if not fire or (fire.position - here).Magnitude > FIRE_REACH or BossAI.engaged() then
		return
	end
	if Profiles.lightFire(c, fire.id) then
		toast(v, "FireLit", fire.title)
	end
	Combat.setMode(f, "Rest")
	Combat.restore(f)
	resetWorld(v)
	sendProfile(v)
	sendPhase(v, "Fire", { fireId = fire.id, title = fire.title })
	saveSoon(v)
end

-- The fighter, but only while they sit at a fire.
local function resting(v: Visit?): Combat.Fighter?
	local f = if v then v.fighter else nil
	if v and v.phase == "Fire" and f and f.alive and f.state == "Rest" then
		return v.fighter
	end
	return nil
end

function Session.leaveFire(player: Player)
	local v = visits[player]
	local f = resting(v)
	if v and f then
		Combat.setMode(f, "Idle")
		sendPhase(v, "Play", { mode = v.mode })
		saveSoon(v)
	end
end

local function atFire(player: Player, arg: unknown): (Visit?, Combat.Fighter?, Types.Character?, string)
	local v = visits[player]
	local f = resting(v)
	if not v or not f or type(arg) ~= "string" or #arg > 40 or not RateLimit.allow(v.limiter, "Fire", os.clock(), 8, 12) then
		return nil, nil, nil, ""
	end
	return v, f, character(v), arg
end

function Session.raiseStat(player: Player, stat: unknown): boolean
	local v, f, c, name = atFire(player, stat)
	if not v or not f or not c or not Profiles.raiseStat(c, name) then
		return false
	end
	Combat.applyStats(f, c)
	Combat.restore(f)
	sendProfile(v)
	toast(v, "LevelUp", tostring(Rules.level(c.stats)))
	return true
end

function Session.upgradeWeapon(player: Player, weapon: unknown): boolean
	local v, f, c, id = atFire(player, weapon)
	if not v or not f or not c or not Profiles.upgradeWeapon(c, id) then
		return false
	end
	Combat.applyStats(f, c)
	sendProfile(v)
	return true
end

function Session.equipWeapon(player: Player, weapon: unknown): boolean
	local v, f, c, id = atFire(player, weapon)
	if not v or not f or not c or not Profiles.equipWeapon(c, id) then
		return false
	end
	Spawner.giveWeapon(f.model, id)
	Combat.applyStats(f, c)
	sendProfile(v)
	return true
end

function Session.travel(player: Player, target: unknown): boolean
	local v, f, c, id = atFire(player, target)
	if not v or not f or not c or not Profiles.hasFire(c, id) then
		return false
	end
	local fire = WorldMap.fire(id)
	if not fire then
		return false
	end
	c.lastFire = id
	Spawner.place(f, fire.stand)
	v.safe = f.root.Position
	resetTrack(v)
	sendProfile(v)
	sendPhase(v, "Fire", { fireId = id, title = fire.title })
	return true
end

-- Roblox hands queued events to the first listener only, so say the start again once all listen.
function Session.ready(player: Player)
	local v = visits[player]
	if v and v.handle and RateLimit.allow(v.limiter, "Ready", os.clock(), 1, 2) then
		sendProfile(v)
		if v.phase == "Menu" then
			sendPhase(v, "Menu")
		end
	end
end

function Session.setSetting(player: Player, key: unknown, value: unknown)
	local v = visits[player]
	if v and v.handle and type(key) == "string" and RateLimit.allow(v.limiter, "Setting", os.clock(), 20, 40) then
		Profiles.setSetting(v.handle.profile, key, value)
		sendProfile(v)
	end
end

function Session.action(player: Player, kind: unknown, direction: unknown, seq: unknown)
	local v = visits[player]
	if not v or type(kind) ~= "string" or type(seq) ~= "number" or seq ~= seq then
		return
	end
	if direction ~= nil then
		if typeof(direction) ~= "Vector3" then
			return
		end
		local d = direction :: Vector3
		if d.Magnitude ~= d.Magnitude or d.Magnitude > 2 then
			return
		end
	end
	local f = v.fighter
	-- Letting go must always arrive, or the guard would stay up.
	local release = kind == "BlockOff" or kind == "RunOff"
	local allowed = if release
		then RateLimit.allow(v.limiter, "Release", os.clock(), 30, 40)
		else RateLimit.allow(v.limiter, "Action", os.clock(), 20, 30)
	if not allowed or v.phase ~= "Play" or not f or not f.alive then
		if not release then
			Net.event("Reject"):FireClient(player, seq)
		end
		return
	end
	Combat.request(f, kind, seq)
end

EnemyAI.onSlain = function(_kind: string, amount: number, by: Player?)
	local v = if by then visits[by] else nil
	local c = if v then character(v) else nil
	if v and c and v.fighter and v.fighter.alive then
		Profiles.addToll(c, amount)
		sendProfile(v)
	end
end

BossAI.onSlain = function()
	endBossFight()
	for _, v in visits do
		local c, f = character(v), v.fighter
		if c and f and f.alive and v.phase == "Play" and BossAI.near(f.root.Position) then
			c.flags.hallvard = true
			c.weapons.Oar = c.weapons.Oar or 0
			Profiles.addToll(c, Config.Enemies.Hallvard.toll)
			sendProfile(v)
			toast(v, "WeaponFound", Config.Weapons.Oar.title)
			local life = v.life
			task.spawn(function()
				save(v)
			end)
			task.delay(Session.BossRest, function()
				if v.life == life and not v.gone then
					Session.playEnding(v)
				end
			end)
		end
	end
end

local function startBoss(v: Visit, f: Combat.Fighter, c: Types.Character)
	bossStarting = true
	local life = v.life
	task.spawn(function()
		local ok = true
		if not c.flags.bossIntro then
			Combat.setMode(f, "Scene")
			ok = playScene(v, "BossIntro")
			if ok then
				c.flags.bossIntro = true
				saveSoon(v)
				Combat.setMode(f, "Idle")
				sendPhase(v, "Play", { mode = v.mode })
			end
		end
		bossStarting = false
		if ok and v.life == life and f.alive then
			BossAI.engage()
			local model = BossAI.model()
			for _, other in visits do
				if other.phase == "Play" and not other.gone then
					Net.event("Boss"):FireClient(other.player, model, Config.Enemies.Hallvard.title)
				end
			end
		end
	end)
end

local function tick(v: Visit, now: number, dt: number)
	local h = v.handle
	if h and h.saving and now - v.lastSave > Config.AutosaveSeconds then
		saveSoon(v)
	end
	local f, c, track = v.fighter, character(v), v.track
	if not f or not f.alive or not c or not track then
		return
	end
	local p = f.root.Position
	if not MotionRules.check(track, p.X, p.Y, p.Z, dt) then
		f.root.AssemblyLinearVelocity = Vector3.zero
		f.root.CFrame = CFrame.new(track.x, track.y + 0.5, track.z) * f.root.CFrame.Rotation
		return
	end
	if v.phase == "Play" or v.phase == "Fire" then
		c.playSeconds += dt
	end
	if f.state == "Scene" then
		return
	end
	if p.Y < KILL_Y then
		Combat.kill(f, "the sea")
		return
	end

	local ground = WorldMap.ground(p, 40)
	if ground and ground.Y > Config.SeaLevel - 1 and p.Y - ground.Y < 5 then
		v.safe = p
		v.cold = 0
	elseif p.Y < 2 and (not ground or ground.Y < KILL_Y) then
		-- Swimming where the bottom is out of reach. The winter sea gives nobody long.
		if v.cold == 0 then
			toast(v, "ColdWater")
		end
		v.cold += dt
		if v.cold >= COLD_SECONDS then
			Combat.kill(f, "the sea")
			return
		end
	end

	if v.phase == "Play" and not bossStarting and not c.flags.hallvard and BossAI.waiting() and BossAI.inside(p) then
		startBoss(v, f, c)
	end
end

function Session.update()
	local now = os.clock()
	for _, v in table.clone(visits) do
		if now >= v.nextTick then
			local dt = math.min(3, TICK + now - v.nextTick)
			v.nextTick = now + TICK
			tick(v, now, dt)
		end
	end
end

function Session.join(player: Player)
	if visits[player] then
		return
	end
	local v: Visit = {
		player = player, limiter = RateLimit.new(), handle = nil, phase = "Loading", mode = nil,
		life = 0, fighter = nil, scene = nil, track = nil, safe = Vector3.zero, cold = 0,
		nextTick = 0, lastSave = os.clock(), gone = false,
	}
	visits[player] = v
	local handle = ProfileStore.load(player.UserId, function()
		return not v.gone
	end)
	if v.gone then
		if handle then
			ProfileStore.release(handle)
		end
		return
	end
	if not handle then
		player:Kick("Your saga is still open in another place. Wait a few minutes, then come back.")
		return
	end
	v.handle = handle
	v.lastSave = os.clock()
	sendProfile(v)
	sendPhase(v, "Menu")
end

-- Yields until the last save is through.
function Session.leave(player: Player)
	local v = visits[player]
	if not v then
		return
	end
	if not v.gone then
		v.gone = true
		v.life += 1
		despawn(v)
		DropToll.hide(player.UserId)
		if not anyoneFighting(v) then
			EnemyAI.clear()
			BossAI.remove()
		end
	end
	if v.handle then
		ProfileStore.release(v.handle)
	end
	if visits[player] == v then
		visits[player] = nil
	end
end

-- For BindToClose. Everyone at once, and never longer than the engine allows.
function Session.closeAll(seconds: number)
	local open = 0
	for player in table.clone(visits) do
		open += 1
		task.spawn(function()
			pcall(Session.leave, player)
			open -= 1
		end)
	end
	local ends = os.clock() + seconds
	while open > 0 and os.clock() < ends do
		task.wait(0.1)
	end
end

return Session
