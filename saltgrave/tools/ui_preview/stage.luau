-- Runs the real Ui modules outside Roblox and writes what they built as JSON.
-- lune run stage.luau <project root> <out folder> <width> <height> <touch 0|1> <scene>
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local ROOT, OUT = process.args[1], process.args[2]
local W, H, TOUCH = tonumber(process.args[3]), tonumber(process.args[4]), process.args[5] == "1"
-- The analyzer's type list knows every scriptable member. Run tools/check.py once to fetch it.
local api, open = {}, nil
for line in string.gmatch(fs.readFile(ROOT .. "/.cache/globalTypes.d.luau"), "[^\n]+") do
	local class, super = string.match(line, "^declare extern type (%w+) extends (%w+) with")
	if class then
		open = { super = super, props = {} }
		api[class] = open
	elseif string.match(line, "^%S") then
		open = nil
	elseif open then
		local member = string.match(line, "^\t+(%w+):")
		if member then
			open.props[member] = true
		end
	end
end
local function known(class, prop)
	while class and api[class] do
		if api[class].props[prop] then
			return true
		end
		class = api[class].super
	end
	return false
end
local function isA(class, want)
	while class do
		if class == want then
			return true
		end
		class = api[class] and api[class].super
	end
	return want == "Instance"
end

-- Virtual time -------------------------------------------------------------
local clock, queue, tweens = 1000, {}, {}
local function later(s, fn, ...)
	table.insert(queue, { at = clock + math.max(s or 0, 0), fn = fn, args = table.pack(...) })
end
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		error(tostring(err) .. "\n" .. debug.traceback(co), 0)
	end
end
local task = {
	spawn = function(fn, ...)
		resume(coroutine.create(fn), ...)
	end,
	defer = function(fn, ...)
		later(0, fn, ...)
	end,
	delay = function(s, fn, ...)
		later(s, fn, ...)
	end,
	wait = function(s)
		local co = coroutine.running()
		later(s or 0, function()
			resume(co, s)
		end)
		return coroutine.yield()
	end,
}

local function signal()
	local s = { list = {} }
	function s:Connect(fn)
		local c = { Connected = true }
		self.list[c] = fn
		function c.Disconnect()
			c.Connected = false
			s.list[c] = nil
		end
		return c
	end
	function s:Fire(...)
		for _, fn in table.clone(self.list) do
			resume(coroutine.create(fn), ...)
		end
	end
	return s
end

-- Instances ----------------------------------------------------------------
local V2, UD2 = roblox.Vector2, roblox.UDim2
local DEFAULTS = {
	Visible = true, ZIndex = 1, Rotation = 0, BackgroundTransparency = 0, GroupTransparency = 0, Enabled = true, Transparency = 0,
	Size = UD2.new(), Position = UD2.new(), AnchorPoint = V2.new(0, 0), TextTransparency = 0, Scale = 1,
	AbsoluteSize = V2.new(0, 0), AbsolutePosition = V2.new(0, 0), ClipsDescendants = false,
}
local EVENTS = { MouseEnter = 1, MouseLeave = 1, MouseButton1Down = 1, MouseButton1Up = 1, Activated = 1, SelectionGained = 1, SelectionLost = 1, InputBegan = 1, InputEnded = 1, InputChanged = 1, RenderStepped = 1, Heartbeat = 1 }
local LOOSE = { GuiService = true, PlayerGui = true, BillboardGui = true } -- hold unscriptable or reference properties
local methods, meta = {}, {}
local function make(class, extra)
	assert(api[class], "no such class " .. class)
	return setmetatable({ __c = class, __p = { Name = class }, __k = {}, __a = {}, __e = {}, __x = extra or {} }, meta)
