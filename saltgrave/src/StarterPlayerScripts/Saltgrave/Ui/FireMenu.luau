--!strict
-- Rest at a shorefire: grow, work the iron, travel, or stand up again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Saltgrave")
local Config = require(Shared:WaitForChild("Config"))
local Rules = require(Shared:WaitForChild("Rules"))
local Types = require(Shared:WaitForChild("Types"))

local Theme = require(script.Parent.Theme)
local Carve = require(script.Parent.Carve)
local Button = require(script.Parent.Button)
local Runes = require(script.Parent.Runes)
local Focus = require(script.Parent.Focus)
local Icons = require(script.Parent.Icons)
local Settings = require(script.Parent.Settings)
local Words = require(script.Parent.Words)

local C = Theme.Color
local FireMenu = {}

type Page = "Strength" | "Iron" | "Passage" | "Settings"
type Pair = { root: Frame, name: TextLabel, before: TextLabel, arrow: Frame, after: TextLabel }

export type Acts = {
	raise: (Types.StatName) -> boolean,
	upgrade: (string) -> boolean,
	equip: (string) -> boolean,
	travel: (string) -> boolean,
	leave: () -> (),
	menu: () -> (),
}

export type FireMenu = {
	open: (fireId: string, title: string) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	setProfile: (Types.ProfileView) -> (),
	layout: (Theme.View) -> (),
	goTo: (Page) -> (),
}

local COUNT = { "One swallow", "Two swallows", "Three swallows", "Four swallows", "Five swallows", "Six swallows" }

-- name, value now, a small worn arrow, value after
local function pair(parent: Instance, name: string): Pair
	local root = Theme.frame(parent, { name = name })
	local label = Theme.text(root, { name = "Name", text = name, color = C.BoneDim, size = UDim2.fromScale(0.5, 1) })
	local before = Theme.text(root, { name = "Before", x = Enum.TextXAlignment.Right, size = UDim2.fromScale(0.7, 1) })
	local arrow = Theme.frame(root, { name = "Arrow", size = UDim2.fromOffset(18, 14), pos = UDim2.fromScale(0.78, 0.5), anchor = Vector2.new(0.5, 0.5) })
	Runes.cut(arrow, 0, 7, 17, 7, 2.5, C.IronLit, C.Iron)
	Runes.cut(arrow, 10, 1, 17, 7, 2.5, C.IronLit, C.Iron)
	Runes.cut(arrow, 10, 13, 17, 7, 2.5, C.IronLit, C.Iron)
	local after = Theme.text(root, { name = "After", x = Enum.TextXAlignment.Right, color = C.Ember, size = UDim2.fromScale(1, 1) })
	local under = Theme.frame(root, { name = "Under", color = C.IronLit, alpha = 0.86, size = UDim2.new(1, 0, 0, 1), pos = UDim2.new(0, 0, 1, -1) })
	under.ZIndex = 0
	return { root = root, name = label, before = before, arrow = arrow, after = after }
end

local function setPair(p: Pair, before: string, after: string?)
	local changes = after ~= nil and after ~= before
	p.before.Text = before
	p.after.Text = if changes then after :: string else ""
	p.arrow.Visible = changes
	p.name.TextColor3 = if changes then C.Bone else C.BoneDim
end

local function valueOf(s: Types.Stats, stat: Types.StatName): number
	return if stat == "Vigor" then s.Vigor elseif stat == "Breath" then s.Breath elseif stat == "Might" then s.Might else s.Resolve
end

