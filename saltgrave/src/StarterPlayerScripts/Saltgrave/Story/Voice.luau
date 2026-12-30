--!strict
-- Spoken lines. In order of preference: a real recording from AssetIds, Roblox text-to-speech,
-- a soft wordless murmur. Subtitles never depend on any of them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Saltgrave")
local AssetIds = require(Shared.AssetIds)

export type Line = { speaker: string?, text: string, key: string? }

type Style = { voice: string, pitch: number, speed: number }
type Clip = { tts: AudioTextToSpeech, wire: Wire, state: "Waiting" | "Loading" | "Ready" | "Failed" }

local MAX_CHARS = 300
-- Roblox allows 1 + 6 per player each minute for the whole experience. A refused request costs a line
-- its voice, so one player alone stays inside the limit. With many servers some lines will be murmured.
local REQUESTS = 7
local WINDOW = 62
local LOAD_TIMEOUT = 12
local START_WAIT = 0.7 -- a line may start this late to get its voice

-- VoiceIds: create.roblox.com/docs/audio/objects, "List of artificial voices".
local STYLES: { [string]: Style } = {
	Narrator = { voice = "1", pitch = -2, speed = 0.88 },
	Ylva = { voice = "2", pitch = -3, speed = 0.88 },
	Hallvard = { voice = "7", pitch = -6, speed = 0.78 },
	Asgrim = { voice = "5", pitch = -3, speed = 0.82 },
	Thyra = { voice = "4", pitch = -2, speed = 0.86 },
	Orm = { voice = "3", pitch = -1, speed = 0.95 },
	Aud = { voice = "6", pitch = -1, speed = 0.9 },
	Signe = { voice = "4", pitch = 0, speed = 0.92 },
	Rower = { voice = "3", pitch = -5, speed = 0.75 },
	["Shield-Rower"] = { voice = "5", pitch = -7, speed = 0.75 },
}
-- Ferrymen after Ylva. The name picks one, so a person always sounds the same.
local OTHERS: { Style } = {
	{ voice = "1", pitch = 0, speed = 0.9 },
	{ voice = "8", pitch = -2, speed = 0.88 },
	{ voice = "7", pitch = -1, speed = 0.9 },
	{ voice = "2", pitch = 0, speed = 0.86 },
}

local Voice = {}

local volume = 0.8
local clips: { [string]: Clip } = {}
local queue: { string } = {}
local pumping = false
local requests: { number } = {}
local playing: Clip? = nil
local sound: Sound? = nil
local murmurToken = 0
local holder: Folder? = nil
local output: AudioDeviceOutput? = nil

