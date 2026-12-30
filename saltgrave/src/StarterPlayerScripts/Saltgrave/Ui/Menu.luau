--!strict
-- The title, then a short list in the middle of a dark shore.
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Saltgrave"):WaitForChild("Types"))

local Theme = require(script.Parent.Theme)
local Carve = require(script.Parent.Carve)
local Button = require(script.Parent.Button)
local Runes = require(script.Parent.Runes)
local Focus = require(script.Parent.Focus)
local Settings = require(script.Parent.Settings)
local Words = require(script.Parent.Words)

local C = Theme.Color
local Menu = {}

type Page = "Title" | "Home" | "Oath" | "Fallen" | "Settings"
type Entry = { root: Frame, name: TextLabel, cause: TextLabel, level: TextLabel }

export type Menu = {
	open: (atTitle: boolean) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	setProfile: (Types.ProfileView) -> (),
	setBusy: (boolean) -> (),
	say: (string) -> (),
	layout: (Theme.View) -> (),
	goTo: (Page) -> (),
}

local HOLD_SECONDS = 1.8
local MOODS: { [string]: { color: Color3, alpha: number } } = {
	Normal = { color = Color3.fromRGB(120, 60, 26), alpha = 0.62 },
	Hardcore = { color = Color3.fromRGB(92, 14, 12), alpha = 0.42 },
	Online = { color = Color3.fromRGB(62, 92, 100), alpha = 0.5 },
}