end
meta.__index = function(self, key)
	local class = rawget(self, "__c")
	if key == "ClassName" then
		return class
	elseif key == "Parent" then
		return rawget(self, "__up")
	end
	local x = rawget(self, "__x")[key]
	if x ~= nil then
		return x
	end
	if methods[key] then
		return methods[key]
	end
	if EVENTS[key] then
		local e = rawget(self, "__e")
		e[key] = e[key] or signal()
		return e[key]
	end
	local v = rawget(self, "__p")[key]
	if v ~= nil then
		return v
	end
	if known(class, key) or DEFAULTS[key] ~= nil or LOOSE[class] or class == "Player" then
		return DEFAULTS[key]
	end
	error(`{class} has no member {key}`, 2)
end
meta.__newindex = function(self, key, value)
	local class = rawget(self, "__c")
	if key == "Parent" then
		local up = rawget(self, "__up")
		if up then
			local at = table.find(rawget(up, "__k"), self)
			if at then
				table.remove(rawget(up, "__k"), at)
			end
		end
		rawset(self, "__up", value)
		if value then
			table.insert(rawget(value, "__k"), self)
		end
		return
	end
	assert(LOOSE[class] or known(class, key), `{class} cannot set {key}`)
	assert(value == value, key .. " is NaN")
	rawget(self, "__p")[key] = value
	if tweens[self] then
		tweens[self][key] = nil
	end
end
function methods:IsA(c)
	return isA(self.ClassName, c)
end
function methods:GetChildren()
	return table.clone(rawget(self, "__k"))
end
function methods:FindFirstChild(name)
	for _, c in rawget(self, "__k") do
		if c.Name == name then
			return c
		end
	end
	return nil
end
function methods:FindFirstChildOfClass(name)
	for _, c in rawget(self, "__k") do
		if c.ClassName == name then
			return c
		end
	end
	return nil
end
methods.WaitForChild = methods.FindFirstChild
function methods:Destroy()
	self.Parent = nil
	for _, c in table.clone(rawget(self, "__k")) do
		c:Destroy()
	end
end
function methods:GetAttribute(k)
	return rawget(self, "__a")[k]
end
function methods:SetAttribute(k, v)
	rawget(self, "__a")[k] = v
end
function methods:GetPropertyChangedSignal(k)
	local e = rawget(self, "__e")
	e["~" .. k] = e["~" .. k] or signal()
	return e["~" .. k]
end

-- Services -----------------------------------------------------------------
local E = roblox.Enum
local remotes, tagged = {}, {}
local function remote(name)
	if not remotes[name] then
		remotes[name] = {
			OnClientEvent = signal(),
			FireServer = function() end,
			InvokeServer = function()
				return true
			end,
		}
	end
	return remotes[name]
end
local playerGui = make("PlayerGui")
local player = make("Player")
playerGui.Parent = player
local guiService = make("GuiService")
rawget(guiService, "__p").TopbarInset = roblox.Rect.new(if TOUCH then 118 else 108, 0, W - 12, if TOUCH then 48 else 58)
local input = make("UserInputService", { GetFocusedTextBox = function() end, PreferredInput = if TOUCH then "Touch" else "KeyboardAndMouse" })
local run = make("RunService")
local services = {
	GuiService = guiService,
	UserInputService = input,
	RunService = run,
	Players = make("Players", { LocalPlayer = player }),
	CollectionService = make("CollectionService", {
		GetTagged = function(_, tag)
			return tagged[tag] or {}
		end,
	}),
	TweenService = make("TweenService", {
		Create = function(_, target, info, goal)
			return {
				Play = function()
					local t = tweens[target] or {}
					tweens[target] = t
					for key, value in goal do
						assert(known(target.ClassName, key), `{target.ClassName} cannot tween {key}`)
						t[key] = { from = target[key], to = value, start = clock + info.delay, len = info.time }
					end
				end,
			}
		end,
	}),
}

local function mix(a, b, t)
	return if type(a) == "number" then a + (b - a) * t else a:Lerp(b, t)