local function styleFor(speaker: string?): Style
	if not speaker then
		return STYLES.Narrator
	end
	local s = STYLES[speaker]
	if s then
		return s
	end
	local sum = 0
	for i = 1, #speaker do
		sum += string.byte(speaker, i) * i
	end
	return OTHERS[sum % #OTHERS + 1]
end

local function idOf(speaker: string?, text: string): string
	return (speaker or "") .. "|" .. text
end

local function root(): (Folder, AudioDeviceOutput)
	local h, o = holder, output
	if h and o then
		return h, o
	end
	local folder = Instance.new("Folder")
	folder.Name = "SaltgraveVoice"
	local out = Instance.new("AudioDeviceOutput")
	out.Player = Players.LocalPlayer
	out.Parent = folder
	folder.Parent = SoundService
	holder, output = folder, out
	return folder, out
end

-- Seconds until a request may be sent; 0 means now.
local function requestDelay(keepFree: number): number
	local now = os.clock()
	while requests[1] and now - requests[1] > WINDOW do
		table.remove(requests, 1)
	end
	local allowed = REQUESTS / math.max(1, #Players:GetPlayers()) - keepFree
	if #requests < allowed then
		return 0
	end
	return if not requests[1] then WINDOW else math.max(0.1, WINDOW - (now - requests[1]))
end

local function makeClip(speaker: string?, text: string): Clip
	local folder, out = root()
	local style = styleFor(speaker)
	local tts = Instance.new("AudioTextToSpeech")
	tts.AutoLocalize = false -- the subtitles are English, the voice must match them
	tts.VoiceId = style.voice
	tts.Pitch = style.pitch
	tts.Speed = style.speed
	tts.Text = text
	tts.Volume = volume
	local wire = Instance.new("Wire")
	wire.SourceInstance = tts
	wire.TargetInstance = out
	wire.Parent = tts
	tts.Parent = folder
	return { tts = tts, wire = wire, state = "Waiting" }
end

local function loadClip(clip: Clip)
	clip.state = "Loading"
	table.insert(requests, os.clock())
	task.spawn(function()
		local ok, status = pcall(function()
			return clip.tts:LoadAsync()
		end)
		if clip.state == "Loading" then
			clip.state = if ok and status == Enum.AssetFetchStatus.Success then "Ready" else "Failed"
		end
	end)
	task.delay(LOAD_TIMEOUT, function()
		if clip.state == "Loading" then
			clip.state = "Failed"
		end
	end)
end

local function pump()
	if pumping then
		return
	end
	pumping = true
	task.spawn(function()
		while #queue > 0 do
			local wait = requestDelay(0)
			if wait > 0 then
				task.wait(math.min(wait, 1))
			else
				local clip = clips[table.remove(queue, 1) :: string]
				if clip and clip.state == "Waiting" then
					loadClip(clip)
					task.wait(0.35) -- the client throttle is four a second
				end
			end
		end
		pumping = false
	end)
end

local function recording(key: string?): string?
	local id = if key then AssetIds[key] else nil
	if not id or id == "" then
		return nil
	end
	return if string.match(id, "^%d+$") then "rbxassetid://" .. id else id
end

local function playRecording(id: string): number?
	local ours = murmurToken
	local s = Instance.new("Sound")
	s.Name = "Line"
	s.SoundId = id
	s.Volume = volume
	s.Parent = root()
	local limit = os.clock() + START_WAIT
	while not s.IsLoaded and os.clock() < limit do
		task.wait()
	end
	if not s.IsLoaded or murmurToken ~= ours then
		s:Destroy()
		return nil
	end
	sound = s
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
	return s.TimeLength
end

-- Words we cannot say, only the breath of them: one low knock for each syllable.
local function murmur(speaker: string?, text: string, seconds: number)
	if volume <= 0 then
		return
	end
	murmurToken += 1
	local mine = murmurToken
	local style = styleFor(speaker)
	local base = 0.42 * 2 ^ (style.pitch / 12)
	local rng = Random.new(#text)
	local folder = root()
	task.spawn(function()
		local beats: { number } = {} -- rest before each syllable
		local rest = 0
		for a, b in string.gmatch(text, "([%w']+)([^%w']*)") do
			local word, tail = a :: string, b :: string
			local n = 0
			for _ in string.gmatch(word, "[aeiouyAEIOUY]+") do
				n += 1
			end
			for i = 1, math.max(1, n) do
				table.insert(beats, if i == 1 then rest else 0)
			end
			rest = if string.find(tail, "[%.%?!]") then 3 elseif string.find(tail, ",") then 1.5 else 0.4
		end
		local units = 0
		for _, b in beats do
			units += 1 + b
		end
		local unit = math.clamp(seconds / math.max(1, units), 0.05, 0.16)
		for _, b in beats do
			task.wait(unit * b)
			if murmurToken ~= mine then
				return
			end
			local s = Instance.new("Sound")
			s.SoundId = "rbxasset://sounds/volume_slider.ogg"
			s.PlaybackSpeed = base * rng:NextNumber(0.88, 1.14)
			s.Volume = volume * rng:NextNumber(0.07, 0.13)
			local soft = Instance.new("EqualizerSoundEffect")
			soft.HighGain = -40
			soft.MidGain = -6
			soft.LowGain = 4
			soft.Parent = s
			s.Parent = folder
			s:Play()
			task.delay(1.5, function()
				s:Destroy()
			end)
			task.wait(unit)
		end
	end)
end

local function playClip(clip: Clip): number?
	local ok = pcall(function()
		clip.tts.Volume = volume
		clip.tts.TimePosition = 0
		clip.tts:Play()
	end)
	if not ok then
		return nil
	end
	playing = clip
	local length = clip.tts.TimeLength
	return if length > 0 then length else nil
end

-- Master and Voice from the saved settings.
function Voice.setVolume(settings: { [string]: number })
	local function get(key: string, default: number): number
		local v = settings[key]
		return if type(v) == "number" and v == v then math.clamp(v, 0, 1) else default
	end
	volume = get("Master", 1) * get("Voice", 0.8)
	local p, s = playing, sound
	if p then
		p.tts.Volume = volume
	end
	if s then
		s.Volume = volume
	end
end

-- Fetch these lines ahead of time, slowly. Replaces what an earlier call was still waiting for.
function Voice.prepare(lines: { Line })
	for _, id in queue do
		local clip = clips[id]
		if clip and clip.state == "Waiting" then
			clip.tts:Destroy()
			clips[id] = nil
		end
	end
	table.clear(queue)
	for _, line in lines do
		local id = idOf(line.speaker, line.text)
		if not clips[id] and not recording(line.key) and Voice.canSay(line.text) then
			clips[id] = makeClip(line.speaker, line.text)
			table.insert(queue, id)
		end
	end
	pump()
end

function Voice.canSay(text: string): boolean
	return (utf8.len(text) or #text) <= MAX_CHARS
end

-- Says a line. Returns how long the voice takes, or nil when there is only a murmur or silence.
-- Waits a moment (START_WAIT at most) for a voice that is almost there.
function Voice.speak(speaker: string?, text: string, key: string?): number?
	Voice.stop()
	local ours = murmurToken
	local id = recording(key)
	if id then
		local length = playRecording(id)
		if length or murmurToken ~= ours then
			return length
		end
	end
	local clipId = idOf(speaker, text)
	local clip = clips[clipId]
	if not clip and Voice.canSay(text) and volume > 0 and requestDelay(0) == 0 then
		local fresh = makeClip(speaker, text)
		clips[clipId] = fresh
		loadClip(fresh)
		clip = fresh
	end
	if clip then
		local limit = os.clock() + START_WAIT
		while clip.state == "Loading" and os.clock() < limit do
			task.wait()
		end
		if murmurToken ~= ours then
			return nil -- stopped while we waited
		end
		if clip.state == "Ready" then
			local length = playClip(clip)
			if length then
				return length
			end
		end
	end
	murmur(speaker, text, (utf8.len(text) or #text) / 15)
	return nil
end

-- A line outside scenes. It never takes a request that a scene is waiting for, and it is silent rather than murmured.
function Voice.whisper(speaker: string?, text: string)
	if #queue > 0 or volume <= 0 or not Voice.canSay(text) or requestDelay(3) > 0 then
		return
	end
	Voice.stop()
	local ours = murmurToken
	local clip = makeClip(speaker, text)
	loadClip(clip)
	task.spawn(function()
		local limit = os.clock() + 1.5
		while clip.state == "Loading" and os.clock() < limit do
			task.wait()
		end
		local length = if clip.state == "Ready" and murmurToken == ours then playClip(clip) else nil
		task.wait((length or 0) + 1)
		if playing == clip then
			playing = nil
		end
		clip.tts:Destroy()
	end)
end

function Voice.stop()
	murmurToken += 1
	local p, s = playing, sound
	playing, sound = nil, nil
	if p then
		pcall(function()
			p.tts:Pause()
		end)
	end
	if s then
		s:Destroy()
	end
end

-- Forget lines that will not be said again.
function Voice.release(lines: { Line })
	for _, line in lines do
		local id = idOf(line.speaker, line.text)
		local clip = clips[id]
		if clip then
			clips[id] = nil
			clip.tts:Destroy()
		end
	end
end

return Voice
