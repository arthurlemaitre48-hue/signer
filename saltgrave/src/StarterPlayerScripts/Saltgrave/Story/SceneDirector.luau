--!strict
-- Plays the scenes in Content/Scenes: camera, actors, words, and the way out of them.
-- Whatever goes wrong, the server hears SceneDone once for each PlayScene and the player gets control back.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Saltgrave")
local Net = require(Shared.Net)
local Scenes = require(Shared.Content.Scenes)
local Timing = require(Shared.Content.Timing)
local Types = require(Shared.Types)
local PlayController = require(script.Parent.Parent.Play.PlayController)
local UiRoot = require(script.Parent.Parent.Ui.UiRoot)
local Actors = require(script.Parent.Actors)
local Folk = require(script.Parent.Folk)
local Lens = require(script.Parent.Lens)
local Lore = require(script.Parent.Lore)
local Places = require(script.Parent.Places)
local Voice = require(script.Parent.Voice)

local SceneDirector = {}

local BIND = "SaltgraveScene"
local HOLD = 1 -- seconds to hold for a skip
local HINT = 4 -- the skip ring shows itself this long at the start, and after any press
local DEFAULT_FOV = 50

-- One running scene. `stop` ends every wait in it.
type Run = { stop: boolean, skipped: boolean }

local running: Run? = nil
local waiting: { string } = {}
local phase = ""
local who = "Ylva"
local before = "Ylva"
local generation = 1
local shake = 1

local function clock(): number
	return os.clock()
end

-- Waits, but not longer than the scene lives.
local function rest(run: Run, seconds: number)
	local finish = clock() + seconds
	while not run.stop and clock() < finish do
		RunService.Heartbeat:Wait()
	end
end

---------------------------------------------------------------- camera

type Dolly = {
	a: CFrame,
	b: CFrame,
	fov: number,
	progress: number,
	remaining: number, -- seconds this shot still needs; long voices stretch it and the camera slows down
	seed: number,
}

local function ends(shot: Types.SceneShot, camera: Camera): (CFrame, CFrame)
	local from = Actors.marker(shot.from)
	local to = if shot.to then Actors.marker(shot.to) else nil
	if not from then
		warn("[Saltgrave] Scene marker missing: " .. shot.from)
	end
	local a = if from then from.CFrame elseif to then to.CFrame else camera.CFrame
	local b = if from and to then to.CFrame else a * CFrame.new(0, 0, -2.5)
	return a, b
end

local function ease(t: number): number
	return t * t * (3 - 2 * t)
end

---------------------------------------------------------------- skip

-- Counts holds that began during the scene. Touch counts anywhere on the screen.
local function listenForSkip(onPress: () -> ()): (() -> boolean, () -> ())
	local held: { [any]: boolean } = {}
	local function key(input: InputObject): any
		if input.UserInputType == Enum.UserInputType.Touch then
			return input
		elseif input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.Space or input.KeyCode == Enum.KeyCode.ButtonB then
			return input.KeyCode
		end
		return nil
	end
	local began = UserInputService.InputBegan:Connect(function(input)
		if UserInputService:GetFocusedTextBox() then
			return
		end
		onPress()
		local k = key(input)
		if k then
			held[k] = true
		end
	end)
	local ended = UserInputService.InputEnded:Connect(function(input)
		local k = key(input)
		if k then
			held[k] = nil
		end
	end)
	local lost = UserInputService.WindowFocusReleased:Connect(function()
		table.clear(held)
	end)
	return function()
		return next(held) ~= nil
	end, function()
		began:Disconnect()
		ended:Disconnect()
		lost:Disconnect()
	end
end

---------------------------------------------------------------- one scene

local function voiceLines(id: string): { Voice.Line }
	local scene = Scenes.get(id, generation)
	local out: { Voice.Line } = {}
	for s, shot in if scene then scene.shots else {} do
		for l, line in shot.lines do
			table.insert(out, {
				speaker = if line.speaker then Scenes.fill(line.speaker, who, before) else nil,
				text = Scenes.fill(line.text, who, before),
				key = Scenes.voiceKey((scene :: Types.Scene).id, s, l),
			})
		end
	end
	return out
end