end
local function advance(seconds)
	local stop = clock + seconds
	while clock < stop - 1e-6 do
		clock += 1 / 30
		local due = {}
		for i = #queue, 1, -1 do
			if queue[i].at <= clock then
				table.insert(due, 1, table.remove(queue, i))
			end
		end
		table.sort(due, function(a, b)
			return a.at < b.at
		end)
		for _, job in due do
			task.spawn(job.fn, table.unpack(job.args, 1, job.args.n))
		end
		for target, props in tweens do
			for key, t in props do
				if clock >= t.start then
					local k = if t.len <= 0 then 1 else math.clamp((clock - t.start) / t.len, 0, 1)
					rawget(target, "__p")[key] = mix(t.from, t.to, 1 - (1 - k) * (1 - k))
					if k >= 1 then
						props[key] = nil
					end
				end
			end
		end
		run.RenderStepped:Fire(1 / 30)
		run.Heartbeat:Fire(1 / 30)
	end
end

-- Modules ------------------------------------------------------------------
local cache, nodes = {}, {}
local function node(path)
	if nodes[path] then
		return nodes[path]
	end
	local n = { path = path }
	nodes[path] = n
	setmetatable(n, {
		__index = function(_, k)
			if k == "Parent" then
				return node((string.gsub(path, "/[^/]+$", "")))
			elseif k == "WaitForChild" then
				return function(_, name)
					return node(path .. "/" .. name)
				end
			end
			return node(path .. "/" .. k)
		end,
	})
	return n
end
local SHARED = ROOT .. "/src/ReplicatedStorage"
services.ReplicatedStorage = node(SHARED)
local workspaceMock = make("Workspace")
local gameMock = {
	GetService = function(_, name)
		return services[name] or error("no service " .. name)
	end,
}
-- lune's datatypes lack a few constants, and its enums may be older than the game's.
local vector2 = { zero = V2.new(0, 0), new = V2.new }
local enums = setmetatable({ PreferredInput = { Gamepad = "Gamepad", Touch = "Touch", KeyboardAndMouse = "KeyboardAndMouse" } }, {
	__index = function(_, k)
		return E[k]
	end,
})
local function load(n)
	local path = n.path
	if cache[path] == nil then
		if path == SHARED .. "/Saltgrave/Net" then
			cache[path] = { event = remote, fn = remote }
		else
			local env = {
				script = n, game = gameMock, workspace = workspaceMock, require = load, task = task, Instance = { new = make }, Enum = enums, Vector2 = vector2,
				typeof = function(v)
					return if type(v) == "table" and rawget(v, "__c") then "Instance" else typeof(v)
				end,
				os = {
					clock = function()
						return clock
					end,
				},
				TweenInfo = {
					new = function(time, _, _, _, _, delay)
						return { time = time, delay = delay or 0 }
					end,
				},
			}
			for _, k in { "Color3", "ColorSequence", "ColorSequenceKeypoint", "NumberSequence", "NumberSequenceKeypoint", "UDim", "UDim2", "Vector3", "Font", "Rect" } do
				env[k] = roblox[k]
			end
			local chunk = luau.load(fs.readFile(path .. ".luau"), { debugName = string.match(path, "[^/]+$"), environment = env, injectGlobals = true })
			cache[path] = chunk()
		end
	end
	return cache[path]
end

-- Dump ---------------------------------------------------------------------
local function rgb(c)
	return { math.round(c.R * 255), math.round(c.G * 255), math.round(c.B * 255) }
end
local function ud(u)
	return { u.X.Scale, u.X.Offset, u.Y.Scale, u.Y.Offset }