function Menu.new(parent: Instance, settings: Settings.Settings, begin: (Types.Mode) -> ()): Menu
	local group = Theme.group(parent, { name = "Menu", visible = false })
	local free = Button.bare(group, "FreeMouse") -- a visible modal button lets the mouse go
	free.Modal = true
	free.Selectable = false
	free.Size = UDim2.fromScale(1, 1)
	free.ZIndex = 0

	local dusk = Theme.frame(group, { name = "Dusk", color = C.Night, alpha = 0.45, z = 0 })
	local column = Theme.frame(group, { name = "Column", color = C.Night, size = UDim2.fromScale(0.7, 1), pos = UDim2.fromScale(0.5, 0), anchor = Vector2.new(0.5, 0), z = 0 })
	Theme.gradient(column, nil, Theme.alphas({ { 0, 1 }, { 0.5, 0.35 }, { 1, 1 } }), 0)
	for i = 1, 2 do
		local edge = Theme.frame(group, { name = "Edge", color = Color3.new(0, 0, 0), size = UDim2.fromScale(1, 0.42), pos = UDim2.fromScale(0, if i == 1 then 0 else 0.58), z = 0 })
		Theme.gradient(edge, nil, Theme.alphas(if i == 1 then { { 0, 0.1 }, { 1, 1 } } else { { 0, 1 }, { 1, 0 } }), 90)
	end
	local mood = Theme.frame(group, { name = "Mood", color = MOODS.Normal.color, alpha = 1, size = UDim2.fromScale(1, 0.75), pos = UDim2.fromScale(0, 0.25), z = 0 })
	Theme.gradient(mood, nil, Theme.alphas({ { 0, 1 }, { 0.7, 0.55 }, { 1, 0.2 } }), 90)

	-- Title
	local crest = Theme.frame(group, { name = "Crest", anchor = Vector2.new(0.5, 0.5), size = UDim2.fromOffset(1200, 260), z = 2 })
	local crestScale = Theme.scaler(crest, 1)
	local title = Runes.line(crest, "Saltgrave", { height = 150, thickness = 17, gap = 0.32, taper = true })
	title.root.AnchorPoint = Vector2.new(0.5, 0)
	title.root.Position = UDim2.fromScale(0.5, 0)
	Carve.rule(crest, UDim2.new(0.5, 0, 0, 196), UDim2.fromOffset(1060, 1), C.IronLit, true)
	local staves = Runes.line(crest, "the sea keeps count", { height = 24, thickness = 3, gap = 0.62, runes = true, color = C.BoneDim, shade = C.Iron })
	staves.root.AnchorPoint = Vector2.new(0.5, 0)
	staves.root.Position = UDim2.new(0.5, 0, 0, 224)

	local press = Theme.text(group, { name = "Press", text = "Press any key", px = 28, x = Enum.TextXAlignment.Center, anchor = Vector2.new(0.5, 0.5), size = UDim2.fromOffset(700, 50), color = C.Bone, face = Theme.Face.BodyItalic, z = 2 })
	Theme.stroke(press, C.Night, 1, 0.35, true)
	Focus.onDevice(function(d)
		press.Text = if d == "Touch" then "Touch the water" elseif d == "Gamepad" then "Press any button" else "Press any key"
	end)

	-- List
	local home = Theme.group(group, { name = "Home", visible = false, z = 3 })
	local list = Theme.frame(home, { name = "List", anchor = Vector2.new(0.5, 0) })
	local options: { Button.Button } = {}
	local parting = Carve.rule(list, UDim2.new(0.5, 0, 0, 0), UDim2.fromOffset(300, 1), C.IronLit, true)
	local partBead = list:FindFirstChild("Bead") :: Frame
	local detail = Theme.frame(home, { name = "Detail", anchor = Vector2.new(0.5, 1) })
	local line = Theme.text(detail, { name = "Line", x = Enum.TextXAlignment.Center, y = Enum.TextYAlignment.Top, wrap = true, line = 1.2, color = C.Bone })
	Theme.stroke(line, C.Night, 1, 0.35, true)
	local ledger = Theme.text(detail, { name = "Ledger", x = Enum.TextXAlignment.Center, color = C.BoneDim, face = Theme.Face.BodyItalic, anchor = Vector2.new(0, 1), pos = UDim2.fromScale(0, 1) })
	Theme.stroke(ledger, C.Night, 1, 0.35, true)
	local notice = Theme.text(group, { name = "Notice", px = 20, color = C.BoneDim, face = Theme.Face.BodyItalic, x = Enum.TextXAlignment.Right, anchor = Vector2.new(1, 0), size = UDim2.fromOffset(560, 60), wrap = true, y = Enum.TextYAlignment.Top, z = 3 })

	local profile: Types.ProfileView? = nil
	local page: Page = "Title"
	local opened, busy = false, false
	local lastOption: Button.Button? = nil
	local homeAt = 0 -- so the press that leaves the title does not also choose a mode
	local small = false
	local goTo: (Page) -> ()

	local function who(): string
		local ch = profile and profile.character
		return if ch then ch.name else "Someone new"
	end

	local function describe(name: string)
		local ch = profile and profile.character
		local text = ""
		if name == "Normal" then
			text = if ch and (ch.flags.opening or ch.playSeconds > 60)
				then "Fall, and you wake at the last fire you lit. Your toll waits where you fell."
				else "Push the boat out. Fall, and you wake at the last fire you lit."
		elseif name == "Hardcore" then
			text = "One life. " .. who() .. " goes under once, in every mode, and stays there."
		elseif name == "Online" then
			text = "The sea is not open yet. Other boats will come in a later chapter."
		elseif name == "Fallen" then
			local n = if profile then #profile.fallen else 0
			text = if n == 0 then "No names cut yet." elseif n == 1 then "One name, cut deep enough to last." else n .. " names, cut deep enough to last."
		elseif name == "Settings" then
			text = "Sound, eye and hand."
		end
		line.Text = text
		local m = MOODS[name]
		Theme.tween(mood, 0.9, if m then { BackgroundColor3 = m.color, BackgroundTransparency = m.alpha } else { BackgroundTransparency = 1 }, Enum.EasingStyle.Sine)
	end

	local function add(name: string, text: string, rune: string?, fn: () -> ())
		local o = Button.option(list, name, text, fn, { rune = rune, heavy = rune ~= nil })
		o.onFocus = function()
			lastOption = o
			describe(name)
		end
		table.insert(options, o)
	end
	add("Normal", "Normal", "l", function()
		if os.clock() - homeAt > 0.35 then
			begin("Normal")
		end
	end)
	add("Hardcore", "Hardcore", "n", function()
		goTo("Oath" :: Page)
	end)
	add("Online", "Online", "g", function() end)
	add("Fallen", "The Fallen", nil, function()
		goTo("Fallen" :: Page)
	end)
	add("Settings", "Settings", nil, function()
		goTo("Settings" :: Page)
	end)
	Button.chain(options)
	options[3].setEnabled(false)

	-- The oath
	local oath = Theme.group(group, { name = "Oath", visible = false, z = 3 })
	local oathSheet, oathIn = Carve.sheet(oath, { seed = 23, anchor = Vector2.new(0.5, 0.5), pos = UDim2.fromScale(0.5, 0.5) })
	local oathHead = Runes.line(oathIn, "One crossing", { height = 46, thickness = 5, gap = 0.34 })
	oathHead.root.AnchorPoint = Vector2.new(0.5, 0)
	local oathText = Theme.text(oathIn, { name = "Terms", wrap = true, line = 1.3, x = Enum.TextXAlignment.Center, y = Enum.TextYAlignment.Top, rich = true })
	local vow = Runes.line(oathIn, "one boat one breath", { height = 34, thickness = 4, gap = 0.5, runes = true, color = C.BoneFaint, shade = C.IronDeep })
	vow.root.AnchorPoint = Vector2.new(0.5, 0.5)
	local swear: Button.Button, refuse: Button.Button
	local held: RBXScriptConnection? = nil
	local burning = 0
	local function burn(part: number)
		local want = math.floor(math.clamp(part, 0, 1) * #vow.cuts + 0.001)
		if want == burning then
			return
		end
		for i = math.min(want, burning) + 1, math.max(want, burning) do
			vow.cuts[i].frame.BackgroundColor3 = if i <= want then Color3.fromRGB(255, 150, 70) else Color3.new(1, 1, 1)
			vow.paints[i].Enabled = i > want
		end
		burning = want
	end
	local function letGo()
		if held then
			held:Disconnect()
			held = nil
			burn(0)
		end
	end
	local function hold()
		if held or busy or page ~= "Oath" or not swear.enabled() then
			return
		end
		local t = 0
		held = RunService.Heartbeat:Connect(function(dt: number)
			t += dt
			burn(t / HOLD_SECONDS)
			if t >= HOLD_SECONDS and held then
				held:Disconnect()
				held = nil
				Button.sound("ui_press")
				begin("Hardcore")
			end
		end)
	end
	swear = Button.plate(oathIn, "Swear", "Hold to swear it", function() end, true)
	refuse = Button.option(oathIn, "Refuse", "Not today", function()
		goTo("Home" :: Page)
	end)
	swear.root.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			hold()
		end
	end)
	swear.root.MouseLeave:Connect(letGo)
	swear.root.SelectionLost:Connect(letGo)
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if GuiService.SelectedObject == swear.root and (input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.Return) then
			hold()
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		local t, k = input.UserInputType, input.KeyCode
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or k == Enum.KeyCode.ButtonA or k == Enum.KeyCode.Return then
			letGo()
		end
	end)
	Button.chain({ swear, refuse })

	-- The fallen
	local fallen = Theme.group(group, { name = "Fallen", visible = false, z = 3 })
	local stone, stoneIn = Carve.sheet(fallen, { seed = 57, anchor = Vector2.new(0.5, 0.5), pos = UDim2.fromScale(0.5, 0.5) })
	local fallenHead = Runes.line(stoneIn, "The fallen", { height = 42, thickness = 4.5, gap = 0.34 })
	fallenHead.root.AnchorPoint = Vector2.new(0.5, 0)
	local none = Theme.text(stoneIn, { name = "None", text = "The wood is still smooth.", x = Enum.TextXAlignment.Center, color = C.BoneDim, face = Theme.Face.BodyItalic })
	local entries: { Entry } = {}
	for i = 1, 12 do
		local e = Theme.frame(stoneIn, { name = "Name" .. i, visible = false })
		local under = Theme.frame(e, { name = "Under", color = C.IronLit, size = UDim2.new(1, 0, 0, 1), pos = UDim2.new(0, 0, 1, -1) })
		Theme.gradient(under, nil, Theme.alphas({ { 0, 0.6 }, { 1, 1 } }), 0)
		local nameText = Theme.text(e, { name = "Name", face = Theme.Face.Display, px = 34, size = UDim2.new(1, -120, 0.58, 0) })
		local level = Theme.text(e, { name = "Level", px = 21, x = Enum.TextXAlignment.Right, color = C.BoneDim, size = UDim2.fromScale(1, 0.58) })
		local cause = Theme.text(e, { name = "Cause", px = 21, color = C.BoneDim, face = Theme.Face.BodyItalic, size = UDim2.new(1, 0, 0.4, 0), pos = UDim2.fromScale(0, 0.55) })
		cause.TextTruncate = Enum.TextTruncate.AtEnd
		nameText.TextTruncate = Enum.TextTruncate.AtEnd
		entries[i] = { root = e, name = nameText, cause = cause, level = level }
	end
	local leaveFallen = Button.option(stoneIn, "Back", "Back", function()
		goTo("Home" :: Page)
	end)

	local settingsPage = Theme.group(group, { name = "SettingsPage", visible = false, z = 3 })

	function goTo(next: Page)
		page = next
		letGo()
		local bare = next == "Title" or next == "Home"
		Theme.tween(dusk, 0.5, { BackgroundTransparency = if next == "Title" then 0.72 elseif bare then 0.45 else 0.2 })
		Theme.tween(press, 0.3, { TextTransparency = if next == "Title" then 0.1 else 1 })
		press.Visible = next == "Title"
		crest.Visible = bare
		Theme.show(home, next == "Home", 0.35)
		Theme.show(oath, next == "Oath", 0.35)
		Theme.show(fallen, next == "Fallen", 0.35)
		Theme.show(settingsPage, next == "Settings", 0.35)
		if next == "Home" then
			homeAt = os.clock()
			local o = lastOption or options[1]
			Focus.enter(o.root)
			describe(o.root.Name)
		elseif next == "Oath" then
			Focus.enter(refuse.root)
		elseif next == "Fallen" then
			Focus.enter(leaveFallen.root)
		elseif next == "Settings" then
			settings.hang(settingsPage, function()
				goTo("Home" :: Page)
			end)
			Focus.enter(settings.first)
		else
			Focus.enter(nil)
			Theme.tween(mood, 0.5, { BackgroundTransparency = 1 })
		end
	end

	UserInputService.InputBegan:Connect(function(input: InputObject)
		if not opened or page ~= "Title" then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or t.Name:find("^Gamepad") then
			Button.sound("ui_press")
			goTo("Home" :: Page)
		end
	end)
	Focus.onBack(function()
		if not opened or busy or page == "Title" or page == "Home" then
			return false
		end
		Button.sound("ui_back")
		goTo("Home" :: Page)
		return true
	end)

	local function readProfile()
		local p = profile
		local ready = p ~= nil and not busy
		options[1].setEnabled(ready)
		options[2].setEnabled(ready)
		swear.setEnabled(ready)
		if not p then
			ledger.Text = "Waiting for the tide"
			return
		end
		local ch = p.character
		if ch then
			ledger.Text = string.format("%s    ·    Level %d    ·    %s", ch.name, p.level, Words.fire(ch.lastFire))
			oathText.Text = string.format(
				"This is the same <b>%s</b> you carry in every mode: level %d, %s toll, all that hangs on the wall.\n\nFall once, and %s is <b>gone for good</b>, from Normal too. No fire, no second waking. Someone else picks up the oar, with a new name and empty hands.",
				ch.name, p.level, Theme.whole(ch.toll), ch.name
			)
		else
			ledger.Text = "No one is at the oar"
			oathText.Text = "The one who sets out is the one you carry in every mode.\n\nFall once, and they are <b>gone for good</b>, from Normal too. No fire, no second waking. Someone else picks up the oar, with a new name and empty hands."
		end
		notice.Text = if p.saving then "" else "The shore keeps no memory today. What you do now will be lost when you leave."
		none.Visible = #p.fallen == 0
		for i, e in entries do
			local f = p.fallen[i]
			e.root.Visible = f ~= nil
			if f then
				e.name.Text = f.name
				e.level.Text = "Level " .. f.level
				e.cause.Text = "Taken by " .. f.cause
			end
		end
		if page == "Home" and lastOption then
			describe(lastOption.root.Name)
		end
	end
	readProfile()

	return {
		open = function(atTitle: boolean)
			if opened then
				return
			end
			opened = true
			Theme.show(group, true, 1.2)
			goTo(if atTitle then "Title" else "Home")
			if atTitle then
				Runes.draw(title, 2, 0.6)
				Runes.draw(staves, 1.6, 2)
			end
		end,
		close = function()
			if opened then
				opened = false
				letGo()
				Focus.leave()
				Theme.show(group, false, 0.6)
			end
		end,
		isOpen = function()
			return opened
		end,
		setProfile = function(view: Types.ProfileView)
			profile = view
			readProfile()
		end,
		setBusy = function(v: boolean)
			busy = v
			readProfile()
		end,
		say = function(text: string)
			if page ~= "Home" then
				goTo("Home" :: Page)
			end
			line.Text = text
		end,
		goTo = goTo,
		layout = function(view: Theme.View)
			small = view.compact
			crestScale.Scale = if small then 0.58 else 1
			crest.Position = UDim2.fromScale(0.5, if small then 0.18 else 0.25)
			press.Position = UDim2.fromScale(0.5, 0.8)
			local wide = if small then 480 else 660
			local big, little = if small then 56 else 76, if small then 46 else 56
			local gap = if small then 14 else 34
			list.Position = UDim2.fromScale(0.5, if small then 0.34 else 0.44)
			list.Size = UDim2.fromOffset(wide, big * 3 + little * 2 + gap)
			for i, o in options do
				local mode = i <= 3
				local y = if mode then (i - 1) * big else big * 3 + gap + (i - 4) * little
				local w = if mode then wide else wide * 0.62
				o.root.Position = UDim2.new(0.5, -w / 2, 0, y)
				o.resize(w, if mode then big - 6 else little - 4, if mode then (if small then 38 else 48) else (if small then 28 else 32))
			end
			local at = UDim2.new(0.5, 0, 0, big * 3 + gap / 2 - 3)
			parting.Position = at
			partBead.Position = at
			detail.Position = UDim2.new(0.5, 0, 1, -((if small then 12 else 64) + view.bottom))
			detail.Size = UDim2.fromOffset(if small then 940 else 1100, if small then 76 else 110)
			line.TextSize = if small then 25 else 30
			line.Size = UDim2.new(1, 0, 0, 40)
			ledger.TextSize = if small then 21 else 24
			ledger.Size = UDim2.new(1, 0, 0, 30)
			notice.Position = UDim2.new(1, -((if small then 20 else 50) + view.right), 0, (if small then 16 else 44) + view.top)
			notice.Size = UDim2.fromOffset(if small then 240 else 520, 110)

			local high = if small then view.h - 44 - view.bottom else 700
			oathSheet.Size = UDim2.fromOffset(if small then 920 else 1080, math.min(high, 700))
			oathHead.root.Position = UDim2.new(0.5, 0, 0, if small then 40 else 74)
			oathText.TextSize = if small then 25 else 29
			oathText.Position = UDim2.fromOffset(if small then 80 else 120, if small then 112 else 170)
			oathText.Size = UDim2.new(1, if small then -160 else -240, 0, 270)
			vow.root.Position = UDim2.new(0.5, 0, 1, if small then -186 else -236)
			swear.root.AnchorPoint = Vector2.new(0.5, 1)
			swear.root.Position = UDim2.new(0.5, 0, 1, if small then -92 else -122)
			swear.resize(380, if small then 58 else 62, 32)
			refuse.root.AnchorPoint = Vector2.new(0.5, 1)
			refuse.root.Position = UDim2.new(0.5, 0, 1, if small then -28 else -48)
			refuse.resize(280, 50, 28)

			local fh = if small then view.h - 36 - view.bottom else 860
			stone.Size = UDim2.fromOffset(if small then 1040 else 1240, fh)
			fallenHead.root.Position = UDim2.new(0.5, 0, 0, if small then 28 else 60)
			none.TextSize = 26
			none.Size = UDim2.fromScale(1, 1)
			local pad, top = if small then 60 else 110, if small then 88 else 150
			local tall = (fh - top - (if small then 78 else 130)) / 6
			for i, e in entries do
				local col, row = (i - 1) // 6, (i - 1) % 6
				e.root.Position = UDim2.new(col * 0.5, if col == 0 then pad else 30, 0, top + row * tall)
				e.root.Size = UDim2.new(0.5, -pad - 30, 0, tall - (if small then 6 else 14))
				e.name.TextSize = if small then 34 else 42
			end
			leaveFallen.root.AnchorPoint = Vector2.new(0.5, 1)
			leaveFallen.root.Position = UDim2.new(0.5, 0, 1, if small then -18 else -44)
			leaveFallen.resize(300, 54, 34)
		end,
	}
end

return Menu
