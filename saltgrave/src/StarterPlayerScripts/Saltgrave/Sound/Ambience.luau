--!strict
-- Wind that leans and lets go, a sea that comes in sets, fires you can hear before you see them,
-- and music that only speaks when it must. Also the small sounds that mark toll, levels and death.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Saltgrave
local AssetIds: { [string]: string } = require(Shared.AssetIds)
local Net = require(Shared.Net)
local Types = require(Shared.Types)

local Ambience = {}

local started = false

-- Handed in by Sfx, which starts this module.
export type Kit = {
	play: (name: string, at: BasePart?, gain: number?) -> (),
	group: (kind: "Master" | "Music" | "Voice" | "Effects") -> SoundGroup,
	file: (name: string) -> string,
}

type Bed = { sound: Sound, volume: number, pitch: number, seed: number, sway: number, sea: boolean }

local WIND = "action_falling.ogg"

-- A looping sound: the recording if there is one, else the wind bent into something like it.
local function loop(kit: Kit, name: string, key: string, pitch: number, bands: { number }, group: SoundGroup, parent: Instance): (Sound, boolean)
	local s = Instance.new("Sound")
	s.Name = name
	local id = AssetIds[key]
	s.SoundId = id or kit.file(WIND)
	s.Looped = true
	s.PlaybackSpeed = if id then 1 else pitch
	s.Volume = 0
	s.SoundGroup = group
	if not id then
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain, eq.MidGain, eq.HighGain = bands[1], bands[2], bands[3]
		eq.Parent = s
	end
	s.Parent = parent
	return s, id ~= nil
end

local function shore(): number
	-- 1 at the waterline, less on the cliffs. The sea lies toward -Z.
	local camera = Workspace.CurrentCamera
	if not camera then
		return 0.6
	end
	local at = camera.CFrame.Position
	return math.clamp(1 - math.max(at.Y - 6, 0) / 60, 0.25, 1) * math.clamp(1 - math.max(at.Z, 0) / 260, 0.35, 1)
end

local function startBeds(kit: Kit): boolean
	local effects = kit.group("Effects")
	local beds: { Bed } = {}
	local function bed(name: string, key: string, volume: number, recorded: number, pitch: number, bands: { number }, seed: number, sway: number, sea: boolean): boolean
		local s, real = loop(kit, name, key, pitch, bands, effects, SoundService)
		table.insert(beds, { sound = s, volume = if real then recorded else volume, pitch = s.PlaybackSpeed, seed = seed, sway = if real then sway * 0.4 else sway, sea = sea })
		s:Play()
		return real
	end
	-- Two winds at uneven speeds never line up, so no loop is heard.
	bed("WindLow", "sfx/wind_loop", 0.24, 0.5, 0.31, { 4, -2, -22 }, 3, 0.05, false)
	bed("WindHigh", "sfx/wind_high_loop", 0.08, 0.2, 0.57, { -14, 0, -10 }, 71, 0.12, false)
	local realSea = bed("Sea", "sfx/sea_loop", 0.12, 0.55, 0.19, { 6, -6, -34 }, 140, 0.02, true)

	local clock = 0
	RunService.Heartbeat:Connect(function(dt)
		clock += dt
		local ease = 1 - math.exp(-1.2 * dt)
		for _, b in beds do
			local gust = 0.68 + 0.42 * math.noise(clock * 0.11, b.seed) + 0.2 * math.noise(clock * 0.43, b.seed + 9)
			local want = b.volume * math.max(gust, 0.12) * (if b.sea then shore() else 1)
			b.sound.Volume += (want - b.sound.Volume) * ease
			b.sound.PlaybackSpeed = b.pitch * (1 + b.sway * 2 * math.noise(clock * 0.17, b.seed + 30))
		end
	end)
	return realSea
end

local function startFires(kit: Kit)
	local light: (Instance) -> ()
	function light(inst: Instance)
		local hearth = if inst:IsA("Model") then inst.PrimaryPart else nil
		if not hearth and inst:IsA("Model") then
			-- A world that has just been opened arrives piece by piece.
			task.delay(1, function()
				if inst.Parent and inst.PrimaryPart then
					light(inst)
				end
			end)
		end
		if hearth and not hearth:FindFirstChild("FireLoop") then
			local s, real = loop(kit, "FireLoop", "sfx/fire_loop", 0.85, { -2, -2, -6 }, kit.group("Effects"), hearth)
			s.RollOffMode = Enum.RollOffMode.InverseTapered
			s.RollOffMinDistance, s.RollOffMaxDistance = 5, 60
			s.Volume = if real then 0.7 else 0.12
			s:Play()
		end
	end
	CollectionService:GetInstanceAddedSignal("Shorefire"):Connect(light)
	for _, inst in CollectionService:GetTagged("Shorefire") do
		light(inst)
	end