end
local function dump(o)
	local c = o.ClassName
	local d = { c = c, n = o.Name, k = {} }
	if isA(c, "GuiObject") then
		if not o.Visible then
			return nil
		end
		d.size, d.pos, d.anchor = ud(o.Size), ud(o.Position), { o.AnchorPoint.X, o.AnchorPoint.Y }
		d.z, d.rot, d.clip = o.ZIndex, o.Rotation, o.ClipsDescendants
		d.bg, d.bga = if o.BackgroundColor3 then rgb(o.BackgroundColor3) else { 0, 0, 0 }, o.BackgroundTransparency
		if c == "CanvasGroup" then
			d.group = o.GroupTransparency
		end
		if c == "TextLabel" then
			local f = o.FontFace
			d.text, d.px, d.tc, d.ta = o.Text, o.TextSize, rgb(o.TextColor3), o.TextTransparency
			d.font, d.weight, d.italic = string.match(f.Family, "([^/]+)%.json$"), f.Weight.Name, f.Style.Name == "Italic"
			d.xa, d.ya, d.wrap, d.lh = o.TextXAlignment.Name, o.TextYAlignment.Name, o.TextWrapped, o.LineHeight
			d.rich, d.trunc = o.RichText, o.TextTruncate ~= nil
		end
	elseif c == "ScreenGui" then
		d.order = o.DisplayOrder
	elseif c == "UIGradient" then
		if not o.Enabled then
			return nil
		end
		d.rot, d.color, d.alpha = o.Rotation, {}, {}
		if o.Color then
			for _, k in o.Color.Keypoints do
				table.insert(d.color, { k.Time, rgb(k.Value) })
			end
		end
		if typeof(o.Transparency) == "NumberSequence" then
			for _, k in o.Transparency.Keypoints do
				table.insert(d.alpha, { k.Time, k.Value })
			end
		end
	elseif c == "UICorner" then
		d.r = { o.CornerRadius.Scale, o.CornerRadius.Offset }
	elseif c == "UIStroke" then
		d.color, d.t, d.a, d.mode = rgb(o.Color), o.Thickness, o.Transparency, o.ApplyStrokeMode.Name
	elseif c == "UIShadow" then
		d.a, d.blur, d.oy = o.Transparency, o.BlurRadius.Offset, o.Offset.Y.Offset
	elseif c == "UIScale" then
		d.s = o.Scale
	elseif c == "BillboardGui" then
		if not o.Enabled then
			return nil
		end
		d.size, d.at = ud(o.Size), o.Adornee and o.Adornee:GetAttribute("PreviewAt")
	end
	for _, k in o:GetChildren() do
		local kd = dump(k)
		if kd then
			table.insert(d.k, kd)
		end
	end
	return d
end

-- Scenes -------------------------------------------------------------------
local function view(over)
	local v = {
		character = {
			name = "Ylva", generation = 1, stats = { Vigor = 4, Breath = 3, Might = 3, Resolve = 2 }, toll = 1284, weapon = "Axe",
			weapons = { Axe = 2, Oar = 0 }, drinks = 3, fires = { "Landing", "Netmakers" }, lastFire = "Netmakers", flags = { opening = true }, playSeconds = 4000,
		},
		fallen = {
			{ name = "Sigrun", level = 14, cause = "Hallvard, First at the Oar", generation = 3 },
			{ name = "Eydis", level = 9, cause = "the sea", generation = 2 },
			{ name = "Torvald", level = 5, cause = "a Rower", generation = 1 },
		},
		settings = { Master = 0.8, Music = 0.6, Voice = 1, Effects = 0.9, Shake = 0.5, Sensitivity = 1.2, Subtitles = 1 },
		level = 9, nextCost = 159, saving = true,
	}
	for k, x in over or {} do
		v[k] = x
	end
	return v
end
local function body(kind, hp, most, at)
	local model = make("Model")
	for k, v in { HP = hp, MaxHP = most, Stamina = 61, MaxStamina = 104, Drinks = 2, MaxDrinks = 3, Weapon = "Axe", Team = kind, State = "Idle" } do
		model:SetAttribute(k, v)
	end
	for _, name in { "Head", "UpperTorso" } do
		local p = make("Part")
		p.Name = name
		p.Parent = model
		p:SetAttribute("PreviewAt", if name == "Head" then at else at and { at[1], at[2] + 0.13 })
	end
	return model
end

local root = load(node(ROOT .. "/src/StarterPlayerScripts/Saltgrave/Ui/UiRoot"))
local function fire(name, ...)
	remote(name).OnClientEvent:Fire(...)
