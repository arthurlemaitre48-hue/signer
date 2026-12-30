-- Plays chapter two in the fake engine: ferry, arrival, a guard who yields, talks, gates, the boss, saves, and back.
--   lune run tests/engine/bot2.luau [place.rbxlx] [standin]
-- Uses the real outer shore, rigs and terrain when the place has them; small stand-ins otherwise.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local rbx = require("@lune/roblox")
local V3, CF = rbx.Vector3, rbx.CFrame

-- Engine.luau knows one world. These lines teach it a second one; a line already there is left alone.
local PATCHES = {
	{ "each(ws, function(p)\n\t\tif isA(D[p].cls, \"BasePart\") and p ~= E.terrain then", "local function solid(p)\n\t\tif isA(D[p].cls, \"BasePart\") and p ~= E.terrain then" },
	{ "and p.Anchored then gridAdd(p) end\n\t\tend\n\tend)", "and p.Anchored then gridAdd(p) end\n\t\tend\n\tend\n\teach(ws, solid)\n\tlocal shelf = services.ServerStorage and I.FindFirstChild(services.ServerStorage, D[services.ServerStorage], \"Worlds\")\n\tif shelf then each(shelf, solid) end" },
	-- A client that leaves takes its connections, threads and bindings along.
	{ "\t\ttable.insert(conns, c)\n\t\tlocal p = newproxy(true)", "\t\ttable.insert(conns, c)\n\t\tE.conns = E.conns or setmetatable({}, { __mode = \"k\" })\n\t\tE.conns[c] = conns\n\t\tlocal p = newproxy(true)" },
	{ "\tmodules.client = {}\n\tE.player = nil", "\tmodules.client = {}\n\tfor c, list in E.conns or {} do if c.side == \"client\" then c.on = false local i = table.find(list, c) if i then table.remove(list, i) end end end\n\tfor i = #sleepers, 1, -1 do if sideOf[sleepers[i].th] == \"client\" then table.remove(sleepers, i) end end\n\tD[game:GetService(\"RunService\")].binds = {}\n\tD[game:GetService(\"ContextActionService\")].acts = {}\n\tE.keys = {}\n\tE.player = nil" },
	{ "if t and t < bestT and allowed(p, params) then", "if t and t < bestT and under(p, E.workspace) and allowed(p, params) then" },
}
local source = fs.readFile("tests/engine/Engine.luau")
for _, p in PATCHES do
	local a, b = source:find(p[1], 1, true)
	if a then source = source:sub(1, a - 1) .. p[2] .. source:sub(b + 1) else print("note: an engine patch was not needed or no longer fits") end
end
local E = luau.load(source, { debugName = "Engine", environment = { require = require }, injectGlobals = true })()

local fails, passes = 0, 0
local function check(name, ok, extra)
	if ok then passes += 1 else fails += 1 end
	print(`{ok and "PASS" or "FAIL"}  {name}{extra ~= nil and "  (" .. tostring(extra) .. ")" or ""}   t={math.floor(E.clock)}s`)
