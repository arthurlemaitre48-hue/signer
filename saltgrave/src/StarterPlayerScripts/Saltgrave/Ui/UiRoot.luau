--!strict
-- The interface: one owner for every screen. Gameplay and story only call what is exported here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Saltgrave")
local Net = require(Shared:WaitForChild("Net"))
local Strings = require(Shared:WaitForChild("Content"):WaitForChild("Strings"))
local Types = require(Shared:WaitForChild("Types"))

local Theme = require(script.Parent.Theme)
local Button = require(script.Parent.Button)
local Focus = require(script.Parent.Focus)
local Stage = require(script.Parent.Stage)
local Overlay = require(script.Parent.Overlay)
local Subtitles = require(script.Parent.Subtitles)
local Settings = require(script.Parent.Settings)
local Menu = require(script.Parent.Menu)
local Hud = require(script.Parent.Hud)
local BossBar = require(script.Parent.BossBar)
local Choice = require(script.Parent.Choice)
local FireMenu = require(script.Parent.FireMenu)
local DeathScreen = require(script.Parent.DeathScreen)
local Toasts = require(script.Parent.Toasts)

local UiRoot = {}

export type Hooks = { setInputEnabled: (boolean) -> (), playUiSound: (string) -> () }

type Parts = {
	hooks: Hooks,
	overlay: Overlay.Overlay,
	subtitles: Subtitles.Subtitles,
	hud: Hud.Hud,
	boss: BossBar.BossBar,
	menu: Menu.Menu,
	fire: FireMenu.FireMenu,
	death: DeathScreen.DeathScreen,
	toasts: Toasts.Toasts,
	choice: Choice.Choice,
}

local parts: Parts? = nil
local phase = "Loading"
local phaseTurn = 0
local hudWanted = true
local profile: Types.ProfileView? = nil
local newFire: string? = nil -- a fire lit a moment ago, before its menu opens

local function str(v: unknown, fallback: string): string
	return if type(v) == "string" then v else fallback
end

local function num(v: unknown, fallback: number): number
	return if type(v) == "number" and v == v then v else fallback
end

local function updateHud(p: Parts)
	local on = hudWanted and phase == "Play"
	p.hud.setShown(on)
	p.boss.setShown(on)
end

local function onPhase(p: Parts, name: string, data: { [string]: unknown })
	phaseTurn += 1
	local turn = phaseTurn
	local was = phase
	phase = name
	p.hooks.setInputEnabled(name == "Play")
	updateHud(p)
	if name ~= "Fire" then
		p.fire.close()
	end
	if name == "Menu" or name == "Dead" then
		p.choice.close()
	end
	if name == "Menu" then
		p.overlay.fade(false, 1.2)
		p.overlay.letterbox(false)
		p.overlay.skip(nil)
		p.subtitles.say(nil, nil)
		p.boss.set(nil, "")
		p.hud.setBoss(nil)
		local function show()
			if turn == phaseTurn then
				p.death.close()
				p.menu.setBusy(false)
				p.menu.open(was == "Loading")
			end
		end
		if p.death.holding() then
			p.death.onRelease(show)
		else
			show()
		end
		return
	end
	p.menu.close()
	p.menu.setBusy(false)
	if name == "Dead" then
		local d = {
			mode = str(data.mode, "Normal"),
			seconds = num(data.seconds, 5),
			name = str(data.name, "Ylva"),
			cause = str(data.cause, ""),
			toll = num(data.toll, 0),
			level = if profile then profile.level else 0,
		}
		p.death.open(d)
	else
		p.death.close()
	end
	if name == "Fire" then
		local id = str(data.fireId, "")
		local title = str(data.title, "")
		-- A fire that was dark until now gets its moment first.
		local fresh = newFire
		newFire = nil
		if fresh then
			p.overlay.banner("Fire", "The fire holds", 2.2, fresh)
			task.delay(2.4, function()
				if turn == phaseTurn then
					p.fire.open(id, title)
				end
			end)
		else
			p.fire.open(id, title)
		end
	end
end

local function onProfile(p: Parts, view: Types.ProfileView)
	profile = view
	p.menu.setProfile(view)
	p.hud.setProfile(view)
	p.fire.setProfile(view)
end

local function onBoss(p: Parts, model: Model?, title: string)
	local before = p.boss.model()
	p.boss.set(model, title)
	p.hud.setBoss(model)
	if before and not model and phase == "Play" then
		local hp = before:GetAttribute("HP")
		local gone = before.Parent == nil
		if gone or (type(hp) == "number" and hp <= 0) then
			p.overlay.banner("Victory", "At rest", 4)
		end
	end
end