local function playShots(run: Run, scene: Types.Scene, setShot: (Dolly) -> (), camera: Camera, dollyOf: () -> Dolly?)
	for s, shot in scene.shots do
		if run.stop then
			return
		end
		local a, b = ends(shot, camera)
		setShot({ a = a, b = b, fov = shot.fov or DEFAULT_FOV, progress = 0, remaining = Timing.shotSeconds(shot), seed = s * 7.3 })
		if s == 1 or shot.fade then
			UiRoot.fade(false, if shot.fade then 1.4 else 0.6)
		end
		rest(run, Timing.Lead)
		for l, line in shot.lines do
			if run.stop then
				return
			end
			local speaker = if line.speaker then Scenes.fill(line.speaker, who, before) else nil
			local text = Scenes.fill(line.text, who, before)
			local ok, spoken = pcall(Voice.speak, speaker, text, Scenes.voiceKey(scene.id, s, l))
			if run.stop then
				return
			end
			UiRoot.subtitle(speaker, text)
			local seconds = line.seconds
			if ok and spoken then
				seconds = math.max(seconds, math.min(spoken, 20) + 0.6)
			end
			local d = dollyOf()
			if d then
				d.remaining += seconds - line.seconds
			end
			rest(run, seconds)
			UiRoot.subtitle(nil, nil)
			if l < #shot.lines then
				rest(run, Timing.Gap)
			end
		end
		-- Go to black inside the tail when the next picture opens from black.
		local following = scene.shots[s + 1]
		if not following or following.fade then
			rest(run, Timing.Tail - 0.7)
			if not run.stop then
				UiRoot.fade(true, 0.7)
			end
			rest(run, 0.7)
		else
			rest(run, Timing.Tail)
		end
	end
end

-- `id` is what the server asked for, `scene` the version of it for this ferryman.
local function perform(run: Run, id: string, scene: Types.Scene)
	local camera = Workspace.CurrentCamera
	local cues = Scenes.Cast[id] or {}

	-- Everything below is undone here, in reverse, whatever happened.
	local undo: { () -> () } = {}
	local function finally(fn: () -> ())
		table.insert(undo, 1, fn)
	end
	local ok, err = xpcall(function()
		finally(function()
			PlayController.setEnabled(phase == "Play")
		end)
		PlayController.setEnabled(false)
		finally(function()
			UiRoot.setHudVisible(true)
		end)
		UiRoot.setHudVisible(false)
		UiRoot.fade(true, 0.4)
		rest(run, 0.45)
		finally(function()
			UiRoot.setLetterbox(false)
		end)
		UiRoot.setLetterbox(true)

		if string.find(id, "^Ending") then
			-- It is dusk and Aud has gone in. Only one person stands at that gate.
			finally(function()
				Folk.setAway(false)
			end)
			Folk.setAway(true)
		end
		local troupe = Actors.cast(cues)
		finally(troupe.destroy)

		local lens = Lens.open(camera, troupe.models, shake)
		finally(lens.close)

		local dolly: Dolly? = nil
		local hintUntil, holdFor = clock() + HINT, 0
		local isHeld, closeSkip = listenForSkip(function()
			hintUntil = clock() + HINT
		end)
		finally(function()
			closeSkip()
			UiRoot.setSkipHint(nil)
		end)

		local shown = false
		finally(function()
			RunService:UnbindFromRenderStep(BIND)
		end)
		-- After every other camera and body script has had its say.
		RunService:BindToRenderStep(BIND, Enum.RenderPriority.Last.Value, function(dt: number)
			troupe.update()
			local d = dolly
			if d then
				-- Constant speed towards the end of the shot; ease() rounds both ends.
				if d.remaining > dt then
					d.progress += (1 - d.progress) * dt / d.remaining
					d.remaining -= dt
				else
					d.progress = 1
				end
				local at = d.a:Lerp(d.b, ease(math.clamp(d.progress, 0, 1)))
				lens.step(dt, at, d.fov, d.seed)
			end
			if scene.skippable and not run.stop then
				holdFor = if isHeld() then holdFor + dt else math.max(0, holdFor - dt * 3)
				if holdFor >= HOLD then
					run.skipped = true
					run.stop = true
					Voice.stop()
				end
				if holdFor > 0 or clock() < hintUntil then
					shown = true
					UiRoot.setSkipHint(math.min(1, holdFor / HOLD))
				elseif shown then
					shown = false
					UiRoot.setSkipHint(nil)
				end
			end
		end)

		playShots(run, scene, function(d)
			dolly = d
			lens.cut()
		end, camera, function()
			return dolly
		end)

		Voice.stop()
		UiRoot.subtitle(nil, nil)
		if run.stop then
			UiRoot.fade(true, 0.3)
			task.wait(0.35)
		elseif scene.title then
			UiRoot.setSkipHint(nil)
			UiRoot.chapterCard(scene.title, scene.subtitle or "")
			rest(run, Timing.Card)
		end
		return nil
	end, debug.traceback)
	if not ok then
		warn("[Saltgrave] Scene " .. scene.id .. ": " .. tostring(err))
	end
	pcall(Voice.stop)
	pcall(UiRoot.subtitle, nil, nil)
	for _, fn in undo do
		local fine, why = pcall(fn)
		if not fine then
			warn("[Saltgrave] Scene clean-up: " .. tostring(why))
		end
	end