end
root.start({ setInputEnabled = function() end, playUiSound = function() end })
for _, gui in playerGui:GetChildren() do
	if gui.ClassName == "ScreenGui" then
		local safe = TOUCH and gui.Name == "SaltgraveSafeArea"
		rawget(gui, "__x").AbsoluteSize = if safe then V2.new(W - 94, H - 21) else V2.new(W, H)
		rawget(gui, "__x").AbsolutePosition = if safe then V2.new(47, 0) else V2.new(0, 0)
	end
end
playerGui:FindFirstChild("SaltgraveHud"):GetPropertyChangedSignal("AbsoluteSize"):Fire()

local function find(path)
	local o = playerGui
	for name in string.gmatch(path, "[^/]+") do
		local hit
		local function deep(x)
			for _, c in x:GetChildren() do
				if c.Name == name then
					hit = hit or c
				end
			end
			for _, c in x:GetChildren() do
				if not hit then
					deep(c)
				end
			end
		end
		deep(o)
		o = assert(hit, "cannot find " .. path)
	end
	return o
end
local function hover(path)
	find(path).MouseEnter:Fire()
end
local function click(path)
	hover(path)
	find(path).Activated:Fire()
	find(path).MouseLeave:Fire()
end
local function home(over)
	fire("Profile", view(over))
	fire("Phase", "Menu", {})
	advance(1)
	input.InputBegan:Fire({ UserInputType = E.UserInputType.Keyboard, KeyCode = E.KeyCode.Space }, false)
	advance(1)
end
local function play(over)
	fire("Profile", view(over))
	local me = body("Living", 92, 142)
	rawget(player, "__p").Character = me
	fire("Phase", "Play", {})
	advance(2.5)
	return me
end
local function rest(page)
	play()
	fire("Phase", "Fire", { fireId = "Netmakers", title = "The Netmakers" })
	advance(1)
	if page then
		click("SaltgraveScreens/Fire/Side/" .. page)
	end
	advance(1)
end

