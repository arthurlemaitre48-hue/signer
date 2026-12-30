--!strict
-- Every sound by name. A recording from AssetIds wins; otherwise a built-in file is bent into shape
-- with pitch, equaliser and a short envelope, so an axe and an oar do not sound the same.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local AssetIds: { [string]: string } = require(ReplicatedStorage.Saltgrave.AssetIds)
local Ambience = require(script.Parent.Ambience)

export type VolumeKind = "Master" | "Music" | "Voice" | "Effects"

type Layer = {
	file: string,
	volume: number,
	low: number, -- pitch range
	high: number,
	from: number?, -- seconds into the file
	length: number?, -- cut after this long, with a short fade
	attack: number?, -- fade in
	delay: number?,
	eq: { number }?, -- low, mid, high gain in dB
}
type Def = { near: number, far: number, layers: { Layer } }

local Sfx = {}

local FALL = "action_falling.ogg"
local STEP = "action_footsteps_plastic.mp3"
local GETUP = "action_get_up.mp3"
local LAND = "action_jump_land.mp3"
local SWIM = "action_swim.mp3"
local BOOM = "impact_explosion_03.mp3"
local WATER = "impact_water.mp3"
local TICK = "volume_slider.ogg"

local DEFS: { [string]: Def } = {
	axe_swing = { near = 8, far = 70, layers = {
		{ file = FALL, volume = 0.42, low = 2.1, high = 2.5, from = 0.4, length = 0.24, attack = 0.08, eq = { -18, 0, 3 } } } },
	swing_heavy = { near = 10, far = 100, layers = {
		{ file = FALL, volume = 0.6, low = 1.25, high = 1.45, from = 0.4, length = 0.4, attack = 0.14, eq = { -6, 2, -4 } } } },
	axe_hit = { near = 10, far = 100, layers = {
		{ file = LAND, volume = 0.75, low = 0.72, high = 0.84, eq = { 5, 1, -8 } },
		{ file = WATER, volume = 0.22, low = 1.5, high = 1.8, length = 0.3, eq = { 0, 2, -10 } } } },
	hit_heavy = { near = 12, far = 130, layers = {
		{ file = LAND, volume = 0.95, low = 0.55, high = 0.62, eq = { 8, 0, -10 } },
		{ file = BOOM, volume = 0.16, low = 1.7, high = 1.9, length = 0.4, eq = { 4, -4, -24 } },
		{ file = WATER, volume = 0.25, low = 1.2, high = 1.4, length = 0.4, eq = { 0, 2, -10 } } } },
	block = { near = 10, far = 100, layers = {
		{ file = LAND, volume = 0.7, low = 1.15, high = 1.3, eq = { 2, 6, -4 } },
		{ file = STEP, volume = 0.45, low = 0.55, high = 0.65, length = 0.12, eq = { 0, 6, -2 } } } },
	parry = { near = 14, far = 140, layers = {
		{ file = TICK, volume = 0.75, low = 1.9, high = 2.05, eq = { -20, 4, 8 } },
		{ file = LAND, volume = 0.6, low = 1.9, high = 2.1, eq = { -14, 4, 8 } },
		{ file = BOOM, volume = 0.1, low = 2.6, high = 2.8, length = 0.35, eq = { -12, 0, -8 } } } },
	guard_break = { near = 12, far = 130, layers = {
		{ file = LAND, volume = 0.9, low = 0.62, high = 0.68, eq = { 6, 4, -6 } },
		{ file = GETUP, volume = 0.45, low = 0.6, high = 0.66, delay = 0.05, eq = { 2, 2, -10 } } } },
	stagger = { near = 10, far = 80, layers = {
		{ file = GETUP, volume = 0.4, low = 0.75, high = 0.85, eq = { 2, 0, -10 } } } },
	step_snow = { near = 6, far = 45, layers = {
		{ file = STEP, volume = 0.24, low = 0.62, high = 0.78, length = 0.16, attack = 0.03, eq = { 2, -5, -16 } },
		{ file = SWIM, volume = 0.05, low = 2.6, high = 3.1, from = 0.1, length = 0.12, eq = { -30, 0, 4 } } } },
	step_wood = { near = 6, far = 55, layers = {
		{ file = STEP, volume = 0.36, low = 0.72, high = 0.84, length = 0.15, eq = { 5, 3, -12 } } } },
	step_stone = { near = 6, far = 50, layers = {
		{ file = STEP, volume = 0.26, low = 0.95, high = 1.08, length = 0.13, eq = { -2, 1, -5 } } } },
	step_water = { near = 6, far = 55, layers = {
		{ file = WATER, volume = 0.14, low = 1.5, high = 1.9, length = 0.35, eq = { -10, 0, -4 } } } },
	step_giant = { near = 14, far = 130, layers = {
		{ file = LAND, volume = 0.6, low = 0.42, high = 0.48, eq = { 9, -2, -18 } } } },
	dodge = { near = 8, far = 60, layers = {
		{ file = FALL, volume = 0.26, low = 1.6, high = 1.8, from = 0.4, length = 0.26, attack = 0.05, eq = { -14, 0, -4 } },
		{ file = LAND, volume = 0.24, low = 0.7, high = 0.8, delay = 0.27, eq = { 4, -2, -16 } } } },
	drink = { near = 6, far = 30, layers = {
		{ file = SWIM, volume = 0.22, low = 1.5, high = 1.6, length = 0.3, delay = 0.35, eq = { -4, 2, -14 } },
		{ file = SWIM, volume = 0.2, low = 1.35, high = 1.45, length = 0.35, delay = 0.72, eq = { -4, 2, -14 } } } },
	fire_light = { near = 12, far = 80, layers = {
		{ file = FALL, volume = 0.5, low = 0.8, high = 0.9, length = 1.4, attack = 0.25, eq = { 6, 0, -8 } },
		{ file = BOOM, volume = 0.1, low = 0.6, high = 0.7, length = 1.4, attack = 0.1, eq = { 6, -8, -30 } } } },
	toll_gain = { near = 10, far = 40, layers = {
		{ file = TICK, volume = 0.28, low = 2.3, high = 2.4, eq = { -24, 0, 2 } },
		{ file = TICK, volume = 0.22, low = 2.85, high = 2.95, delay = 0.07, eq = { -24, 0, 2 } } } },
	toll_lost = { near = 10, far = 40, layers = {
		{ file = TICK, volume = 0.35, low = 0.95, high = 1, eq = { 0, 0, -10 } },
		{ file = WATER, volume = 0.22, low = 0.6, high = 0.65, delay = 0.25, eq = { 4, -4, -20 } } } },
	death = { near = 20, far = 200, layers = {
		{ file = BOOM, volume = 0.4, low = 0.32, high = 0.34, attack = 0.05, eq = { 8, -8, -36 } },
		{ file = SWIM, volume = 0.3, low = 0.4, high = 0.42, delay = 0.5, eq = { 4, -4, -24 } } } },
	boss_roar = { near = 40, far = 300, layers = {
		{ file = FALL, volume = 0.9, low = 0.34, high = 0.36, length = 2.8, attack = 0.7, eq = { 8, 4, -18 } },
		{ file = BOOM, volume = 0.35, low = 0.24, high = 0.26, length = 3, attack = 0.3, eq = { 8, -6, -36 } } } },
	frost_ring = { near = 24, far = 200, layers = {
		{ file = BOOM, volume = 0.5, low = 0.7, high = 0.75, eq = { 6, -4, -14 } },
		{ file = LAND, volume = 0.4, low = 2.2, high = 2.4, eq = { -24, 0, 6 } } } },
	slam = { near = 20, far = 180, layers = {
		{ file = BOOM, volume = 0.45, low = 0.85, high = 0.95, length = 1.2, eq = { 8, -4, -26 } },
		{ file = LAND, volume = 0.8, low = 0.4, high = 0.45, eq = { 8, 0, -14 } } } },
	-- Iron links over stone: many small knocks, none of them clean.
	chain_drag = { near = 14, far = 120, layers = {
		{ file = STEP, volume = 0.5, low = 1.5, high = 1.6, length = 0.5, eq = { -14, 4, 5 } },
		{ file = TICK, volume = 0.3, low = 0.8, high = 0.9, delay = 0.12, eq = { -16, 4, 4 } },
		{ file = TICK, volume = 0.32, low = 0.95, high = 1.05, delay = 0.24, eq = { -16, 4, 4 } },
		{ file = SWIM, volume = 0.2, low = 0.8, high = 0.9, length = 0.7, attack = 0.1, eq = { 2, 2, -10 } } } },
	chain_swing = { near = 14, far = 110, layers = {
		{ file = TICK, volume = 0.28, low = 1.15, high = 1.3, eq = { -18, 3, 5 } },
		{ file = TICK, volume = 0.22, low = 1.4, high = 1.55, delay = 0.09, eq = { -18, 3, 5 } } } },
	basket_catch = { near = 24, far = 200, layers = {
		{ file = FALL, volume = 0.75, low = 0.7, high = 0.78, length = 1.8, attack = 0.2, eq = { 7, 0, -6 } },
		{ file = BOOM, volume = 0.22, low = 0.5, high = 0.55, length = 1.6, attack = 0.08, eq = { 6, -8, -28 } } } },
	ember_ring = { near = 24, far = 200, layers = {
		{ file = BOOM, volume = 0.45, low = 0.55, high = 0.6, eq = { 8, -4, -20 } },
		{ file = FALL, volume = 0.5, low = 0.9, high = 1, length = 1, attack = 0.05, eq = { 2, 2, -4 } } } },
	steam = { near = 8, far = 60, layers = {
		{ file = FALL, volume = 0.24, low = 2.6, high = 2.9, length = 0.45, attack = 0.04, eq = { -26, -2, 5 } } } },
	gate_timber = { near = 20, far = 180, layers = {
		{ file = GETUP, volume = 0.7, low = 0.34, high = 0.38, eq = { 6, 4, -12 } },
		{ file = LAND, volume = 0.8, low = 0.42, high = 0.46, delay = 2.3, eq = { 9, 0, -14 } } } },
	ui_hover = { near = 10, far = 40, layers = {
		{ file = STEP, volume = 0.1, low = 1.25, high = 1.35, length = 0.06, eq = { -6, 0, -12 } } } },
	ui_press = { near = 10, far = 40, layers = {
		{ file = LAND, volume = 0.32, low = 1.25, high = 1.3, eq = { 3, 2, -14 } } } },
	ui_back = { near = 10, far = 40, layers = {
		{ file = LAND, volume = 0.24, low = 0.92, high = 0.96, eq = { 3, 0, -18 } } } },
	level_up = { near = 10, far = 40, layers = {
		{ file = TICK, volume = 0.35, low = 1.2, high = 1.2, eq = { -10, 2, 0 } },
		{ file = TICK, volume = 0.3, low = 1.5, high = 1.5, delay = 0.16, eq = { -10, 2, 0 } },
		{ file = BOOM, volume = 0.14, low = 0.4, high = 0.4, attack = 0.2, eq = { 6, -6, -36 } } } },
	scene_wave = { near = 10, far = 60, layers = {
		{ file = SWIM, volume = 0.35, low = 0.42, high = 0.5, attack = 0.6, length = 3.2, eq = { 2, -3, -14 } },
		{ file = WATER, volume = 0.2, low = 0.5, high = 0.56, delay = 0.5, eq = { 2, -4, -18 } } } },
	splash = { near = 10, far = 90, layers = {
		{ file = WATER, volume = 0.35, low = 0.9, high = 1.1, eq = { 0, 0, -6 } } } },
}

