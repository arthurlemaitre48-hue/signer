--!strict
-- What you need in a fight, and nothing when you do not need it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Saltgrave")
local Config = require(Shared:WaitForChild("Config"))
local Types = require(Shared:WaitForChild("Types"))

local Theme = require(script.Parent.Theme)
local Carve = require(script.Parent.Carve)
local Bar = require(script.Parent.Bar)
local Icons = require(script.Parent.Icons)
local Runes = require(script.Parent.Runes)
local Tally = require(script.Parent.Tally)

local C = Theme.Color
local Hud = {}

local REST_AFTER = 7 -- seconds of calm before it fades
local HEADS = 5 -- small bars over enemies at one time

export type Hud = {
	setShown: (boolean) -> (),
	setProfile: (Types.ProfileView) -> (),
	setPrompt: (string?) -> (),
	setLock: (Model?) -> (),
	setBoss: (Model?) -> (),
	stir: () -> (),
	step: (now: number) -> (),
	layout: (Theme.View) -> (),
}

type Slot = { root: Frame, name: TextLabel }
type Head = { gui: BillboardGui, bar: Bar.Bar, model: Model? }

local function number(model: Instance, key: string): number?
	local v = model:GetAttribute(key)
	return if type(v) == "number" then v else nil
end

local function slot(parent: Instance, name: string): Slot
	local root = Theme.frame(parent, { name = name })
	local pit = Theme.frame(root, { name = "Pit", color = Color3.fromRGB(10, 9, 8), alpha = 0.3, z = 1 })
	Theme.gradient(pit, Theme.colors(Color3.fromRGB(150, 140, 128), Color3.new(1, 1, 1)), nil, 90)
	Theme.stroke(pit, C.Iron, 1, 0.15)
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 1) } do
		Carve.corner(root, corner, 30, 3)
	end
	local label = Theme.text(root, { name = "Label", color = C.Bone, z = 6 })
	Theme.stroke(label, C.Night, 1, 0.35, true)
	return { root = root, name = label }
end