local SCENES = {
	title = function()
		fire("Profile", view())
		fire("Phase", "Menu", {})
		advance(6)
	end,
	home = function()
		home()
		hover("SaltgraveScreens/Home/Normal")
		advance(4)
	end,
	hardcore = function()
		home({ saving = false })
		hover("SaltgraveScreens/Home/Hardcore")
		advance(1.5)
	end,
	online = function()
		home()
		hover("SaltgraveScreens/Home/Online")
		advance(1.5)
	end,
	oath = function()
		home()
		click("SaltgraveScreens/Home/Hardcore")
		advance(1)
		hover("SaltgraveScreens/Oath/Swear")
		find("SaltgraveScreens/Oath/Swear").InputBegan:Fire({ UserInputType = E.UserInputType.MouseButton1, KeyCode = "None" })
		advance(1)
	end,
	fallen = function()
		local list = view().fallen
		for i = 4, 12 do
			list[i] = { name = "Hallbera of the Long Skerry", level = i, cause = "a Shield-Rower", generation = i }
		end
		home({ fallen = list })
		click("SaltgraveScreens/Home/Fallen")
		advance(1)
	end,
	settings = function()
		home()
		click("SaltgraveScreens/Home/Settings")
		advance(1)
		hover("SettingsPage/Music/Track")
		advance(0.5)
	end,
	hud = function()
		local me = play()
		local foe = body("Dead", 70, 70, { 0.62, 0.36 })
		tagged.Combatant = { me, foe, body("Dead", 110, 110, { 0.3, 0.4 }) }
		advance(0.3)
		foe:SetAttribute("HP", 31)
		me:SetAttribute("HP", 70)
		root.setLockTarget(foe)
		root.setPrompt(if TOUCH then "Rest at the Netmakers" else "[E] Rest at the Netmakers")
		local v = view()
		v.character.toll += 117
		fire("Profile", v)
		fire("Toast", "TollFound", "117")
		advance(0.55)
	end,
	boss = function()
		play()
		local b = body("Dead", 640, 900, { 0.55, 0.2 })
		b:SetAttribute("IsBoss", true)
		fire("Boss", b, "Hallvard, First at the Oar")
		root.setLockTarget(b)
		advance(1)
		b:SetAttribute("HP", 520)
		root.subtitle("Hallvard", "Is the boy still up? I told him I would be back before the ice.")
		advance(0.5)
	end,
	dead = function()
		play()
		fire("Phase", "Dead", { mode = "Normal", seconds = 5, name = "Ylva", cause = "a Rower", toll = 1284 })
		advance(2.6)
	end,
	memorial = function()
		play()
		fire("Phase", "Dead", { mode = "Hardcore", seconds = 6, name = "Ylva", cause = "Hallvard, First at the Oar", toll = 1284 })
		fire("Phase", "Menu", {})
		advance(11)
	end,
	fire = function()
		rest()
		click("SaltgraveScreens/Fire/Sheet/Strength/Vigor")
		advance(1)
	end,
	iron = function()
		rest("Iron")
	end,
	passage = function()
		rest("Passage")
		hover("SaltgraveScreens/Fire/Sheet/Passage/Landing")
		advance(1)
	end,
	firelit = function()
		play()
		fire("Toast", "FireLit", "The Shipgrave")
		fire("Phase", "Fire", { fireId = "Shipgrave", title = "The Shipgrave" })
		advance(1.8)
	end,
	victory = function()
		play()
		local b = body("Dead", 5, 900)
		fire("Boss", b, "Hallvard, First at the Oar")
		advance(1)
		b:SetAttribute("HP", 0)
		advance(0.1)
		fire("Boss", nil, "")
		advance(2.5)
	end,
	passage2 = function()
		workspaceMock:SetAttribute("Chapter", 2)
		local v = view()
		v.character.fires = { "Landing", "Netmakers", "Shipgrave", "AudsFarm", "Kaldvik", "Ternholt" }
		play(v)
		fire("Phase", "Fire", { fireId = "Kaldvik", title = "Kaldvik" })
		advance(1)
		click("SaltgraveScreens/Fire/Side/Passage")
		advance(1)
		hover("SaltgraveScreens/Fire/Sheet/Passage/AudsFarm")
		advance(1)
	end,
	place = function()
		play()
		local at = load(node(SHARED .. "/Saltgrave/Content/Strings")).Places.Hollowness
		root.placeName(at.title, at.line)
		advance(3)
	end,
	talk = function()
		root.setHudVisible(false)
		root.setLetterbox(true)
		local talk = load(node(SHARED .. "/Saltgrave/Content/Talks")).get("Thyra", {}, 1)
		local longest = talk.lines[1]
		for _, l in talk.lines do
			longest = if #l.text > #longest.text then l else longest
		end
		root.subtitle(longest.speaker, longest.text)
		root.setNextHint(true)
		advance(1.5)
	end,
	choice = function()
		root.setHudVisible(false)
		root.setLetterbox(true)
		local talk = load(node(SHARED .. "/Saltgrave/Content/Talks")).get("Orm", {}, 1)
		root.choose(talk.choices, function() end)
		advance(1.5)
		hover("SaltgraveStory/Choice/Board/carry")
		advance(0.6)
	end,
	chapter = function()
		root.setHudVisible(false)
		root.setLetterbox(true)
		root.chapterCard("The Rowing Dead", "Chapter one")
		root.setSkipHint(0.4)
		advance(4.3)
	end,
	scene = function()
		root.setHudVisible(false)
		root.setLetterbox(true)
		root.setSkipHint(0)
		root.subtitle(nil, "In the ninth week of ice, the ones she had carried out began to come home, two to a bench, and none of them would look at the shore.")
		advance(1.5)
	end,
}