-- Names that share a recording once there are recordings: key, pitch.
local SHARED: { [string]: { key: string, pitch: number } } = {
	swing_heavy = { key = "axe_swing", pitch = 0.72 },
	hit_heavy = { key = "axe_hit", pitch = 0.8 },
	step_stone = { key = "step_wood", pitch = 1.15 },
	step_giant = { key = "step_snow", pitch = 0.6 },
}
local STEPS = 3 -- step_snow1 .. step_snow3

-- The recording for a name and the pitch to play it at, or nil to use the built-in layers.
local function recording(name: string): (string?, number)
	local shared = SHARED[name]
	local key = if shared then shared.key else name
	local pitch = if shared then shared.pitch else 1
	local id = AssetIds["sfx/" .. key]
	if not id and key == "step_snow" then
		id = AssetIds[`sfx/step_snow{math.random(STEPS)}`]
	end
	return id, pitch
end

local groups: { [string]: SoundGroup } = {}

local function group(name: string, parent: Instance): SoundGroup
	local g = parent:FindFirstChild(name)
	if not g or not g:IsA("SoundGroup") then
		local new = Instance.new("SoundGroup")
		new.Name = name
		new.Volume = 1
		new.Parent = parent
		groups[name] = new
		return new
	end
	groups[name] = g
	return g
