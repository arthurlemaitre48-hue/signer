--!strict
-- One talk at a time: the two of them, their words, and what she decides.
-- Whatever happens, the server hears TalkDone once for each PlayTalk and the player gets control back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Saltgrave")
local Net = require(Shared.Net)
local Scenes = require(Shared.Content.Scenes)
local Talks = require(Shared.Content.Talks)
local Timing = require(Shared.Content.Timing)
local Types = require(Shared.Types)
local PlayController = require(script.Parent.Parent.Play.PlayController)
local UiRoot = require(script.Parent.Parent.Ui.UiRoot)
local Actors = require(script.Parent.Actors)
local Folk = require(script.Parent.Folk)
local Lens = require(script.Parent.Lens)
local Lore = require(script.Parent.Lore)
local SceneDirector = require(script.Parent.SceneDirector)
local Voice = require(script.Parent.Voice)

local TalkDirector = {}

local BIND = "SaltgraveTalk"
local FOV = 44
local APART = 5.5 -- studs between the two of them
local DEAF = 0.3 -- a press this soon after a line began was meant for the one before
local LIMIT = 138 -- the server stops waiting at 150

type Run = { stop: boolean, press: number, finish: number }

local running: Run? = nil
local phase = ""
local flags: Talks.Flags = {}
local who, before = "Ylva", "Ylva"
local generation = 1
local shake = 1

local function fill(text: string): string
	return Scenes.fill(text, who, before)
end

local function over(run: Run): boolean
	return run.stop or os.clock() > run.finish
end

-- Waits; a press ends it early when `can` says so. Never longer than the talk may last.
local function rest(run: Run, seconds: number, can: boolean)
	local from = os.clock()
	while not over(run) and os.clock() < from + seconds do
		if can and run.press > from + DEAF then
			return
		end
		RunService.Heartbeat:Wait()
	end
end

local function speakTurn(model: Model?, on: boolean)
	if model then
		model:SetAttribute("Speaking", on)
		model:SetAttribute("ActorPose", if on then "Talk" else "Listen")
	end
end

type Pair = { host: Model?, guest: Model? }

local function sayLines(run: Run, talk: Types.Talk, lines: { Types.SceneLine }, pair: Pair, look: (Model?) -> ())
	for i, line in lines do
		if over(run) then
			return
		end
		local speaker = if line.speaker then fill(line.speaker) else nil
		local text = fill(line.text)
		local isHost = line.speaker == talk.speaker
		local ok, spoken = pcall(Voice.speak, speaker, text, Talks.voiceKey(line))
		if over(run) then
			return
		end
		speakTurn(pair.host, isHost)
		speakTurn(pair.guest, not isHost)
		look(if isHost then pair.host else pair.guest)
		UiRoot.subtitle(speaker, text)
		rest(run, if ok and spoken then math.max(line.seconds, math.min(spoken, 20) + 0.6) else line.seconds, true)
		Voice.stop()
		speakTurn(pair.host, false)
		speakTurn(pair.guest, false)
		-- The last line stays up until the question is there.
		if i < #lines then
			UiRoot.subtitle(nil, nil)
			rest(run, Timing.Gap * 0.6, false)
		end
	end
	UiRoot.subtitle(nil, nil)
end

local function ask(run: Run, talk: Types.Talk): string?
	local answer: string? = nil
	UiRoot.setNextHint(false)
	UiRoot.choose(talk.choices, function(id)
		answer = id
	end)
	while not answer and not over(run) do
		RunService.Heartbeat:Wait()
	end
	UiRoot.closeChoice()
	return if run.stop then nil else answer
end

-- Where the visitor stands: in front of the host, looking at them, on the ground.
local function guestPlace(marker: BasePart): CFrame
	local at = marker.CFrame * CFrame.new(0, 0, -APART)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.RespectCanCollide = true
	params.IgnoreWater = true
	local solid: { Instance } = { Workspace.Terrain }
	local world = Workspace:FindFirstChild("World")
	local props = world and world:FindFirstChild("Props")
	if props then
		table.insert(solid, props)
	end
	params.FilterDescendantsInstances = solid
	local hit = Workspace:Raycast(at.Position + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), params)
	local foot = Vector3.new(at.X, if hit then hit.Position.Y else marker.Position.Y, at.Z)
	return CFrame.lookAt(foot, Vector3.new(marker.Position.X, foot.Y, marker.Position.Z))
end