function FireMenu.new(parent: Instance, settings: Settings.Settings, acts: Acts): FireMenu
	local group = Theme.group(parent, { name = "Fire", visible = false })
	local free = Button.bare(group, "FreeMouse")
	free.Modal = true
	free.Selectable = false
	free.Size = UDim2.fromScale(1, 1)
	free.ZIndex = 0
	local dusk = Theme.frame(group, { name = "Dusk", color = C.Night, z = 0 })
	Theme.gradient(dusk, nil, Theme.alphas({ { 0, 0.12 }, { 0.35, 0.4 }, { 1, 0.35 } }), 0)
	local warm = Theme.frame(group, { name = "Warm", color = Color3.fromRGB(140, 62, 24), size = UDim2.fromScale(1, 0.6), pos = UDim2.fromScale(0, 0.4), z = 0 })
	Theme.gradient(warm, nil, Theme.alphas({ { 0, 1 }, { 1, 0.78 } }), 90)

	-- Left: the place, the horn, the choices
	local side = Theme.frame(group, { name = "Side", z = 2 })
	local place = Theme.text(side, { name = "Place", face = Theme.Face.Display })
	local hornLine = Theme.text(side, { name = "Horn", color = C.BoneDim, face = Theme.Face.BodyItalic, y = Enum.TextYAlignment.Top, wrap = true })
	local sideRule = Theme.frame(side, { name = "Rule", color = C.IronLit, size = UDim2.new(1, 0, 0, 1) })
	Theme.gradient(sideRule, nil, Theme.alphas({ { 0, 0.3 }, { 1, 1 } }), 0)

	local sheet, inner = Carve.sheet(group, { seed = 71, z = 2 })
	local pages: { [string]: CanvasGroup } = {}
	for _, name in { "Strength", "Iron", "Passage" } do
		pages[name] = Theme.group(inner, { name = name, visible = false })
	end
	local wall = Theme.group(group, { name = "SettingsPage", visible = false, z = 5 })
	local wallDark = Theme.frame(wall, { name = "Dark", color = C.Night, alpha = 0.3, z = 0 })
	wallDark.Active = true

	local profile: Types.ProfileView? = nil
	local opened, busy = false, false
	local page: Page = "Strength"
	local here = ""
	local chosen: Types.StatName = "Vigor"
	local shownStat: Types.StatName = "Vigor"
	local weapon = "Axe"
	local refresh: () -> ()
	local goTo: (Page) -> ()

	-- One request at a time. The answer arrives as a new profile.
	local function ask(fn: () -> boolean, sound: string?)
		if busy then
			return
		end
		busy = true
		refresh()
		task.spawn(function()
			local ok, granted = pcall(fn)
			busy = false
			if ok and granted then
				if sound then
					Button.sound(sound)
				end
			else
				Button.sound("ui_back")
			end
			refresh()
		end)
	end

	local tabs: { Button.Button } = {}
	local function tab(name: string, text: string, fn: () -> ())
		table.insert(tabs, Button.option(side, name, text, fn, { left = true }))
	end
	tab("Strength", "Strength", function()
		goTo("Strength" :: Page)
	end)
	tab("Iron", "Iron", function()
		goTo("Iron" :: Page)
	end)
	tab("Passage", "Passage", function()
		goTo("Passage" :: Page)
	end)
	tab("Settings", "Settings", function()
		goTo("Settings" :: Page)
	end)
	tab("Shore", "Leave for the title", function()
		acts.menu()
	end)
	tab("Rise", "Stand up", function()
		acts.leave()
	end)
	Button.chain(tabs)

	-- Strength: what you are on the left, what you would be on the right
	local strength = pages.Strength
	local levelPair, heldPair, costPair = pair(strength, "Level"), pair(strength, "Toll"), pair(strength, "Asked")
	local statRows: { { stat: Types.StatName, button: Button.Button, value: TextLabel } } = {}
	for _, stat in Rules.StatNames do
		local words = Words.Stats[stat]
		local b = Button.option(strength, stat, stat, function()
			chosen, shownStat = stat, stat
			refresh()
		end, { left = true })
		b.onFocus = function()
			shownStat = stat
			refresh()
		end
		local rune = Runes.line(b.root, words.rune, { height = 26, thickness = 3.5, runes = true, color = C.BoneDim, shade = C.Iron, z = 5 })
		rune.root.AnchorPoint = Vector2.new(0.5, 0.5)
		rune.root.Position = UDim2.new(0, 28, 0.5, 0)
		local label = b.root:FindFirstChild("Label") :: TextLabel
		label.Position = UDim2.fromOffset(62, 0)
		local value = Theme.text(b.root, { name = "Value", x = Enum.TextXAlignment.Right, size = UDim2.new(1, -20, 1, 0), z = 5 })
		table.insert(statRows, { stat = stat, button = b, value = value })
	end
	local derived = { pair(strength, "Health"), pair(strength, "Stamina"), pair(strength, "Power"), pair(strength, "Poise"), pair(strength, "Block holds") }
	local statLore = Theme.text(strength, { name = "Lore", color = C.BoneDim, face = Theme.Face.BodyItalic, wrap = true, line = 1.2 })
	local give = Button.plate(strength, "Give", "Give", function()
		local stat = chosen
		ask(function()
			return acts.raise(stat)
		end, "level_up")
	end)
	give.onFocus = function()
		shownStat = chosen
		refresh()
	end

	-- Iron
	local iron = pages.Iron
	local weaponRows: { { id: string, button: Button.Button, value: TextLabel } } = {}
	for _, id in { "Axe", "Oar" } do
		local b = Button.option(iron, id, Config.Weapons[id].title, function()
			weapon = id
			refresh()
		end, { left = true })
		local value = Theme.text(b.root, { name = "Value", px = 20, x = Enum.TextXAlignment.Right, color = C.BoneFaint, face = Theme.Face.BodyItalic, size = UDim2.new(1, -20, 1, 0), z = 5 })
		table.insert(weaponRows, { id = id, button = b, value = value })
	end
	local art: { [string]: Frame } = {}
	local artBox = Theme.frame(iron, { name = "Art", size = UDim2.fromOffset(200, 200) })
	Theme.stroke(artBox, C.Iron, 1, 0.5)
	Theme.frame(artBox, { name = "Pit", color = Color3.new(0, 0, 0), alpha = 0.55 })
	local artScale = Theme.scaler(artBox, 1)
	for _, id in { "Axe", "Oar" } do
		art[id] = Icons.draw(artBox, id, 170)
	end
	local edges: { Frame } = {}
	for i = 1, Config.WeaponMaxLevel do
		edges[i] = Carve.bead(iron, UDim2.new(), 15, C.Iron, 4)
	end
	local ironPairs = { pair(iron, "Power"), pair(iron, "Edge"), pair(iron, "Reach"), pair(iron, "Weight") }
	local ironLore = Theme.text(iron, { name = "Lore", color = C.BoneDim, face = Theme.Face.BodyItalic, wrap = true, line = 1.2 })
	local carry = Button.plate(iron, "Carry", "Carry it", function()
		local id = weapon
		ask(function()
			return acts.equip(id)
		end, "ui_press")
	end)
	local work = Button.plate(iron, "Work", "Work the edge", function()
		local id = weapon
		ask(function()
			return acts.upgrade(id)
		end, "level_up")
	end)

	-- Passage
	local passage = pages.Passage
	local fireRows: { { id: string, button: Button.Button, note: TextLabel } } = {}
	local passageLore = Theme.text(passage, { name = "Lore", color = C.BoneDim, face = Theme.Face.BodyItalic, wrap = true, line = 1.2 })
	local everyFire: { string } = {}
	for _, chapter in Words.FireOrder do
		for _, id in chapter do
			table.insert(everyFire, id)
		end
	end
	for _, id in everyFire do
		local b = Button.option(passage, id, id, function()
			ask(function()
				return acts.travel(id)
			end)
		end, { left = true })
		b.onFocus = function()
			local lit = profile and profile.character and table.find(profile.character.fires, id)
			passageLore.Text = if lit then Words.Fires[id] or "" else "No light there yet."
		end
		local note = Theme.text(b.root, { name = "Note", x = Enum.TextXAlignment.Right, color = C.BoneFaint, face = Theme.Face.BodyItalic, size = UDim2.new(1, -20, 1, 0), z = 5 })
		table.insert(fireRows, { id = id, button = b, note = note })
	end

	local function firstOn(p: Page): GuiObject
		if p == "Strength" then
			return statRows[1].button.root
		elseif p == "Iron" then
			return weaponRows[1].button.root
		elseif p == "Passage" then
			for _, r in fireRows do
				if r.button.root.Visible then
					return r.button.root
				end
			end
		end
		return settings.first
	end

	-- Selection paths: tabs on the left, sheet on the right.
	local statButtons, weaponButtons = {}, {}
	for _, r in statRows do
		table.insert(statButtons, r.button)
	end
	table.insert(statButtons, give)
	for _, r in weaponRows do
		table.insert(weaponButtons, r.button)
	end
	table.insert(weaponButtons, carry)
	table.insert(weaponButtons, work)
	for i, listOf in { statButtons, weaponButtons } do
		Button.chain(listOf)
		for _, b in listOf do
			b.root.NextSelectionLeft = tabs[i].root
		end
	end

	-- Another chapter, other fires. The rest are out of reach and not shown.
	local fireStep = 96
	local fireLeft, fireTop = 0, 0
	local function layFires()
		local open = Words.open()
		local listOf: { Button.Button } = {}
		for _, r in fireRows do
			local at = table.find(open, r.id)
			r.button.root.Visible = at ~= nil
			if at then
				r.button.root.Position = UDim2.fromOffset(fireLeft, fireTop + (at - 1) * fireStep)
				r.button.root.NextSelectionLeft = tabs[3].root
				table.insert(listOf, r.button)
			end
		end
		Button.chain(listOf)
	end

	function goTo(next: Page)
		page = next
		for name, g in pages do
			Theme.show(g, name == next, 0.25)
		end
		for i, name in { "Strength", "Iron", "Passage" } do
			tabs[i].setLit(name == next)
		end
		Theme.show(wall, next == "Settings", 0.3)
		if next == "Settings" then
			settings.hang(wall, function()
				goTo("Strength" :: Page)
				Focus.enter(tabs[4].root)
			end)
			Focus.enter(settings.first)
		else
			for _, t in tabs do
				t.root.NextSelectionRight = firstOn(next)
			end
		end
		refresh()
	end

	Focus.onBack(function()
		if not opened then
			return false
		end
		Button.sound("ui_back")
		if page == "Settings" then
			goTo("Strength" :: Page)
			Focus.enter(tabs[4].root)
		else
			acts.leave()
		end
		return true
	end)

	function refresh()
		local p = profile
		local ch = p and p.character
		if not p or not ch then
			return
		end
		local n = ch.drinks
		hornLine.Text = "The horn is warm. " .. (COUNT[n] or (n .. " swallows")) .. "."

		-- Strength
		local after: Types.Stats = table.clone(ch.stats)
		if shownStat == "Vigor" then
			after.Vigor += 1
		elseif shownStat == "Breath" then
			after.Breath += 1
		elseif shownStat == "Might" then
			after.Might += 1
		else
			after.Resolve += 1
		end
		local full = valueOf(ch.stats, shownStat) >= Config.MaxStat
		local showAfter = not full
		setPair(levelPair, tostring(p.level), if showAfter then tostring(p.level + 1) else nil)
		setPair(heldPair, Theme.whole(ch.toll), if showAfter and ch.toll >= p.nextCost then Theme.whole(ch.toll - p.nextCost) else nil)
		setPair(costPair, Theme.whole(p.nextCost))
		costPair.before.TextColor3 = if ch.toll >= p.nextCost then C.Bone else C.BloodLit
		for _, row in statRows do
			local v = valueOf(ch.stats, row.stat)
			row.value.Text = if row.stat == shownStat and showAfter then v .. "  ›  " .. (v + 1) else tostring(v)
			row.value.TextColor3 = if row.stat == shownStat and showAfter then C.Ember else C.Bone
			row.button.setLit(row.stat == chosen)
		end
		local level = ch.weapons[ch.weapon] or 0
		local function numbers(s: Types.Stats): { string }
			return {
				tostring(Rules.maxHealth(s)),
				tostring(Rules.maxStamina(s)),
				string.format("%.1f", Rules.power(s, ch.weapon, level)),
				tostring(Rules.maxPoise(s)),
				math.floor(Rules.blockReduction(s) * 100 + 0.5) .. "%",
			}
		end
		local now, next = numbers(ch.stats), numbers(after)
		for i, d in derived do
			setPair(d, now[i], if showAfter then next[i] else nil)
		end
		statLore.Text = Words.Stats[shownStat].says
		local enough = ch.toll >= p.nextCost
		local capped = valueOf(ch.stats, chosen) >= Config.MaxStat
		give.setText(if capped then "Nothing left to add" elseif enough then "Give " .. Theme.whole(p.nextCost) .. " toll to " .. chosen else Theme.whole(p.nextCost - ch.toll) .. " toll short")
		give.setEnabled(enough and not capped and not busy)

		-- Iron
		if ch.weapons[weapon] == nil then
			weapon = ch.weapon
		end
		for _, row in weaponRows do
			row.button.root.Visible = ch.weapons[row.id] ~= nil
			row.value.Text = if row.id == ch.weapon then "in hand" else ""
			row.button.setLit(row.id == weapon)
		end
		local def, own = Config.Weapons[weapon], ch.weapons[weapon] or 0
		if def then
			local top = own >= Config.WeaponMaxLevel
			local cost = Rules.weaponCost(own)
			for id, a in art do
				a.Visible = id == weapon
			end
			for i, bead in edges do
				bead.BackgroundColor3 = if i <= own then C.Ember else C.Iron
				bead.BackgroundTransparency = if i <= own then 0 else 0.4
			end
			setPair(ironPairs[1], string.format("%.1f", Rules.power(ch.stats, weapon, own)), if top then nil else string.format("%.1f", Rules.power(ch.stats, weapon, own + 1)))
			setPair(ironPairs[2], tostring(own), if top then nil else tostring(own + 1))
			setPair(ironPairs[3], if def.reach > 0 then "Long" else "Short")
			setPair(ironPairs[4], if def.speed < 1 then "Slow" else "Even")
			ironLore.Text = Words.Weapons[weapon] or ""
			carry.setText(if ch.weapon == weapon then "In hand" else "Carry it")
			carry.setEnabled(ch.weapon ~= weapon and not busy)
			work.setText(if top then "Nothing left to grind" elseif ch.toll >= cost then "Work the edge, " .. Theme.whole(cost) .. " toll" else Theme.whole(cost - ch.toll) .. " toll short")
			work.setEnabled(not top and ch.toll >= cost and not busy)
		end

		-- Passage
		for _, row in fireRows do
			local lit = table.find(ch.fires, row.id) ~= nil
			row.button.setText(if lit then Words.fire(row.id) else "A dark place")
			row.note.Text = if row.id == here then "you are here" elseif lit then "lit" else ""
			row.button.setEnabled(lit and row.id ~= here and not busy)
		end
	end

	return {
		open = function(fireId: string, title: string)
			here = fireId
			place.Text = if title ~= "" then title else Words.fire(fireId)
			passageLore.Text = Words.Fires[fireId] or ""
			opened = true
			layFires()
			local ch = profile and profile.character
			if ch then
				weapon = ch.weapon
			end
			goTo("Strength" :: Page)
			Focus.enter(tabs[1].root)
			Theme.show(group, true, 0.6)
		end,
		close = function()
			if opened then
				opened = false
				Focus.leave()
				Theme.show(group, false, 0.4)
			end
		end,
		isOpen = function()
			return opened
		end,
		setProfile = function(view: Types.ProfileView)
			profile = view
			refresh()
		end,
		goTo = goTo,
		layout = function(view: Theme.View)
			local small = view.compact
			local x = (if small then 28 else 120) + view.left
			local wide = if small then 290 else 430
			local top = if small then math.max(24, view.barHeight + 6) else 150
			side.Position = UDim2.fromOffset(x, top)
			side.Size = UDim2.new(0, wide, 1, -top)
			place.TextSize = if small then 46 else 78
			place.Size = UDim2.new(1, 0, 0, if small then 48 else 84)
			hornLine.TextSize = if small then 21 else 26
			hornLine.Position = UDim2.fromOffset(2, if small then 50 else 92)
			hornLine.Size = UDim2.new(1, 0, 0, if small then 46 else 60)
			sideRule.Position = UDim2.fromOffset(0, if small then 104 else 158)
			local start = if small then 114 else 184
			local tall = if small then math.min(62, (view.h - top - start - 14 - view.bottom) / #tabs) else 68
			for i, t in tabs do
				-- The way out stands a little apart.
				local apart = if i > 4 and not small then 24 else 0
				t.root.Position = UDim2.fromOffset(0, start + (i - 1) * tall + apart)
				t.resize(wide, tall - 6, if small then 30 else 38)
			end

			local left = x + wide + (if small then 30 else 110)
			local width = math.min(view.w - left - view.right - (if small then 24 else 120), 1160)
			local high = if small then view.h - 36 - view.bottom else 760
			sheet.Position = UDim2.fromOffset(left, if small then 18 else (view.h - high) / 2)
			sheet.Size = UDim2.fromOffset(width, high)
			local pad = if small then 38 else 76
			local px = if small then 25 else 29
			local middle = if small then 34 else 70 -- between the columns
			local half = (width - pad * 2 - middle) / 2
			local right = pad + half + middle
			local function lay(p: Pair, px_: number, atX: number, atY: number, h: number)
				p.root.Position = UDim2.fromOffset(atX, atY)
				p.root.Size = UDim2.fromOffset(half, h)
				p.name.TextSize = px_
				p.before.TextSize = px_
				p.after.TextSize = px_
			end
			local row = if small then 44 else 54
			local y0 = if small then 34 else 70
			for i, p in { levelPair, heldPair, costPair } do
				lay(p, px, pad, y0 + (i - 1) * row, row - 6)
			end
			local statTop = y0 + 3 * row + (if small then 16 else 40)
			local statTall = if small then 56 else 68
			for i, r in statRows do
				r.button.root.Position = UDim2.fromOffset(pad, statTop + (i - 1) * statTall)
				r.button.resize(half, statTall - 6, if small then 30 else 36)
				r.value.TextSize = if small then 25 else 30
			end
			for i, p in derived do
				lay(p, px, right, y0 + (i - 1) * row, row - 6)
			end
			statLore.TextSize = if small then 23 else 27
			statLore.TextYAlignment = Enum.TextYAlignment.Top
			statLore.Position = UDim2.fromOffset(right, y0 + 5 * row + (if small then 14 else 34))
			statLore.Size = UDim2.fromOffset(half, 130)
			give.root.AnchorPoint = Vector2.new(0.5, 1)
			give.root.Position = UDim2.new(0.5, 0, 1, if small then -28 else -62)
			give.resize(if small then 400 else 460, if small then 56 else 64, if small then 25 else 30)

			for i, r in weaponRows do
				r.button.root.Position = UDim2.fromOffset(pad, y0 + (i - 1) * statTall)
				r.button.resize(half, statTall - 6, if small then 28 else 34)
			end
			artScale.Scale = if small then 0.95 else 1.45
			artBox.Position = UDim2.fromOffset(pad, y0 + 2 * statTall + (if small then 22 else 44))
			for i, bead in edges do
				bead.Position = UDim2.fromOffset(right + 10 + (i - 1) * (if small then 34 else 42), y0 + 18)
			end
			for i, p in ironPairs do
				lay(p, px, right, y0 + (if small then 44 else 60) + (i - 1) * row, row - 6)
			end
			ironLore.TextSize = if small then 23 else 27
			ironLore.TextYAlignment = Enum.TextYAlignment.Top
			ironLore.Position = UDim2.fromOffset(right, y0 + (if small then 58 else 94) + 4 * row)
			ironLore.Size = UDim2.fromOffset(half, 130)
			local plateY = if small then -28 else -62
			carry.root.AnchorPoint = Vector2.new(0, 1)
			carry.root.Position = UDim2.new(0, pad, 1, plateY)
			carry.resize(half, if small then 56 else 64, if small then 25 else 30)
			work.root.AnchorPoint = Vector2.new(0, 1)
			work.root.Position = UDim2.new(0, right, 1, plateY)
			work.resize(half, if small then 56 else 64, if small then 25 else 30)

			fireLeft, fireTop, fireStep = pad, y0, if small then 74 else 96
			layFires()
			for _, r in fireRows do
				r.button.resize(width - pad * 2, if small then 64 else 80, if small then 34 else 42)
				r.note.TextSize = if small then 21 else 24
			end
			passageLore.TextSize = if small then 23 else 26
			passageLore.AnchorPoint = Vector2.new(0, 1)
			passageLore.Position = UDim2.new(0, pad + 26, 1, if small then -30 else -62)
			passageLore.Size = UDim2.new(1, -pad * 2 - 26, 0, 80)
		end,
	}
end

return FireMenu