end

local master = group("Master", SoundService)
group("Music", master)
group("Voice", master)
local effects = group("Effects", master)

function Sfx.group(kind: VolumeKind): SoundGroup
	return groups[kind]
end

function Sfx.setVolume(kind: string, value: number)
	local g = groups[kind]
	if g and value == value then
		g.Volume = math.clamp(value, 0, 1)
	end
end

function Sfx.file(name: string): string
	return "rbxasset://sounds/" .. name
end

-- Pool. A sound dies with the part it sits on, so a dead one is simply replaced.
local MAX = 48
local idle: { Sound } = {}
local busy: { [Sound]: number } = {} -- ticket of the current use
local count = 0
local ticket = 0

local function take(): Sound?
	while #idle > 0 do
		local s = table.remove(idle)
		if s and s.Parent == SoundService then
			return s
		end
		count -= 1
	end
	if count >= MAX then
		return nil
	end
	count += 1
	local s = Instance.new("Sound")
	s.Name = "SaltgraveSound"
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.SoundGroup = effects
	local eq = Instance.new("EqualizerSoundEffect")
	eq.Parent = s
	s.Parent = SoundService
	return s
end

local function give(s: Sound, mine: number)
	if busy[s] ~= mine then
		return
	end
	busy[s] = nil
	s:Stop()
	-- Setting the parent of a destroyed sound throws; that one is gone.
	if pcall(function()
		s.Parent = SoundService
	end) then
		table.insert(idle, s)
	else
		count -= 1
	end
