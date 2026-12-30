-- Plays the real build in the fake engine: menu, opening, fights, death, fire, boss, ending, Hardcore, saves.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local rbx = require("@lune/roblox")
local E = require("./Engine")
local V3 = rbx.Vector3

local H = serde.decode("json", fs.readFile(".cache/ground.json"))
local function ground(x, z)
	local fx, fz = math.clamp((x + 256) / 4, 0, 127.999), math.clamp((z + 256) / 4, 0, 127.999)
	local i, j = math.floor(fx), math.floor(fz)
	local u, v = fx - i, fz - j
	local a, b, c, d = H[i + 1][j + 1], H[i + 2][j + 1], H[i + 1][j + 2], H[i + 2][j + 2]
	return (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
end
local fails, passes = 0, 0
local function check(name, ok, extra)
	if ok then passes += 1 else fails += 1 end
	print(`{ok and "PASS" or "FAIL"}  {name}{extra and "  (" .. tostring(extra) .. ")" or ""}   t={math.floor(E.clock)}s`)
end
local seenErr = 0
local function errors(where)
	local shown = {}
	for i = seenErr + 1, #E.errors do
		local e = E.errors[i]
		local key = e:sub(1, 160)
		if not shown[key] then shown[key] = true print(`  ERROR during {where}: {e:sub(1, 900)}`) end
	end
	check(`no script errors: {where}`, #E.errors == seenErr, #E.errors - seenErr)
	seenErr = #E.errors
end

local t0 = os.clock()
local game = E.load("Saltgrave.rbxlx", ground)
print(`loaded {E.count} instances in {math.floor((os.clock() - t0) * 1000)} ms`)
E.studio = true
local RS = game:GetService("ReplicatedStorage")
E.runScripts(game:GetService("ServerScriptService"), "Script", "server")
E.join()
local remotes = RS:FindFirstChild("SaltgraveRemotes")
local phases, scenes, toasts, view, bossUp = {}, {}, {}, nil, nil
local hits = {}
local function listen()
	E.side = "client"
	remotes.Phase.OnClientEvent:Connect(function(p, d) table.insert(phases, { p, d }) end)
	remotes.PlayScene.OnClientEvent:Connect(function(s) table.insert(scenes, s) end)
	remotes.Toast.OnClientEvent:Connect(function(k) table.insert(toasts, k) end)
	remotes.Profile.OnClientEvent:Connect(function(v) view = v end)
	remotes.Boss.OnClientEvent:Connect(function(m) bossUp = m end)
	remotes.Hit.OnClientEvent:Connect(function(i) hits[i.result] = (hits[i.result] or 0) + 1 end)
	E.side = "server"
end
listen()
local function phase() return phases[#phases] and phases[#phases][1] end
local function invoke(name, ...)
	local args = table.pack(...)
	local out
	local prev = E.side
	E.side = "client"
	E.task.spawn(function() out = table.pack(remotes[name]:InvokeServer(table.unpack(args, 1, args.n))) end)
	E.side = prev
	E.run(20, function() return out ~= nil end)
	return out and out[1], out and out[2]
end
local function send(name, ...) local p = E.side E.side = "client" remotes[name]:FireServer(...) E.side = p end
local function until_(s, f) return E.run(s, f) end
local function char() return E.player and E.player.Character end
local function root() local c = char() return c and c:FindFirstChild("HumanoidRootPart") end
local function hum() return char():FindFirstChildOfClass("Humanoid") end
local function put(pos) root().CFrame = rbx.CFrame.new(V3.new(pos.X, ground(pos.X, pos.Z) + 3, pos.Z)) end

until_(30, function() return phase() == "Menu" and view ~= nil end)
E.run(4)
check("menu shown, no character yet", phase() == "Menu" and char() == nil)
check("terrain written", (E.stats.voxels or 0) > 100000, E.stats.voxels)
check("Online is sealed", invoke("Begin", "Online") == false)
check("a bad mode is refused", invoke("Begin", { 1 }) == false)
errors("boot and menu")

-- first life
local beginOut
E.side = "client"
E.task.spawn(function() beginOut = remotes.Begin:InvokeServer("Normal") end)
E.side = "server"
until_(20, function() return #scenes > 0 end)
check("opening scene starts", scenes[1] == "Opening", scenes[1])
local s0 = E.clock
until_(170, function() return phase() == "Play" and char() ~= nil end)
check("play begins after the opening", phase() == "Play" and char() ~= nil, `{math.floor(E.clock - s0)}s of opening, {E.stats.voices or 0} voice lines`)
check("client ended the scene itself, server did not time out", E.clock - s0 < 140)
check("character is Ylva", view and view.character and view.character.name == "Ylva")
errors("opening scene")
assert(root(), "cannot go on without a character")
E.run(2)
do
	local r = root().Position
	check("stands on the ground", math.abs(r.Y - ground(r.X, r.Z) - hum().HipHeight - root().Size.Y / 2) < 0.6, r)
	local c0 = r
	E.input("W", true) E.run(1.5) E.input("W", false)
	check("W walks", (root().Position - c0).Magnitude > 5, (root().Position - c0).Magnitude)
	for _, w in { "Light1" } do
		E.tap("MouseButton1")
		check("a click swings", until_(1, function() return char():GetAttribute("State") == "Attack" end))
		E.run(1.5)
	end
	local c1 = root().Position
	E.input("D", true) E.run(0.1) E.tap("Space") E.input("D", false) E.run(0.8)
	check("dodge travels", (root().Position - c1).Magnitude > 7, (root().Position - c1).Magnitude)
	E.run(1)
	E.input("MouseButton2", true) E.run(0.4)
	check("block raises", char():GetAttribute("Blocking") == true)
	E.input("MouseButton2", false) E.run(0.5)
	check("block lowers", char():GetAttribute("Blocking") ~= true)
	-- a joint must have moved: poses run
	local moved = false
	for _, d in char():GetDescendants() do if d:IsA("Motor6D") and (d.Transform.Position.Magnitude > 0.001 or math.abs(d.Transform.LookVector.Z + 1) > 0.001) then moved = true break end end
	check("poses drive the joints", moved)
end
do
	local home = root().Position
	put(home + V3.new(150, 0, 0)) E.run(0.5)
	check("server pulls a teleporting client back", (root().Position - home).Magnitude < 30, (root().Position - home).Magnitude)
	-- From here on the bot travels by teleport, so the check is switched off.
	local MR = E.require("server", game:GetService("ServerScriptService").Saltgrave.MotionRules)
	MR.Capacity, MR.PerSecond = 1e9, 1e9
end
do
	local dressed = 0
	for h in E.tagged.Hero or {} do if h:FindFirstChild("HeroPiece") then dressed += 1 end end
	check("sculpted props are worn", dressed > 3, dressed)
end
errors("movement and actions")

-- fighting bot. Uses real input only; it turns the body the way lock-on would.
local function enemies()
	local o = {}
	for m in E.tagged.Combatant do
		if m:GetAttribute("Team") == "Dead" and m:GetAttribute("State") ~= "Dead" and (m:GetAttribute("HP") or 0) > 0 and m:FindFirstChild("HumanoidRootPart") then table.insert(o, m) end
	end
	return o
end
local function nearest(list)
	local best, bd = nil, math.huge
	for _, m in list do local d = (m.HumanoidRootPart.Position - root().Position).Magnitude if d < bd then best, bd = m, d end end
	return best, bd
end
local function fight(target, seconds, skill)
	local stop = E.clock + seconds
	local lastMove = nil
	while E.clock < stop and char() and char():GetAttribute("State") ~= "Dead" and target:GetAttribute("State") ~= "Dead" and (target:GetAttribute("HP") or 0) > 0 do
		local r, tr = root(), target:FindFirstChild("HumanoidRootPart")
		if not r or not tr then break end
		local to = (tr.Position - r.Position) * V3.new(1, 0, 1)
		local st = char():GetAttribute("State")
		if st == "Idle" or st == "Block" then r.CFrame = rbx.CFrame.lookAlong(r.Position, to.Unit) end
		if to.Magnitude > 60 then put(tr.Position + V3.new(5, 0, 0)) end
		local acts = target:GetAttribute("State") == "Attack"
		local id = `{target:GetAttribute("MoveStart")}`
		if to.Magnitude > 6.5 and st == "Idle" then
			r.CFrame = rbx.CFrame.lookAlong(r.Position + to.Unit * math.min(0.3, to.Magnitude - 5), to.Unit)
			E.step()
		elseif skill and acts and lastMove ~= id then
			-- roll when the blow is about to land
			local mv = E.require("server", RS.Saltgrave.Moves)[target:GetAttribute("MoveId")]
			local eta = target:GetAttribute("MoveStart") + mv.windup / (target:GetAttribute("MoveSpeed") or 1) - (1.7e9 + E.clock)
			if eta < 0.12 then lastMove = id E.tap("Space") E.run(0.1) else E.step() end
		elseif st == "Idle" and (char():GetAttribute("Stamina") or 0) > 25 and (char():GetAttribute("HP") < char():GetAttribute("MaxHP") * 0.4) and (char():GetAttribute("Drinks") or 0) > 0 then
			E.tap("X") E.run(0.4)
		elseif st == "Idle" and (char():GetAttribute("Stamina") or 0) > 20 then
			E.tap("MouseButton1") E.run(0.15)
		else
			E.step()
		end
	end
	return target:GetAttribute("State") == "Dead" or (target:GetAttribute("HP") or 0) <= 0
end

E.run(1)
local list = enemies()
check("the dead are on the shore", #list >= 10, #list)
do
	local m = nearest(list)
	put(m.HumanoidRootPart.Position + V3.new(6, 0, 0))
	E.run(1)
	local before = view.character.toll
	local won = fight(m, 60, true)
	E.run(1)
	check("bot beats the first rower", won, `HP left {char():GetAttribute("HP")}`)
	check("toll is paid", view.character.toll > before, view.character.toll)
	errors("first fight")
end
-- rest at a fire
local fires = {}
for _, f in game:GetService("CollectionService"):GetTagged("Shorefire") do
	if f:IsDescendantOf(game:GetService("Workspace")) then table.insert(fires, f) end -- the closed chapter's fires wait in ServerStorage
end
check("three fires", #fires == 3, #fires)
local function atFire(id)
	for _, f in fires do if f:GetAttribute("FireId") == id then
		put(f.PrimaryPart.Position + V3.new(4, 0, 0))
		E.run(0.6)
		E.tap("E")
		local ok = until_(4, function() return phase() == "Fire" end)
		E.run(1)
		return ok
	end end
	return false
end
for _, m in enemies() do m.HumanoidRootPart.CFrame = m.HumanoidRootPart.CFrame end
check("E rests at the Landing", atFire("Landing"))
check("HP full at the fire", char():GetAttribute("HP") == char():GetAttribute("MaxHP"))
check("cannot raise a stat without toll", view.character.toll >= view.nextCost or invoke("RaiseStat", "Vigor") == false)
check("a made-up stat is refused", invoke("RaiseStat", "Godhood") == false)
send("LeaveFire") E.run(2)
check("play resumes after the fire", phase() == "Play")
errors("fire")

-- die in Normal
do
	local tollBefore = view.character.toll
	local m = nearest(enemies())
	put(m.HumanoidRootPart.Position + V3.new(4, 0, 0))
	local died = until_(90, function() return phase() == "Dead" end)
	check("standing still gets you killed", died)
	local d = phases[#phases][2]
	check("death screen knows the cause", d and d.cause ~= nil, d and d.cause)
	check("you wake at the fire", until_(15, function() return phase() == "Play" and char() ~= nil and char():GetAttribute("State") ~= "Dead" end))
	E.run(1)
	check("toll was left behind", view.character.toll == 0 and (tollBefore == 0 or view.character.dropped ~= nil), tollBefore)
	if view.character.dropped then
		put(V3.new(view.character.dropped.x, 0, view.character.dropped.z)) E.run(0.6) E.tap("E") E.run(1)
		check("toll picked up again", view.character.toll == tollBefore, view.character.toll)
	end
	errors("death in Normal")
end

-- boss, with a character strong enough for the bot
E.side = "server"
local markers = game:GetService("Workspace").World.Markers
do
	atFire("Shipgrave")
	check("Shipgrave fire lit", view.character.lastFire == "Shipgrave", view.character.lastFire)
	send("LeaveFire") E.run(1)
	put(markers.BossArena.Position)
	local ok = until_(10, function() return scenes[#scenes] == "BossIntro" end)
	check("boss intro plays", ok, scenes[#scenes])
	check("boss fight starts", until_(60, function() return bossUp ~= nil end))
	errors("boss intro")
	local boss = bossUp
	if boss then
		local hp0, tries, won = boss:GetAttribute("HP"), 0, false
		repeat
			tries += 1
			won = fight(boss, 240, true)
			if not won and phase() == "Dead" then
				until_(15, function() return phase() == "Play" end) E.run(1)
				put(markers.BossArena.Position) until_(15, function() return bossUp ~= nil end) boss = bossUp or boss
			end
		until won or tries >= 6
		check("bot can beat Hallvard", won, `{tries} tries, level {view.level}, HP {hp0}, left {boss:GetAttribute("HP")}`)
		check("ending plays", until_(20, function() return scenes[#scenes] == "Ending" end), scenes[#scenes])
		check("play goes on after the ending", until_(100, function() return phase() == "Play" and char() and char():GetAttribute("State") == "Idle" end), phase())
		check("the Oar is given", view.character.weapons.Oar ~= nil)
		check("boss flag saved in view", view.character.flags.hallvard == true)
		errors("boss and ending")
		atFire("Shipgrave")
		local lv = view.level
		local raised = invoke("RaiseStat", "Vigor")
		E.run(0.3) -- the new Profile arrives just after the answer
		check("toll buys a level", raised == true and view.level == lv + 1, view.level)
		check("Oar equips", invoke("EquipWeapon", "Oar") == true)
		send("LeaveFire") E.run(1)
		errors("levelling")
	end
end

-- save, leave, return
local savedLevel, savedToll = view.level, view.character.toll
E.leave()
check("saved on leave", E.saves > 0, E.saves)
phases, view = {}, nil
E.join() listen()
until_(60, function() return view ~= nil and phase() == "Menu" end)
E.run(3)
check("progress is back after rejoin", view ~= nil and view.level == savedLevel and view.character.toll == savedToll, view and view.level)
errors("rejoin")

-- Hardcore
E.side = "client"
E.task.spawn(function() remotes.Begin:InvokeServer("Hardcore") end)
E.side = "server"
until_(60, function() return phase() == "Play" and char() ~= nil end)
check("Hardcore begins with the same character", phase() == "Play" and view.level == savedLevel and view.mode == "Hardcore")
E.run(1)
put(V3.new(0, 0, -250)) root().CFrame = rbx.CFrame.new(0, -30, -250)
until_(20, function() return phase() == "Dead" or phase() == "Menu" end)
until_(60, function() return phase() == "Menu" end)
E.run(2)
check("Hardcore death returns to the menu", phase() == "Menu")
check("the character is gone, the name is kept", view.character == nil and #view.fallen == 1 and view.fallen[1].name == "Ylva", view.fallen[1] and view.fallen[1].cause)
E.side = "client"
E.task.spawn(function() remotes.Begin:InvokeServer("Hardcore") end)
E.side = "server"
until_(170, function() return phase() == "Play" and char() ~= nil end)
check("someone new takes the oar", view.character and view.character.name ~= "Ylva" and view.character.generation == 2 and view.level == 1, view.character and view.character.name)
errors("Hardcore")

-- no DataStores at all, and broken voices
E.leave()
E.storeMode, E.ttsFails, E.noMeshes, phases, view = "down", true, true, {}, nil
E.join(2002) listen()
until_(120, function() return view ~= nil and phase() == "Menu" end)
check("game opens without saves and says so", view ~= nil and view.saving == false)
errors("no DataStore")
E.close()
print(`hits: {serde.encode("json", hits)}  toasts: {table.concat(toasts, ",")}`)
print(`sounds {E.stats.sounds}, particles {E.stats.particles}, rays {E.stats.rays}, steps {E.steps}, real {math.floor(os.clock() - t0)}s`)
print(`sculpted meshes built {E.stats.meshes or 0}, triangles {E.stats.triangles or 0}`)
local uniq = {}
for _, w in E.warnings do uniq[w] = (uniq[w] or 0) + 1 end
for w, n in uniq do print(`WARN x{n} {w:sub(1, 300)}`) end
print(`{passes} passed, {fails} failed`)
process.exit(fails == 0 and 0 or 1)