end
local seenErr = 0
local function errors(where)
	local shown = {}
	for i = seenErr + 1, #E.errors do
		local e = E.errors[i]
		if not shown[e:sub(1, 160)] then shown[e:sub(1, 160)] = true print(`  ERROR during {where}: {e:sub(1, 900)}`) end
	end
	check(`no script errors: {where}`, #E.errors == seenErr, #E.errors - seenErr)
	seenErr = #E.errors
end

-- The place ------------------------------------------------------------------
local g1, g2 = function() return 5 end, function() return 5 end
local game = E.load(process.args[1] or "Saltgrave.rbxlx", function() return 5 end)
local RS, SS, WS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("Workspace")
local shared = RS.Saltgrave
local real = {}
do
	local worlds = SS:FindFirstChild("Worlds")
	real.world = process.args[2] ~= "standin" and worlds ~= nil and worlds:FindFirstChild("Halls") ~= nil
	if not real.world then
		if worlds then worlds:Destroy() end
		worlds = WS.World.Fires:Clone() worlds:ClearAllChildren() worlds.Name = "Worlds" worlds.Parent = SS
		local halls = worlds:Clone() halls.Name = "Halls"
		for _, n in { "Props", "Lights", "Fires", "Markers" } do local f = worlds:Clone() f:ClearAllChildren() f.Name = n f.Parent = halls end
		-- Dry ground is where the first shore keeps its people.
		local M0 = WS.World.Markers
		local function spot(name) return M0[name].Position end
		local e = {}
		for _, m in M0:GetChildren() do if m.Name:match("^Enemy_") then table.insert(e, m.Position) end end
		local ids = { AudsFarm = WS.World.Fires.Landing, Kaldvik = WS.World.Fires.Netmakers, Hollowness = WS.World.Fires.Shipgrave, Ternholt = WS.World.Fires.Shipgrave }
		for id, from in ids do
			local f = from:Clone() f.Name = id f:SetAttribute("FireId", id) f:SetAttribute("Title", id) f.Parent = halls.Fires
		end
		local function mark(name, at, kind)
			local m = M0.Spawn:Clone() m.Name = name m.CFrame = CF.new(at)
			if kind then m:SetAttribute("Kind", kind) end
			m.Parent = halls.Markers
			return m
		end
		mark("Spawn2", spot("Spawn")) mark("Ferry", spot("Spawn") + V3.new(4, 0, -4))
		mark("Enemy_1", e[1], "Draugr") mark("Enemy_2", e[2], "Guard") mark("Enemy_3", e[3], "Guard")
		for i, h in { "Kaldvik", "Hollowness", "Ternholt" } do
			for n = 1, 2 do mark(`Extra_{h}_{n}`, e[3 + i] + V3.new(n * 4, 0, 0), "Guard") end
			mark("Gate_" .. h, e[3 + i] + V3.new(0, 0, 12)).CanCollide = true
		end
		for i, n in { "Aud", "Asgrim", "Thyra", "Orm" } do mark("Talk_" .. n, spot("Spawn") + V3.new(i * 5, 0, 3)) end
		local cams = { "TalkCam_Asgrim", "TalkCam_Thyra", "TalkCam_Orm", "TalkCam_Aud", "Row_1A", "Row_1B", "Row_2A", "Row_2B", "BossCam_A", "BossCam_B", "End2_1A", "End2_1B", "End2_2A", "End2_2B", "Actor_Canvas", "Actor_YlvaBoss", "Actor_Ylva2" }
		for i, n in cams do mark(n, spot("BossCam_A") + V3.new(i, 0, 0)) end
		for _, n in { "BossSpawn", "BossArena", "BossGate" } do M0[n]:Clone().Parent = halls.Markers end
		halls.Parent = worlds
		local old = shared:FindFirstChild("TerrainDataHalls")
		if old then old:Destroy() end
		local t = shared.TerrainData:Clone() t.Name = "TerrainDataHalls" t.Parent = shared
	end
	for kind, from in { Guard = "Shieldman", Canvas = "Hallvard" } do
		real[kind] = SS.Rigs:FindFirstChild(kind) ~= nil
		if not real[kind] then local r = SS.Rigs[from]:Clone() r.Name = kind r.Parent = SS.Rigs end
	end
end
real.ferry = WS.World.Markers:FindFirstChild("Ferry") ~= nil
if not real.ferry then
	local m = WS.World.Markers.Spawn:Clone() m.Name = "Ferry" m.CFrame = WS.World.Markers.Spawn.CFrame + V3.new(4, 0, -4) m.Parent = WS.World.Markers
end
print(`real outer shore: {real.world}, Guard rig: {real.Guard}, Canvas rig: {real.Canvas}, ferry on the first shore: {real.ferry}`)

-- Heights straight from the terrain modules, bilinear between column centres.
local abc = {}
for i = 1, 64 do abc[("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"):byte(i)] = i - 1 end
local function heights(name)
	local d = E.require("server", shared[name])
	local n = d.columns
	local raw, at = buffer.create(n * n * 3 + 3), 0
	for _, s in d.chunks do
		for i = 1, #s, 4 do
			local a, b, c, e = s:byte(i, i + 3)
			local v = abc[a] * 262144 + abc[b] * 4096 + (abc[c] or 0) * 64 + (abc[e] or 0)
			for k = 0, 2 do if at < n * n * 3 and not (k == 1 and c == 61) and not (k == 2 and e == 61) then buffer.writeu8(raw, at, v // 256 ^ (2 - k) % 256) at += 1 end end
		end
	end
	local function h(ix, iz) return buffer.readu16(raw, (iz * n + ix) * 2) / d.heightScale - d.heightOffset end
	return function(x, z)
		local fx, fz = math.clamp((x - d.origin) / d.cell - 0.5, 0, n - 1.001), math.clamp((z - d.origin) / d.cell - 0.5, 0, n - 1.001)
		local i, j = math.floor(fx), math.floor(fz)
		local u, v = fx - i, fz - j
		return (h(i, j) * (1 - u) + h(i + 1, j) * u) * (1 - v) + (h(i, j + 1) * (1 - u) + h(i + 1, j + 1) * u) * v
	end
end
g1, g2 = heights("TerrainData"), heights("TerrainDataHalls")
local function ground(x, z) return (if WS:GetAttribute("Chapter") == 2 then g2 else g1)(x, z) end
E.ground = ground

-- Someone who finished chapter one, strong enough for a bot.
E.stores.SaltgraveProfiles = { player_1001 = { data = { version = 1, fallen = {}, settings = {}, character = {
	name = "Ylva", generation = 1, stats = { Vigor = 14, Breath = 14, Might = 14, Resolve = 8 }, toll = 10, weapon = "Axe", weapons = { Axe = 3, Oar = 0 },
	drinks = 3, fires = { "Landing", "Shipgrave" }, lastFire = "Landing", playSeconds = 0,
	flags = { opening = true, bossIntro = true, hallvard = true, ending = true },
} } } }
E.studio = true
E.runScripts(game:GetService("ServerScriptService"), "Script", "server")

local remotes, phases, scenes, talks, toasts, view, bossUp, hits
local function join()
	phases, scenes, talks, toasts, view, bossUp, hits = {}, {}, {}, {}, nil, nil, {}
	E.join()
	remotes = RS:FindFirstChild("SaltgraveRemotes")
	E.side = "client"
	remotes.Phase.OnClientEvent:Connect(function(p, d) table.insert(phases, { p, d }) end)
	remotes.PlayScene.OnClientEvent:Connect(function(s) table.insert(scenes, s) end)
	remotes.PlayTalk.OnClientEvent:Connect(function(t) table.insert(talks, t) end)
	remotes.Toast.OnClientEvent:Connect(function(k, v) table.insert(toasts, `{k}:{v or ""}`) end)
	remotes.Profile.OnClientEvent:Connect(function(v) view = v end)
	remotes.Boss.OnClientEvent:Connect(function(m) bossUp = m end)
	remotes.Hit.OnClientEvent:Connect(function(i) table.insert(hits, i) end)
	E.side = "server"
end
local function phase() return phases[#phases] and phases[#phases][1] end
local function send(name, ...) local p = E.side E.side = "client" remotes[name]:FireServer(...) E.side = p end
local function begin(mode) E.side = "client" E.task.spawn(function() remotes.Begin:InvokeServer(mode) end) E.side = "server" end
local function char() return E.player and E.player.Character end
local function root() local c = char() return c and c:FindFirstChild("HumanoidRootPart") end
local function me(k) return char() and char():GetAttribute(k) end
local function put(p) root().CFrame = CF.new(V3.new(p.X, ground(p.X, p.Z) + 3, p.Z)) end
local function marker(n) return WS.World.Markers[n] end
local function flags() return view.character.flags end
local function playing() return phase() == "Play" and char() ~= nil and me("State") == "Idle" end
-- The client ends its own scenes. If a scene is not written yet, answer for it.
local function scene(id, limit)
	local started = E.run(limit or 20, function() return scenes[#scenes] == id end)
	check(`{id} plays`, started, scenes[#scenes])
	E.run(0.3)
	local ok = E.run(110, playing)
	if not ok then send("SceneDone", id) ok = E.run(5, playing) check(`the client ends {id} by itself`, false) end
	E.run(0.3) -- the last Profile is on its way
	return started and ok
end
local function alive(filter)
	local o = {}
	for m in E.tagged.Combatant do
		local s = m:GetAttribute("State")
		if m:GetAttribute("Team") == "Dead" and s ~= "Dead" and s ~= "Yield" and m:FindFirstChild("HumanoidRootPart") and (not filter or m:GetAttribute("Enemy") == filter) then table.insert(o, m) end
	end
	return o
end
local function fight(target, seconds)
	local stop, lastMove = E.clock + seconds, nil
	local Moves = E.require("server", shared.Moves)
	local function done() local s = target:GetAttribute("State") return s == "Dead" or s == "Yield" end
	while E.clock < stop and char() and me("State") ~= "Dead" and not done() do
		local r, tr = root(), target:FindFirstChild("HumanoidRootPart")
		if not r or not tr then break end
		local to = (tr.Position - r.Position) * V3.new(1, 0, 1)
		local st = me("State")
		if to.Magnitude < 0.1 then to = V3.new(0, 0, -0.1) end
		if st == "Idle" or st == "Block" then r.CFrame = CF.lookAlong(r.Position, to.Unit) end
		if to.Magnitude > 60 then put(tr.Position + V3.new(5, 0, 0)) end
		local id = tostring(target:GetAttribute("MoveStart"))
		local mv = Moves[target:GetAttribute("MoveId") or ""]
		if target:GetAttribute("State") == "Attack" and mv and lastMove ~= id and target:GetAttribute("MoveStart") + mv.windup / target:GetAttribute("MoveSpeed") - (1.7e9 + E.clock) < 0.12 then
			lastMove = id E.tap("Space") E.run(0.1)
		elseif to.Magnitude > 6.5 and st == "Idle" then
			r.CFrame = CF.lookAlong(r.Position + to.Unit * math.min(0.3, to.Magnitude - 5), to.Unit) E.step()
		elseif st == "Idle" and me("HP") < me("MaxHP") * 0.45 and (me("Drinks") or 0) > 0 then E.tap("X") E.run(0.4)
		elseif st == "Idle" and me("Stamina") > 25 then E.tap("MouseButton1") E.run(0.15)
		else E.step() end
	end
	return done()
end
local function ferry(to)
	local boat = marker("Ferry").Position
	put(boat + V3.new(-3, 0, 3))
	E.run(0.4)
	send("Interact", "ferry") send("Interact", "ferry")
	return E.run(40, function() return WS:GetAttribute("Chapter") == to end)
end
local function rest(id)
	for _, f in game:GetService("CollectionService"):GetTagged("Shorefire") do
		if f:GetAttribute("FireId") == id and f:IsDescendantOf(WS) then
			put(f.PrimaryPart.Position + V3.new(4, 0, 0)) E.run(0.5)
			send("Interact", id)
			local ok = E.run(4, function() return phase() == "Fire" end)
			E.run(0.5) send("LeaveFire") E.run(1)
			return ok and playing()
		end
	end
	return false
end

-- Chapter one, then across -----------------------------------------------------
join()
check("menu", E.run(40, function() return phase() == "Menu" and view ~= nil end))
begin("Normal")
check("an old profile wakes at the Landing", E.run(40, playing) and WS:GetAttribute("Chapter") == 1)
E.run(1)
local MR = E.require("server", game:GetService("ServerScriptService").Saltgrave.MotionRules)
MR.Capacity, MR.PerSecond = 1e9, 1e9
local spawned = alive()
check("the dead are on the shore, no boss", #spawned >= 10 and #alive("Hallvard") == 0, #spawned)
errors("chapter one")
check("the boat goes", ferry(2))
check("no body while the ground changes", char() == nil)
scene("Arrival2")
check("ashore at the jetty", root() ~= nil and (root().Position - marker("Spawn2").Position).Magnitude < 12, root() and root().Position)
check("the old world is put away", SS.Worlds:FindFirstChild("Shore") ~= nil and SS.Worlds:FindFirstChild("Halls") == nil)
check("arrival is remembered", flags().arrival2 == true)
errors("the crossing")

local HALLS = { "Kaldvik", "Hollowness", "Ternholt" }
local function gates() local o = {} for _, h in HALLS do local g = marker("Gate_" .. h) assert(g.CanCollide == g:GetAttribute("Closed")) if not g.CanCollide then table.insert(o, h) end end return table.concat(o, ",") end
check("every hall gate is shut", gates() == "", gates())
check("the canvas gate is shut", marker("BossGate").CanCollide == true and #alive("Canvas") == 0)
check("rest at Aud's farm", rest("AudsFarm"), view.character.lastFire)
do
	local list = alive("Guard")
	check("guards stand at their posts", #list >= 2, #list)
	local dressed = 0
	for _, m in list do if table.find(HALLS, m:GetAttribute("Hall") or "") then dressed += 1 end end
	check("each wears a hall's colours", dressed == #list, list[1]:GetAttribute("Hall"))
	table.sort(list, function(a, b) return (a.HumanoidRootPart.Position - marker("Spawn2").Position).Magnitude < (b.HumanoidRootPart.Position - marker("Spawn2").Position).Magnitude end)
	local g, toll = list[1], view.character.toll
	hits = {}
	put(g.HumanoidRootPart.Position + V3.new(8, 0, 0)) E.run(0.5)
	check("a guard yields", fight(g, 90), `{g:GetAttribute("State")}, HP left {me("HP")}`)
	E.run(1)
	local killed = false
	for _, h in hits do killed = killed or (h.victim == g and h.result == "Killed") end
	check("and is not killed", g:GetAttribute("State") == "Yield" and g:GetAttribute("HP") == 0 and not killed)
	check("the toll is let go", view.character.toll >= toll + 60 and table.concat(toasts, " "):find("Yielded") ~= nil, view.character.toll - toll)
	local knelt = g.HumanoidRootPart.Position
	E.run(12)
	check("and kneels on, where they were", g:GetAttribute("State") == "Yield" and g.Parent ~= nil and (g.HumanoidRootPart.Position - knelt).Magnitude < 0.1 and g.HumanoidRootPart.Anchored)
	errors("the guard")
end

-- Three talks ------------------------------------------------------------------
-- Through the real client: it shows every line and asks; the bot only presses on and picks.
local function hear(name, choice)
	rest("AudsFarm")
	put(marker("Talk_" .. name).Position + V3.new(3, 0, 0)) E.run(0.4)
	local UiRoot = E.require("client", E.player.PlayerScripts.Saltgrave.Ui.UiRoot)
	local asked, choose = 0, UiRoot.choose
	UiRoot.choose = function(_, picked) asked += 1 E.task.delay(0.5, picked, choice) end
	local n = #talks
	send("Interact", "talk_" .. name) send("Interact", "talk_" .. name)
	if not E.run(3, function() return #talks > n end) then check(`{name} answers`, false) return false end
	E.run(1)
	send("TalkDone", talks[#talks], "burn it") send("TalkDone", "Nobody", "carry")
	E.run(1)
	check(`{name}: a made-up answer is ignored`, me("State") == "Scene" and not flags()[name:lower() .. "_carried"] == not (name == "Asgrim" and talks[#talks] == "AsgrimAgain"))
	local ended = false
	for _ = 1, 200 do
		if E.run(0.7, playing) then ended = true break end
		E.tap("Space")
	end
	UiRoot.choose = choose
	check(`{name}: talk ends and the player is free`, ended and #talks == n + 1 and asked == (if choice and talks[#talks] == name then 1 else 0), `asked {asked}`)
	E.run(1.5)
	return flags()[name:lower()]
end
check("Aud is heard", hear("Aud") == true)
local before = #alive("Guard")
check("Asgrim is heard, carried", hear("Asgrim", "carry") == true and flags().asgrim_carried == true and not flags().asgrim_kept)
check("Hollowness opens, nothing else", gates() == "Hollowness", gates())
check("two more guards on that road", #alive("Guard") == before + 2, `{before} -> {#alive("Guard")}`)
check("Thyra is heard, kept", hear("Thyra", "keep") == true and flags().thyra_kept == true and not flags().thyra_carried)
check("the canvas gate is still shut", marker("BossGate").CanCollide == true)
check("Orm is heard, kept", hear("Orm", "keep") == true and flags().orm_kept == true)
check("still only Hollowness is open", gates() == "Hollowness", gates())
check("the canvas gate is open and he waits", marker("BossGate").CanCollide == false and #alive("Canvas") == 1)
errors("the talks")

-- The One in Canvas -------------------------------------------------------------
do
	rest("Ternholt")
	local function enter() put(marker("BossArena").Position + V3.new(14, 0, 0)) end
	enter()
	scene("CanvasIntro")
	check("the fight starts and the gate shuts", E.run(10, function() return bossUp ~= nil end) and marker("BossGate").CanCollide == true)
	local boss = bossUp
	-- stand still: he must lose her
	E.run(1)
	put(marker("BossArena").Position + V3.new(0, 0, 30))
	check("a silent player is lost", E.run(6, function() return boss:GetAttribute("Searching") == true end))
	local tries, won = 0, false
	repeat
		tries += 1
		won = fight(boss, 240)
		if not won and phase() == "Dead" or me("State") == "Dead" then
			E.run(20, playing) E.run(1) enter() E.run(15, function() return bossUp ~= nil end) boss = bossUp or boss
		end
	until won or tries >= 6
	check("bot can beat the Canvas", won, `{tries} tries, left {boss:GetAttribute("HP")}`)
	check("his basket burned", boss:GetAttribute("Phase") == 2 and boss:GetAttribute("Burning") == true)
	scene("Ending2")
	E.run(1)
	check("flags of the ending", flags().canvas == true and flags().redsocks == true and flags().ending2 == true)
	check("the arena stays open", marker("BossGate").CanCollide == false)
	errors("the Canvas")
end

-- Saved, and back in the same place ----------------------------------------------
check("rest at Ternholt", rest("Ternholt"))
local toll = view.character.toll
E.leave()
join()
E.run(60, function() return view ~= nil and phase() == "Menu" end)
begin("Normal")
check("rejoin wakes in chapter two", E.run(60, playing) and WS:GetAttribute("Chapter") == 2 and view.character.lastFire == "Ternholt", view and view.character and view.character.lastFire)
E.run(1)
check("nothing was lost", view.character.toll == toll and flags().redsocks == true and gates() == "Hollowness")
check("he does not come back", #alive("Canvas") == 0)
check("a heard talk is short and changes nothing", hear("Asgrim", "keep") == true and talks[#talks] == "AsgrimAgain" and not flags().asgrim_kept, talks[#talks])
errors("rejoin")

check("the boat goes back", ferry(1))
check("awake on the first shore", E.run(20, playing) and #scenes == 0, scenes[#scenes])
E.run(1)
check("near the landing", (root().Position - marker("Spawn").Position).Magnitude < 12)
check("the dead stand there again", #alive() == #spawned, #alive())
-- the menu in the middle of a crossing
put(marker("Ferry").Position + V3.new(-3, 0, 3)) E.run(0.4)
send("Interact", "ferry") E.run(0.15) send("ToMenu")
check("menu in the middle of a crossing", E.run(10, function() return phase() == "Menu" end) and char() == nil)
begin("Normal")
check("and on again", E.run(60, playing), phase())
E.run(1)
check("on solid ground", math.abs(root().Position.Y - ground(root().Position.X, root().Position.Z)) < 9, root().Position)
errors("the way back")
E.close()
local uniq = {}
for _, w in E.warnings do uniq[w] = (uniq[w] or 0) + 1 end
for w, n in uniq do print(`WARN x{n} {w:sub(1, 300)}`) end
print(`{passes} passed, {fails} failed`)
process.exit(fails == 0 and 0 or 1)