end

local function run(def: Def, layer: Layer, id: string?, idPitch: number, at: BasePart?, gain: number)
	local s = take()
	if not s then
		return
	end
	ticket += 1
	local mine = ticket
	busy[s] = mine
	local pitch = layer.low + math.random() * (layer.high - layer.low)
	local eq = s:FindFirstChildOfClass("EqualizerSoundEffect")
	if id then
		pitch = idPitch * (0.96 + math.random() * 0.08)
	end
	if eq then
		local bands = if id then nil else layer.eq
		eq.Enabled = bands ~= nil
		if bands then
			eq.LowGain, eq.MidGain, eq.HighGain = bands[1], bands[2], bands[3]
		end
	end
	s.SoundId = id or Sfx.file(layer.file)
	s.PlaybackSpeed = pitch
	s.RollOffMinDistance, s.RollOffMaxDistance = def.near, def.far
	s.Parent = if at and at:IsDescendantOf(workspace) then at else SoundService
	local volume = (if id then 0.8 else layer.volume) * gain
	local attack = if id then nil else layer.attack
	s.Volume = if attack then 0 else volume
	s.TimePosition = if id then 0 else layer.from or 0
	s:Play()
	if attack then
		TweenService:Create(s, TweenInfo.new(attack), { Volume = volume }):Play()
	end
	local length = if id then nil else layer.length
	if length then
		task.wait(math.max(length - 0.06, 0.02))
		if busy[s] == mine then
			TweenService:Create(s, TweenInfo.new(0.09), { Volume = 0 }):Play()
			task.wait(0.1)
		end
	else
		local limit = os.clock() + 8
		task.wait(0.15)
		while busy[s] == mine and s.Playing and os.clock() < limit do
			task.wait(0.1)
		end
	end
	give(s, mine)
end

local unknown: { [string]: boolean } = {}
local lastAt: { [string]: number } = {}

-- gain is optional: quieter copies for distant or repeated things.
function Sfx.play(name: string, at: BasePart?, gain: number?)
	local def = DEFS[name]
	if not def then
		if not unknown[name] then
			unknown[name] = true
			warn(`[Saltgrave] no sound called {name}`)
		end
		return
	end
	-- Two of the same in one frame only makes it louder, not better.
	local now = os.clock()
	if now - (lastAt[name] or 0) < 0.03 then
		return
	end
	lastAt[name] = now
	local id, pitch = recording(name)
	for i, layer in def.layers do
		if id and i > 1 then
			break
		end
		if layer.delay and not id then
			task.delay(layer.delay, run, def, layer, nil, 1, at, gain or 1)
		else
			task.spawn(run, def, layer, id, pitch, at, gain or 1)
		end
	end
end

-- For a sound at a place where nothing stands.
function Sfx.playAt(name: string, position: Vector3, gain: number?)
	local spot = Instance.new("Part")
	spot.Name = "SoundSpot"
	spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch = true, false, false, false
	spot.Transparency = 1
	spot.Size = Vector3.one * 0.05
	spot.Position = position
	spot.Parent = workspace
	Sfx.play(name, spot, gain)
	Debris:AddItem(spot, 6)
end

function Sfx.startAmbience()
	Ambience.start({ play = Sfx.play, group = Sfx.group, file = Sfx.file })
end

return Sfx