function Hud.new(parent: Instance, worldParent: Instance): Hud
	local vitals = Theme.group(parent, { name = "Vitals", visible = false })
	local health = Bar.new(vitals, "Health", { lit = C.BloodLit, deep = Color3.fromRGB(104, 28, 21), z = 2 })
	local stamina = Bar.new(vitals, "Stamina", { lit = C.FrostLit, deep = C.Frost, z = 2 })

	local kit = Theme.group(parent, { name = "Kit", visible = false })
	local arm, horn = slot(kit, "Weapon"), slot(kit, "Horn")
	local arms: { [string]: Frame } = {}
	Icons.draw(horn.root, "Horn", 70)
	horn.name.TextXAlignment = Enum.TextXAlignment.Right
	horn.name.TextYAlignment = Enum.TextYAlignment.Bottom

	local purse = Theme.group(parent, { name = "Purse", visible = false })
	local hush = Theme.frame(purse, { name = "Hush", color = C.Night, anchor = Vector2.new(0, 1), pos = UDim2.fromScale(0, 1), z = 0 })
	Theme.gradient(hush, nil, Theme.alphas({ { 0, 1 }, { 0.5, 0.5 }, { 0.8, 0.35 }, { 1, 1 } }), 0)
	for _, y in { 0, 1 } do
		local edge = Theme.frame(hush, { name = "Edge", color = C.IronLit, size = UDim2.new(1, 0, 0, 1), pos = UDim2.new(0, 0, y, -y) })
		Theme.gradient(edge, nil, Theme.alphas({ { 0, 1 }, { 0.7, 0.35 }, { 1, 1 } }), 0)
	end
	local coin = Icons.coin(purse, 26)
	local tally = Tally.new(purse)
	local gain = Theme.text(purse, { name = "Gain", x = Enum.TextXAlignment.Right, color = C.Ember, alpha = 1 })

	local prompt = Theme.group(parent, { name = "Prompt", anchor = Vector2.new(0.5, 0.5), visible = false })
	Carve.smoke(prompt, 0.25, true)
	Carve.rule(prompt, UDim2.new(0.5, 0, 0, 1), UDim2.new(0.8, 0, 0, 1))
	Carve.rule(prompt, UDim2.new(0.5, 0, 1, -1), UDim2.new(0.8, 0, 0, 1))
	local cap = Theme.frame(prompt, { name = "Key", color = Color3.fromRGB(18, 15, 13), anchor = Vector2.new(0, 0.5), z = 3 })
	Theme.stroke(cap, C.IronLit, 1, 0.2)
	Carve.edges(cap, true, 0.7, 2)
	local capText = Theme.text(cap, { name = "KeyText", x = Enum.TextXAlignment.Center, face = Theme.Face.BodyBold, z = 4 })
	local promptText = Theme.text(prompt, { name = "Words", z = 3 })
	Theme.stroke(promptText, C.Night, 1, 0.35, true)

	-- Lock mark
	local mark = Instance.new("BillboardGui")
	mark.Name = "SaltgraveLockMark"
	mark.AlwaysOnTop = true
	mark.LightInfluence = 0
	mark.ResetOnSpawn = false
	mark.Size = UDim2.fromOffset(40, 40)
	mark.Enabled = false
	mark.Parent = worldParent
	Carve.bead(mark, UDim2.fromScale(0.5, 0.5), 7, Color3.fromRGB(255, 190, 120), 3)
	-- Ing: four cuts that close round a small fire.
	local ing = Runes.line(mark, "ng", { height = 40, thickness = 3.2, runes = true, color = C.Bone, shade = C.EmberDeep })
	ing.root.AnchorPoint = Vector2.new(0.5, 0.5)
	ing.root.Position = UDim2.fromScale(0.5, 0.5)

	local heads: { Head } = {}
	for i = 1, HEADS do
		local gui = Instance.new("BillboardGui")
		gui.Name = "SaltgraveHead" .. i
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		gui.ResetOnSpawn = false
		gui.StudsOffsetWorldSpace = Vector3.new(0, 1.7, 0)
		gui.Enabled = false
		gui.Parent = worldParent
		local bar = Bar.new(gui, "Bar", { lit = C.BloodLit, deep = Color3.fromRGB(104, 28, 21), plain = true })
		bar.root.Size = UDim2.new(1, -4, 0, 6)
		bar.root.Position = UDim2.fromOffset(2, 2)
		heads[i] = { gui = gui, bar = bar, model = nil }
	end

	local shown, compact, scale = false, false, 1
	local calmSince = 0
	local vitalsOn, purseOn = false, false
	local lock: Model?, boss: Model? = nil, nil
	local lastHp: number?, lastSt: number?, lastDrinks: number?, lastWeapon: string? = nil, nil, nil, nil
	local toll: number? = nil
	local gainSum, gainToken = 0, 0
	local promptNow: string? = nil
	local seen: { [Model]: { hp: number, hurt: number } } = setmetatable({}, { __mode = "k" }) :: any
	local nextScan = 0
	local fullWidth = 420
	local widest = -1

	local function stir()
		calmSince = os.clock()
	end

	local function setVitals(on: boolean)
		if on ~= vitalsOn then
			vitalsOn = on
			Theme.show(vitals, on, if on then 0.25 else 1.4)
			Theme.show(kit, on, if on then 0.25 else 1.4)
		end
		if on ~= purseOn then
			purseOn = on
			Theme.show(purse, on, if on then 0.25 else 1.4)
		end
	end

	local function setWeapon(id: string)
		if not arms[id] then
			arms[id] = Icons.draw(arm.root, id, 84)
			local s = arm.root.Size.X.Offset
			Theme.scaler(arms[id], if s > 0 then s / 112 else 1)
		end
		for key, art in arms do
			art.Visible = key == id
		end
		local def = Config.Weapons[id]
		arm.name.Text = if def then def.title else id
	end

	local function readPlayer(now: number)
		local model = Players.LocalPlayer.Character
		if not model then
			return
		end
		local hp, most = number(model, "HP"), number(model, "MaxHP")
		if hp and most and most > 0 then
			if lastHp and hp < lastHp - 0.5 then
				health.flash()
			end
			if hp ~= lastHp or hp < most then
				stir()
			end
			lastHp = hp
			health.set(hp, most)
			-- A stronger body has a longer bar.
			local st, mostSt = number(model, "Stamina"), number(model, "MaxStamina")
			local key = most * 1000 + (mostSt or 0)
			if key ~= widest then
				widest = key
				health.resize(math.min(fullWidth * (0.8 + 0.2 * most / Config.BaseHealth), fullWidth * 1.7), if compact then 13 else 14)
				stamina.resize(math.min(fullWidth * 0.8 * (0.8 + 0.2 * (mostSt or Config.BaseStamina) / Config.BaseStamina), fullWidth * 1.4), if compact then 9 else 9)
			end
			if st and mostSt then
				if lastSt and st < lastSt - 0.01 then
					stir()
				end
				lastSt = st
				stamina.set(st, mostSt)
			end
		end
		local drinks = number(model, "Drinks")
		if drinks and drinks ~= lastDrinks then
			lastDrinks = drinks
			stir()
			horn.name.Text = tostring(drinks)
			horn.name.TextColor3 = if drinks > 0 then C.Bone else C.BloodLit
			local art = horn.root:FindFirstChild("Horn")
			if art and art:IsA("Frame") then
				-- An empty horn goes grey.
				for _, cut in art:GetChildren() do
					if cut:IsA("Frame") then
						cut.BackgroundTransparency = if drinks > 0 then 0 else 0.7
					end
				end
			end
		end
		local weapon = model:GetAttribute("Weapon")
		if type(weapon) == "string" and weapon ~= lastWeapon then
			lastWeapon = weapon
			setWeapon(weapon)
			stir()
		end
		if lock then
			calmSince = now
		end
	end

	local function readHeads(now: number)
		local wanted: { Model } = {}
		for _, model in CollectionService:GetTagged("Combatant") do
			if model:IsA("Model") and model:GetAttribute("Team") == "Dead" and model ~= boss and not model:GetAttribute("IsBoss") then
				local hp = number(model, "HP")
				if hp then
					local s = seen[model]
					if not s then
						s = { hp = hp, hurt = -100 }
						seen[model] = s
					end
					if hp < s.hp then
						s.hurt = now
					end
					s.hp = hp
					local age = now - s.hurt
					if #wanted < HEADS and ((hp > 0 and (age < 6 or model == lock)) or (hp <= 0 and age < 1)) then
						table.insert(wanted, model)
					end
				end
			end
		end
		-- Keep a bar on the enemy it already belongs to.
		for _, h in heads do
			local at = if h.model then table.find(wanted, h.model) else nil
			if at then
				table.remove(wanted, at)
			else
				h.model = nil
			end
		end
		for _, h in heads do
			if not h.model and #wanted > 0 then
				local model = table.remove(wanted) :: Model
				h.model = model
				local head = model:FindFirstChild("Head")
				local over: Instance? = if head and head:IsA("BasePart") then head else model.PrimaryPart
				if over then
					h.gui.Adornee = over
				end
			end
			h.gui.Enabled = shown and h.model ~= nil
		end
	end

	return {
		stir = stir,
		setShown = function(v: boolean)
			shown = v
			if v then
				stir()
			else
				setVitals(false)
				for _, h in heads do
					h.gui.Enabled = false
				end
			end
			mark.Enabled = v and lock ~= nil
			Theme.show(prompt, v and promptNow ~= nil, 0.2)
		end,
		setProfile = function(view: Types.ProfileView)
			local ch = view.character
			if not ch then
				toll = nil
				return
			end
			local before = toll
			toll = ch.toll
			tally.set(ch.toll, before == nil)
			if before and ch.toll > before then
				gainToken += 1
				local token = gainToken
				gainSum += ch.toll - before
				gain.Text = "+" .. Theme.whole(gainSum)
				gain.TextTransparency = 0
				task.delay(1.8, function()
					if token == gainToken then
						gainSum = 0
						Theme.tween(gain, 0.8, { TextTransparency = 1 })
					end
				end)
			end
			if before ~= ch.toll then
				stir()
			end
		end,
		setPrompt = function(text: string?)
			if text == "" then
				text = nil
			end
			if text == promptNow then
				return
			end
			promptNow = text
			if text then
				-- "[E] Rest" shows E as a key cap. Anything else is shown as it is.
				local key, rest = string.match(text, "^%[(.-)%]%s*(.*)$")
				local words = rest or text
				local px = if compact then 26 else 29
				promptText.TextXAlignment = if key then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
				promptText.Text = words
				promptText.TextSize = px
				cap.Visible = key ~= nil
				local wordsWide = math.max(#words * px * 0.44, 40)
				local capWide = 0
				if key then
					capText.Text = key
					capText.TextSize = px * 0.8
					capWide = math.max(px * 1.4, #key * px * 0.52 + 16)
					cap.Size = UDim2.fromOffset(capWide, px * 1.35)
				end
				local total = wordsWide + (if key then capWide + 14 else 0)
				prompt.Size = UDim2.fromOffset(total + 180, px * 2.1)
				cap.Position = UDim2.new(0.5, -total / 2, 0.5, 0)
				promptText.Size = UDim2.new(0, wordsWide, 1, 0)
				promptText.Position = UDim2.new(0.5, total / 2 - wordsWide, 0, 0)
			end
			Theme.show(prompt, shown and text ~= nil, 0.2)
		end,
		setLock = function(model: Model?)
			lock = model
			local part: BasePart? = nil
			if model then
				local torso = model:FindFirstChild("UpperTorso")
				part = if torso and torso:IsA("BasePart") then torso else model.PrimaryPart
			end
			if part then
				mark.Adornee = part
			end
			mark.Enabled = shown and part ~= nil
			stir()
		end,
		setBoss = function(model: Model?)
			boss = model
		end,
		step = function(now: number)
			if not shown then
				return
			end
			readPlayer(now)
			setVitals(now - calmSince < REST_AFTER)
			if now >= nextScan then
				nextScan = now + 0.1
				readHeads(now)
			end
			for _, h in heads do
				local m = h.model
				if m then
					local hp, most = number(m, "HP"), number(m, "MaxHP")
					if hp and most then
						h.bar.set(hp, most)
					end
				end
			end
		end,
		layout = function(view: Theme.View)
			compact, scale = view.compact, view.scale
			local small = view.compact
			widest = -1
			fullWidth = if small then 330 else 470
			vitals.Size = UDim2.fromOffset(fullWidth * 1.7 + 40, 60)
			-- Beside Roblox's own buttons on a small window, under them on a large one.
			local x = if small then math.max(view.left, view.barLeft) + 16 else 64 + view.left
			local y = if small then view.top + 18 else math.max(70, view.barHeight + 12) + view.top
			vitals.Position = UDim2.fromOffset(x - 12, y - 10)
			health.root.Position = UDim2.fromOffset(12, 12)
			stamina.root.Position = UDim2.fromOffset(12, if small then 36 else 38)
			health.resize(fullWidth, 14)
			stamina.resize(fullWidth * 0.8, 9)

			local s = if small then 62 else 104
			arm.root.Size = UDim2.fromOffset(s, s)
			arm.root.Position = UDim2.fromOffset(4, 4)
			horn.root.Size = UDim2.fromOffset(s * 0.8, s * 0.8)
			horn.root.Position = UDim2.fromOffset(s + 22, 4 + s * 0.2)
			horn.name.TextSize = if small then 25 else 32
			horn.name.Size = UDim2.new(1, -6, 1, 0)
			arm.name.Visible = not small
			arm.name.FontFace = Theme.Face.Display
			arm.name.TextSize = 32
			arm.name.Position = UDim2.new(0, 0, 1, 6)
			arm.name.Size = UDim2.fromOffset(300, 38)
			kit.Size = UDim2.fromOffset(if small then 160 else 320, s + (if small then 8 else 54))
			if view.touch or small then
				kit.AnchorPoint = Vector2.zero
				kit.Position = UDim2.fromOffset(x - 4, y + 48)
			else
				kit.AnchorPoint = Vector2.new(0, 1)
				kit.Position = UDim2.new(0, 60 + view.left, 1, -(52 + view.bottom))
			end
			local art = horn.root:FindFirstChild("Horn")
			if art then
				local us = art:FindFirstChildOfClass("UIScale") or Theme.scaler(art :: Frame, 1)
				us.Scale = s / 104
			end
			for _, frame in arms do
				local us = frame:FindFirstChildOfClass("UIScale")
				if us then
					us.Scale = s / 112
				end
			end

			local px = if small then 30 else 38
			tally.resize(px)
			purse.Size = UDim2.fromOffset(if small then 220 else 270, px * 1.2 + 44)
			tally.root.AnchorPoint = Vector2.new(1, 1)
			hush.Size = UDim2.new(1, 0, 0, px * 1.25 + 8)
			tally.root.Position = UDim2.new(1, -58, 1, -4)
			coin.AnchorPoint = Vector2.new(1, 0.5)
			coin.Position = UDim2.new(1, -18, 1, -px * 0.625 - 4)
			gain.TextSize = if small then 24 else 28
			gain.Size = UDim2.new(1, -60, 0, 34)
			if view.touch or small then
				purse.AnchorPoint = Vector2.new(1, 0)
				purse.Position = UDim2.new(1, -(12 + view.right), 0, view.top - 22)
				gain.Visible = false -- the counter itself is enough on a phone
			else
				purse.AnchorPoint = Vector2.new(1, 1)
				purse.Position = UDim2.new(1, -(56 + view.right), 1, -(52 + view.bottom))
				gain.Position = UDim2.new(0, 0, 0, 2)
				gain.Visible = true
			end
			prompt.Position = UDim2.fromScale(0.5, if small then 0.56 else 0.7)
			for _, h in heads do
				h.gui.Size = UDim2.fromOffset(math.max(56, 110 * scale), 10)
			end
			mark.Size = UDim2.fromOffset(40, 40)
		end,
	}
end

return Hud
