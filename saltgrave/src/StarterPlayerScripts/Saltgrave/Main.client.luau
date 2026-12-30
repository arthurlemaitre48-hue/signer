--!strict
-- Wires the client together and nothing else. A module that fails says so and the rest go on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")

if not game:IsLoaded() then
	game.Loaded:Wait()
end
ReplicatedStorage:WaitForChild("Saltgrave")

local Root = script.Parent
local Play = Root.Play

local function complain(what: string, err: unknown)
	warn(`[Saltgrave] {what} failed: {tostring(err)}`)
end

-- Runs one step on its own thread, so an error or a long wait in it stops nothing else.
local function guard(what: string, step: () -> ())
	task.spawn(function()
		xpcall(step, function(err)
			complain(what, debug.traceback(tostring(err)))
		end)
	end)
end

-- Roblox's own screens ----------------------------------------------------
for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu, Enum.CoreGuiType.Chat } do
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, kind, false)
end
guard("reset button", function()
	-- The core scripts may not be listening yet.
	for _ = 1, 40 do
		if pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", false) then
			return
		end
		task.wait(0.25)
	end
end)

-- Leftovers of the default player scripts would fight our own.
guard("default scripts", function()
	local folder = game:GetService("Players").LocalPlayer:WaitForChild("PlayerScripts")
	local function remove(inst: Instance)
		if inst.Name == "PlayerModule" or inst.Name == "PlayerScriptsLoader" or inst.Name == "RbxCharacterSounds" then
			task.defer(inst.Destroy, inst)
		end
	end
	folder.ChildAdded:Connect(remove)
	for _, inst in folder:GetChildren() do
		remove(inst)
	end
end)

-- Load --------------------------------------------------------------------
local soundOk, Sfx = pcall(function()
	return require(Root.Sound.Sfx)
end)
local uiOk, UiRoot = pcall(function()
	return require(Root.Ui.UiRoot)
end)
local portsOk, Ports = pcall(function()
	return require(Play.Ports)
end)
local animOk, CharacterAnimator = pcall(function()
	return require(Play.CharacterAnimator)
end)
local fxOk, Fx = pcall(function()
	return require(Play.Fx)
end)
local playOk, PlayController = pcall(function()
	return require(Play.PlayController)
end)
local sceneOk, SceneDirector = pcall(function()
	return require(Root.Story.SceneDirector)
end)
local talkOk, TalkDirector = pcall(function()
	return require(Root.Story.TalkDirector)
end)
for name, result in {
	Sfx = { soundOk, Sfx :: unknown }, UiRoot = { uiOk, UiRoot :: unknown }, Ports = { portsOk, Ports :: unknown },
	CharacterAnimator = { animOk, CharacterAnimator :: unknown }, Fx = { fxOk, Fx :: unknown },
	PlayController = { playOk, PlayController :: unknown }, SceneDirector = { sceneOk, SceneDirector :: unknown },
	TalkDirector = { talkOk, TalkDirector :: unknown },
} :: { [string]: { unknown } } do
	if not result[1] then
		complain(name, result[2])
	end
end

local function applySetting(key: string, value: number)
	if soundOk then
		Sfx.setVolume(key, value)
	end
	if key == "Shake" and fxOk then
		Fx.setShakeScale(value)
	elseif key == "Sensitivity" and playOk then
		PlayController.setSensitivity(value)
	end
end

if portsOk then
	if uiOk then
		Ports.setPrompt = UiRoot.setPrompt
		Ports.setLockTarget = UiRoot.setLockTarget
	end
	if animOk then
		Ports.playLocal = CharacterAnimator.playLocal
		Ports.cancelLocal = CharacterAnimator.cancelLocal
		Ports.flinch = CharacterAnimator.flinch
	end
end

-- Start -------------------------------------------------------------------
-- The screen comes first: whoever listens first hears what the server said while we were loading.
if uiOk then
	guard("UiRoot", function()
		UiRoot.start({
			setInputEnabled = function(on: boolean)
				if playOk then
					PlayController.setEnabled(on)
				end
			end,
			playUiSound = function(name: string)
				if soundOk then
					Sfx.play(name)
				end
			end,
		})
	end)
end
guard("settings", function()
	local Net = require(ReplicatedStorage.Saltgrave.Net)
	local Types = require(ReplicatedStorage.Saltgrave.Types)
	Net.event("Profile").OnClientEvent:Connect(function(view: Types.ProfileView)
		for key, value in view.settings do
			applySetting(key, value)
		end
	end)
end)
if animOk then
	guard("CharacterAnimator", CharacterAnimator.start)
end
if fxOk then
	guard("Fx", Fx.start)
	if animOk then
		guard("footsteps", function()
			CharacterAnimator.footstep.connect(Fx.footstep)
		end)
	end
end
if playOk then
	guard("PlayController", PlayController.start)
end
if sceneOk then
	guard("SceneDirector", SceneDirector.start)
end
if talkOk then
	guard("TalkDirector", TalkDirector.start)
else
	-- Without it nobody would answer, and she would stand there until the server gave up.
	guard("talks", function()
		local Net = require(ReplicatedStorage.Saltgrave.Net)
		Net.event("PlayTalk").OnClientEvent:Connect(function(id: string)
			Net.event("TalkDone"):FireServer(id)
		end)
	end)
end
if soundOk then
	guard("ambience", Sfx.startAmbience)
end

guard("ready", function()
	task.wait() -- every start above has run up to its first wait
	require(ReplicatedStorage.Saltgrave.Net).event("Ready"):FireServer()
end)

-- Finer bodies, built while the game runs. Nothing else depends on them.
guard("HeroMeshes", function()
	local module = Play:FindFirstChild("HeroMeshes")
	if module and module:IsA("ModuleScript") then
		local HeroMeshes = (require :: any)(module)
		HeroMeshes.start()
	end
end)
