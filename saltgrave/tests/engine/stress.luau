-- Gamepad play, repeated trips to the menu, and a leak check. Run after build.py: lune run tests/engine/stress.luau
local process = require("@lune/process")
local E = require("./Engine")
local fails = 0
local function check(name, ok, extra)
	if not ok then fails += 1 end
	print(`{ok and "PASS" or "FAIL"}  {name}{extra ~= nil and `  ({extra})` or ""}`)
end
local g = E.load("Saltgrave.rbxlx", function() return 5 end)
E.runScripts(g:GetService("ServerScriptService"), "Script", "server")
E.join()
local remotes = g:GetService("ReplicatedStorage"):FindFirstChild("SaltgraveRemotes")
local phase
E.side = "client"
remotes.Phase.OnClientEvent:Connect(function(p) phase = p end)
E.side = "server"
local function client(f) local s = E.side E.side = "client" E.task.spawn(f) E.side = s end
local function begin(limit)
	client(function() remotes.Begin:InvokeServer("Normal") end)
	return E.run(limit, function() return phase == "Play" and E.player.Character ~= nil end)
end
local function me(k) return E.player.Character:GetAttribute(k) end
local function census() local n = 0 E.each(g, function() n += 1 end) return n end

E.run(20, function() return phase == "Menu" end)
E.run(3)
-- hold-to-skip must end the opening early, once
client(function() remotes.Begin:InvokeServer("Normal") end)
E.run(6)
local t = E.clock
E.input("Space", true)
E.run(30, function() return phase == "Play" and E.player.Character ~= nil end)
E.input("Space", false)
check("holding Space skips the opening", phase == "Play" and E.clock - t < 12, math.floor(E.clock - t) .. "s")
E.run(1.5)
-- gamepad
for key, state in { ButtonR1 = "Attack", ButtonR2 = "Attack", ButtonL2 = "Parry", ButtonX = "Drink", ButtonB = "Dodge" } do
	E.run(2, function() return me("State") == "Idle" end)
	E.tap(key)
	check(`gamepad {key}`, E.run(1, function() return me("State") == state end), me("State"))
	E.run(2.2)
end
E.input("ButtonL1", true) E.run(0.5)
check("gamepad LB blocks", me("Blocking") == true)
E.input("ButtonL1", false) E.run(0.6)
check("gamepad LB lets go", me("Blocking") ~= true)
-- mashing everything at once must never wedge the character
local keys = { "MouseButton1", "Space", "F", "R", "X", "Q", "Tab", "E" }
for i = 1, 160 do E.tap(keys[i * 5 % #keys + 1], 0.02) E.run(0.03) end
check("free again after mashing", E.run(8, function() return me("State") == "Idle" or me("State") == "Dead" end), me("State"))
-- in and out of the menu
local sizes = {}
for i = 1, 6 do
	E.run(12, function() return phase == "Play" end)
	client(function() remotes.ToMenu:FireServer() end)
	local ok = E.run(15, function() return phase == "Menu" end)
	E.run(2)
	if not ok or not begin(20) then check(`menu round {i}`, false, phase) break end
	E.run(8)
	sizes[i] = census()
end
check("six trips to the menu", #sizes == 6)
check("no objects pile up", #sizes == 6 and sizes[6] - sizes[2] < 120, table.concat(sizes, " "))
-- a long quiet session
local a = census()
E.run(150)
local b = census()
check("nothing leaks in a long session", b - a < 150, `{a} -> {b}`)
check("no script errors", #E.errors == 0, #E.errors)
for i = 1, math.min(4, #E.errors) do print(E.errors[i]:sub(1, 700)) end
local seen = {}
for _, w in E.warnings do if not seen[w] then seen[w] = true print("WARN", w:sub(1, 250)) end end
process.exit(fails == 0 and 0 or 1)