end

local prepared = ""
local function prepareNext(c: Types.Character?, fallen: { Types.Fallen })
	-- Without a character the name is known only for the first one.
	if not c and #fallen > 0 then
		return
	end
	local flags: { [string]: boolean } = if c then c.flags else {}
	local stage = who .. (if not flags.opening then "Opening" elseif not flags.hallvard then "Boss" elseif flags.asgrim and flags.thyra and flags.orm and not flags.canvas then "Canvas" else "")
	if stage == prepared then
		return
	end
	prepared = stage
	if not flags.opening then
		Voice.prepare(voiceLines("Opening"))
	elseif not flags.hallvard then
		local lines = voiceLines("BossIntro")
		for _, l in voiceLines("Ending") do
			table.insert(lines, l)
		end
		Voice.prepare(lines)
	elseif stage == who .. "Canvas" then
		local lines = voiceLines("CanvasIntro")
		for _, l in voiceLines("Ending2") do
			table.insert(lines, l)
		end
		Voice.prepare(lines)
	end
end

local function playNow(id: string)
	local run: Run = { stop = false, skipped = false }
	running = run
	pcall(Lore.yield)
	local scene = Scenes.get(id, generation)
	if scene then
		perform(run, id, scene)
	else
		warn("[Saltgrave] Unknown scene: " .. id)
	end
	running = nil
	-- The one place that answers the server.
	Net.event("SceneDone"):FireServer(id)
	if not scene then
		return
	end
	-- After the opening there is nobody to look at yet. Stay in the dark until there is.
	local limit = clock() + 6
	while phase ~= "Play" and phase ~= "Dead" and #waiting == 0 and clock() < limit do
		task.wait()
	end
	if phase == "Play" and #waiting == 0 then
		PlayController.setEnabled(true)
	end
	if #waiting == 0 then
		UiRoot.fade(false, 1)
		if run.skipped and scene.title then
			UiRoot.chapterCard(scene.title, scene.subtitle or "")
		end
	end
	pcall(Voice.release, voiceLines(id))
end

local pumping = false
local function pump()
	if pumping then
		return
	end
	pumping = true
	while #waiting > 0 do
		local id = table.remove(waiting, 1) :: string
		local ok, err = pcall(playNow, id)
		if not ok then
			running = nil
			warn("[Saltgrave] SceneDirector: " .. tostring(err))
		end
	end
	pumping = false
end

function SceneDirector.isPlaying(): boolean
	return running ~= nil or #waiting > 0
end

function SceneDirector.start()
	Net.event("Profile").OnClientEvent:Connect(function(view: Types.ProfileView)
		shake = math.clamp(view.settings.Shake or 1, 0, 1)
		Voice.setVolume(view.settings)
		local c = view.character
		local last = view.fallen[1]
		if c then
			who, generation = c.name, c.generation
			Lore.setPerson(c)
		end
		before = if last then last.name else "Ylva"
		if not SceneDirector.isPlaying() then
			prepareNext(c, view.fallen)
		end
	end)
	Net.event("Phase").OnClientEvent:Connect(function(name: string)
		phase = name
		local run = running
		if run and (name == "Dead" or name == "Menu") then
			run.stop = true
		end
	end)
	Net.event("PlayScene").OnClientEvent:Connect(function(id: string)
		table.insert(waiting, id)
		pump()
	end)
	local function free(): boolean
		return phase == "Play" and not SceneDirector.isPlaying()
	end
	Lore.start(free)
	Places.start(free)
end

return SceneDirector