-- Returns what was chosen, or nil.
local function perform(run: Run, talk: Types.Talk): string?
	local camera = Workspace.CurrentCamera
	local base = string.gsub(talk.id, "Again$", "")
	local undo: { () -> () } = {}
	local function finally(fn: () -> ())
		table.insert(undo, 1, fn)
	end
	local chosen: string? = nil
	local ok, err = xpcall(function()
		finally(function()
			PlayController.setEnabled(phase == "Play" and not SceneDirector.isPlaying())
		end)
		PlayController.setEnabled(false)
		finally(function()
			if not SceneDirector.isPlaying() then
				UiRoot.setHudVisible(true)
				UiRoot.setLetterbox(false)
				UiRoot.fade(false, 0.6)
			end
		end)
		UiRoot.setHudVisible(false)
		UiRoot.fade(true, 0.3)
		UiRoot.setLetterbox(true)
		rest(run, 0.35, false)

		local marker = Actors.marker("Talk_" .. base)
		local eye = Actors.marker("TalkCam_" .. base)
		local pair: Pair = { host = Folk.get(base), guest = nil }
		local host = pair.host
		if host then
			finally(function()
				host:SetAttribute("Speaking", false)
				host:SetAttribute("ActorPose", "Listen")
			end)
		end
		local troupe = Actors.cast({}, if marker then { { rig = "Ylva", at = guestPlace(marker), pose = "Listen" } } else nil)
		finally(troupe.destroy)
		pair.guest = troupe.models[1]

		local models = table.clone(troupe.models)
		if host then
			table.insert(models, host)
		end
		if not eye then
			warn("[Saltgrave] Talk marker missing: TalkCam_" .. base)
		end
		local from = if eye then eye.CFrame else camera.CFrame
		local lens = Lens.open(camera, models, shake)
		finally(lens.close)
		local sharp: Vector3? = nil
		local began = os.clock()
		finally(function()
			RunService:UnbindFromRenderStep(BIND)
		end)
		RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, function(dt: number)
			troupe.update()
			-- Comes a little nearer the longer they talk, and never arrives.
			local near = 1 - math.exp(-(os.clock() - began) / 45)
			lens.step(dt, from * CFrame.new(0, 0, -1.1 * near), FOV - 3 * near, 3.1, sharp)
		end)
		local function look(model: Model?)
			local head = model and model:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				sharp = head.Position
			end
		end
		look(host)

		local pressed = UserInputService.InputBegan:Connect(function(input)
			local key = input.KeyCode
			if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
				or key == Enum.KeyCode.E or key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA then
				run.press = os.clock()
			end
		end)
		finally(function()
			pressed:Disconnect()
		end)

		UiRoot.fade(false, 0.7)
		rest(run, 0.9, false)
		finally(function()
			UiRoot.setNextHint(false)
			UiRoot.closeChoice()
		end)
		UiRoot.setNextHint(true)
		sayLines(run, talk, talk.lines, pair, look)
		if #talk.choices > 0 and not over(run) then
			chosen = ask(run, talk)
			local after = if chosen then talk.after[chosen] else nil
			if after then
				UiRoot.setNextHint(true)
				rest(run, 0.5, false)
				sayLines(run, talk, after, pair, look)
			end
		end
		UiRoot.setNextHint(false)
		if not run.stop then
			UiRoot.fade(true, 0.45)
			task.wait(0.5)
		end
		return nil
	end, debug.traceback)
	if not ok then
		warn("[Saltgrave] Talk " .. talk.id .. ": " .. tostring(err))
	end
	pcall(Voice.stop)
	pcall(UiRoot.subtitle, nil, nil)
	for _, fn in undo do
		local fine, why = pcall(fn)
		if not fine then
			warn("[Saltgrave] Talk clean-up: " .. tostring(why))
		end
	end
	return chosen
end

local function play(id: string)
	-- A second one while the first still runs is answered at once and changes nothing.
	local talk = Talks.get(id, flags, generation)
	if running or not talk or SceneDirector.isPlaying() then
		Net.event("TalkDone"):FireServer(id)
		return
	end
	local run: Run = { stop = false, press = 0, finish = os.clock() + LIMIT }
	running = run
	pcall(Lore.yield)
	Lore.hold(true)
	local ok, chosen = pcall(perform, run, talk)
	running = nil
	Lore.hold(false)
	Net.event("TalkDone"):FireServer(id, if ok then chosen else nil)
	if not ok then
		warn("[Saltgrave] TalkDirector: " .. tostring(chosen))
	end
end

function TalkDirector.isPlaying(): boolean
	return running ~= nil
end

function TalkDirector.start()
	local function halt()
		local run = running
		if run then
			run.stop = true
		end
	end
	Net.event("Profile").OnClientEvent:Connect(function(view: Types.ProfileView)
		shake = math.clamp(view.settings.Shake or 1, 0, 1)
		local c = view.character
		if c then
			who, generation, flags = c.name, c.generation, c.flags
		end
		local last = view.fallen[1]
		before = if last then last.name else "Ylva"
	end)
	Net.event("Phase").OnClientEvent:Connect(function(name: string)
		phase = name
		if name ~= "Play" then
			halt()
		end
	end)
	Net.event("PlayScene").OnClientEvent:Connect(halt)
	Workspace:GetAttributeChangedSignal("Chapter"):Connect(halt)
	Net.event("PlayTalk").OnClientEvent:Connect(play)
	Folk.start()
end

return TalkDirector