-- Not a picture: walks the menus and stops with an error when a step goes wrong.
SCENES.flow = function()
	local asked = {}
	local begin = remote("Begin")
	begin.InvokeServer = function(_, mode)
		table.insert(asked, mode)
		return false, "Not yet"
	end
	home()
	click("SaltgraveScreens/Home/Online")
	advance(1)
	assert(#asked == 0, "Online must stay shut")
	click("SaltgraveScreens/Home/Normal")
	advance(2)
	assert(asked[1] == "Normal", "Normal did not begin")
	assert(find("SaltgraveScreens/Detail/Line").Text == "Not yet", "the refusal is not shown")
	assert(find("SaltgraveShade/Black").Visible == false, "left in the dark after a refusal")
	click("SaltgraveScreens/Home/Hardcore")
	advance(1)
	local swear, down = find("SaltgraveScreens/Oath/Swear"), { UserInputType = E.UserInputType.MouseButton1, KeyCode = "None" }
	swear.InputBegan:Fire(down)
	advance(1)
	input.InputEnded:Fire(down)
	advance(2)
	assert(#asked == 1, "a short press must not swear")
	begin.InvokeServer = function(_, mode)
		table.insert(asked, mode)
		return true
	end
	swear.InputBegan:Fire(down)
	advance(2.5)
	assert(asked[2] == "Hardcore", "the oath did not begin Hardcore")
	fire("Phase", "Play", {})
	advance(2)
	assert(not find("SaltgraveScreens/Menu").Visible, "the menu stayed")
	fire("Phase", "Dead", { mode = "Hardcore", seconds = 6, name = "Ylva", cause = "the sea", toll = 3 })
	advance(6)
	fire("Profile", view({ character = false }))
	fire("Phase", "Menu", {})
	advance(3)
	assert(not find("SaltgraveScreens/Menu").Visible, "the menu came before the name was read")
	click("SaltgraveScreens/Memorial/LetGo")
	advance(2)
	assert(find("SaltgraveScreens/Menu").Visible and not find("SaltgraveScreens/Death").Visible, "no way back to the menu")
	fire("Phase", "Play")
	fire("Profile", nil)
	fire("Phase", 7)
	fire("Boss", "x", 3)
	fire("Toast", nil)
	fire("Phase", "Fire", {})
	advance(1)
	click("SaltgraveScreens/Fire/Side/Settings")
	advance(1)
	click("SaltgraveScreens/Fire/SettingsPage/Settings/Back")
	advance(1)
	assert(#playerGui:GetChildren() < 20, "screens are piling up")
	-- The choice answers once, and not to a press that belonged to the line before.
	local said = {}
	local talk = load(node(SHARED .. "/Saltgrave/Content/Talks")).get("Asgrim", {}, 1)
	local function key(name)
		input.InputBegan:Fire({ UserInputType = E.UserInputType.Keyboard, KeyCode = E.KeyCode[name] }, false)
	end
	local function ask()
		root.choose(talk.choices, function(id)
			table.insert(said, id)
			root.closeChoice()
		end)
	end
	ask()
	key("One")
	advance(1)
	assert(#said == 0, "a press from the line before chose")
	key("E")
	assert(#said == 0, "E chose with nothing marked")
	key("S")
	key("S")
	key("E")
	key("E")
	assert(#said == 1 and said[1] == "carry", "S S E should carry, once")
	advance(1)
	assert(not find("SaltgraveStory/Choice").Visible, "the choice stayed")
	ask()
	advance(1)
	click("SaltgraveStory/Choice/Board/keep")
	assert(#said == 2 and said[2] == "keep", "a click should keep")
	ask()
	advance(1)
	fire("Phase", "Dead", {})
	advance(1)
	key("Two")
	assert(#said == 2, "the dead do not choose")
	print("flow ok")
end

local which = process.args[6]
SCENES[which]()
local out = { w = W, h = H, name = which, guis = {} }
for _, g in playerGui:GetChildren() do
	local d = dump(g)
	if d then
		table.insert(out.guis, d)
	end
end
fs.writeFile(`{OUT}/{which}_{W}x{H}.json`, serde.encode("json", out))