function UiRoot.start(hooks: Hooks)
	if parts then
		return
	end
	Button.sound = hooks.playUiSound
	Focus.start()

	local hudLayer = Stage.layer("Hud", 10)
	local screenLayer = Stage.layer("Screens", 20)
	local shadeLayer = Stage.layer("Shade", 30)
	local storyLayer = Stage.layer("Story", 40)

	local overlay = Overlay.new(shadeLayer, storyLayer)
	local subtitles = Subtitles.new(storyLayer)
	local hud = Hud.new(hudLayer, Stage.gui())
	local boss = BossBar.new(hudLayer)
	local toasts = Toasts.new(hudLayer)
	local choice = Choice.new(storyLayer)
	local settings = Settings.new(function(key, value)
		Net.event("SaveSetting"):FireServer(key, value)
	end, function(key, value)
		if key == "Subtitles" then
			subtitles.setOn(value >= 0.5)
		end
	end)

	local menu: Menu.Menu
	menu = Menu.new(screenLayer, settings, function(mode: Types.Mode)
		menu.setBusy(true)
		overlay.fade(true, 0.9)
		local turn = phaseTurn
		task.spawn(function()
			local ok, granted, reason = pcall(function(): (boolean, string?)
				local yes, why = Net.fn("Begin"):InvokeServer(mode)
				return yes == true, if type(why) == "string" then why else nil
			end)
			if ok and granted then
				-- The scene or the shore opens the black. If neither comes, do not leave them in the dark.
				task.delay(12, function()
					if turn == phaseTurn then
						overlay.fade(false, 1)
						menu.setBusy(false)
					end
				end)
				return
			end
			overlay.fade(false, 0.6)
			menu.setBusy(false)
			menu.say(if ok and reason then reason else "The boat would not move. Try once more.")
		end)
	end)

	local function invoke(name: string, arg: string): boolean
		return Net.fn(name):InvokeServer(arg) == true
	end
	local fire = FireMenu.new(screenLayer, settings, {
		raise = function(stat)
			return invoke("RaiseStat", stat)
		end,
		upgrade = function(id)
			return invoke("UpgradeWeapon", id)
		end,
		equip = function(id)
			return invoke("EquipWeapon", id)
		end,
		travel = function(id)
			return invoke("Travel", id)
		end,
		leave = function()
			Net.event("LeaveFire"):FireServer()
		end,
		menu = function()
			Net.event("ToMenu"):FireServer()
		end,
	})
	local death = DeathScreen.new(screenLayer, overlay)
	local p: Parts = { hooks = hooks, overlay = overlay, subtitles = subtitles, hud = hud, boss = boss, menu = menu, fire = fire, death = death, toasts = toasts, choice = choice }
	parts = p

	Stage.start()
	Stage.onView(function(view: Theme.View)
		overlay.layout(view)
		subtitles.layout(view, overlay.barred())
		hud.layout(view)
		boss.layout(view)
		toasts.layout(view)
		settings.layout(view)
		menu.layout(view)
		fire.layout(view)
		death.layout(view)
		choice.layout(view)
	end)

	RunService.RenderStepped:Connect(function()
		hud.step(os.clock())
		boss.step()
	end)

	-- Everything from the server is checked before it is shown.
	Net.event("Profile").OnClientEvent:Connect(function(view: any)
		if type(view) == "table" and type(view.fallen) == "table" and type(view.settings) == "table" then
			settings.read(view.settings)
			onProfile(p, view)
		end
	end)
	Net.event("Phase").OnClientEvent:Connect(function(name: any, data: any)
		if type(name) == "string" then
			onPhase(p, name, if type(data) == "table" then data else {})
			if name == "Play" and menu.isOpen() == false then
				overlay.fade(false, 1.2)
			end
		end
	end)
	Net.event("PlayScene").OnClientEvent:Connect(function(_id: any)
		phaseTurn += 1 -- a scene now owns the black
		menu.close()
	end)
	Net.event("Boss").OnClientEvent:Connect(function(model: any, title: any)
		local found: Model? = nil
		if typeof(model) == "Instance" then
			local it = model :: Instance
			found = if it:IsA("Model") then it else nil
		end
		onBoss(p, found, str(title, ""))
	end)
	Net.event("Toast").OnClientEvent:Connect(function(key: any, value: any)
		if type(key) == "string" then
			local said = if value == nil then nil else tostring(value)
			if key == "FireLit" then
				newFire = said or "" -- told by the banner instead
			elseif phase ~= "Fire" then -- the stat sheet already shows what a level did
				toasts.push(Strings.toast(key, said))
			end
		end
	end)
end

function UiRoot.setPrompt(text: string?)
	if parts then
		parts.hud.setPrompt(text)
	end
end

function UiRoot.setLockTarget(model: Model?)
	if parts then
		parts.hud.setLock(model)
	end
end

function UiRoot.subtitle(speaker: string?, text: string?)
	if parts then
		parts.subtitles.say(speaker, text)
	end
end

function UiRoot.chapterCard(title: string, subtitle: string)
	if parts then
		parts.overlay.card(title, subtitle)
	end
end

-- The name of a place, when she walks into it. Never over a scene, a menu or a fight with a boss.
function UiRoot.placeName(title: string, line: string)
	local p = parts
	if p and phase == "Play" and hudWanted and not p.boss.model() then
		p.overlay.place(title, line)
	end
end

-- Two lines to choose between. `picked` is called once, with the id; then call closeChoice.
function UiRoot.choose(choices: { Types.TalkChoice }, picked: (string) -> ())
	if parts and #choices > 0 then
		parts.choice.open(choices, picked)
	end
end

function UiRoot.closeChoice()
	if parts then
		parts.choice.close()
	end
end

function UiRoot.setLetterbox(on: boolean)
	if parts then
		parts.overlay.letterbox(on)
		parts.subtitles.layout(Stage.view(), on)
	end
end

function UiRoot.fade(toBlack: boolean, seconds: number)
	if parts then
		parts.overlay.fade(toBlack, seconds)
	end
end

function UiRoot.setHudVisible(on: boolean)
	hudWanted = on
	if parts then
		updateHud(parts)
	end
end

function UiRoot.setSkipHint(progress: number?)
	if parts then
		parts.overlay.skip(progress)
	end
end

-- The small mark that says a line can be passed on with a press.
function UiRoot.setNextHint(on: boolean)
	if parts then
		parts.overlay.next(on)
	end
end

return UiRoot