end

local function startMusic(kit: Kit)
	local music = kit.group("Music")
	local tracks: { [string]: { sound: Sound, volume: number } } = {}
	local function track(name: string, key: string, volume: number)
		if AssetIds[key] then
			local s = loop(kit, "Music" .. name, key, 1, {}, music, SoundService)
			tracks[name] = { sound = s, volume = volume }
		end
	end
	track("menu", "music/menu_theme", 0.5)
	track("boss", "music/boss_theme", 0.6)
	track("ending", "music/ending_theme", 0.55)
	if tracks.ending then
		tracks.ending.sound.Looped = false
	end
	if not tracks.boss then
		-- No drums yet. A note too low to be a note.
		local s = loop(kit, "MusicBoss", "music/boss_theme", 0.13, { 9, -8, -46 }, music, SoundService)
		tracks.boss = { sound = s, volume = 0.4 }
	end

	local phase, fighting, ending = "Menu", false, false
	Net.event("Phase").OnClientEvent:Connect(function(name: unknown)
		if typeof(name) == "string" then
			phase = name
			if name == "Menu" then
				fighting, ending = false, false
			elseif name == "Dead" then
				kit.play("death")
			end
		end
	end)
	Net.event("Boss").OnClientEvent:Connect(function(model: unknown)
		fighting = typeof(model) == "Instance"
		if fighting then
			kit.play("boss_roar", if typeof(model) == "Instance" and model:IsA("Model") then model.PrimaryPart else nil)
		end
	end)
	Workspace:GetAttributeChangedSignal("Chapter"):Connect(function()
		fighting, ending = false, false
	end)
	Net.event("PlayScene").OnClientEvent:Connect(function(id: unknown)
		phase = "Scene"
		if id == "Ending" or id == "Ending2" then
			ending = true
			local t = tracks.ending
			if t then
				t.sound.TimePosition = 0
				t.sound:Play()
			end
		end
	end)
	RunService.Heartbeat:Connect(function(dt)
		local want = if fighting and phase ~= "Dead" then "boss" elseif ending then "ending" elseif phase == "Menu" then "menu" else ""
		for name, t in tracks do
			local on = name == want
			if on and not t.sound.Playing and t.sound.Looped then
				t.sound:Play()
			end
			local goal = if on then t.volume else 0
			t.sound.Volume += (goal - t.sound.Volume) * (1 - math.exp(-(if on then 0.9 else 1.4) * dt))
			if not on and t.sound.Volume < 0.004 and t.sound.Playing then
				t.sound:Stop()
			end
		end
	end)
end

-- Toll, levels and lost toll are heard from the profile, so no other module has to remember them.
local function startCues(kit: Kit)
	local name, toll, level = "", 0, 0
	Net.event("Profile").OnClientEvent:Connect(function(view: Types.ProfileView)
		local c = view.character
		if c then
			if c.name == name then
				if view.level > level then
					kit.play("level_up")
				elseif c.toll > toll then
					kit.play("toll_gain")
				elseif c.toll == 0 and toll > 0 and c.dropped and view.level == level then
					kit.play("toll_lost")
				end
			end
			name, toll, level = c.name, c.toll, view.level
		else
			name = ""
		end
	end)
	Net.event("Toast").OnClientEvent:Connect(function(key: unknown)
		if key == "FireLit" then
			kit.play("fire_light")
		end
	end)
end

function Ambience.start(kit: Kit)
	if started then
		return
	end
	started = true
	startMusic(kit)
	startCues(kit)
	startFires(kit)
	local realSea = startBeds(kit)

	-- Waves close by: long gaps, then two or three together.
	task.spawn(function()
		while true do
			for _ = 1, math.random(1, 3) do
				kit.play("scene_wave", nil, (0.3 + math.random() * 0.4) * shore() * (if realSea then 0.5 else 1))
				task.wait(1.8 + math.random() * 1.6)
			end
			task.wait(3 + math.random() * 5)
		end
	end)
end

return Ambience
