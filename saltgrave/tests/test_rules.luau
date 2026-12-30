local loader = require("./loader")
local s = loader.suite("rules")
local w = loader.new()
local Rules = w.require("ReplicatedStorage/Saltgrave/Rules")
local Moves = w.require("ReplicatedStorage/Saltgrave/Moves")
local Config = w.require("ReplicatedStorage/Saltgrave/Config")
local V = w.env.Vector3

s.test("a new person is level 1", function()
	s.equal(Rules.level(Rules.newStats()), 1)
	s.equal(Rules.maxHealth(Rules.newStats()), Config.BaseHealth)
end)
s.test("costs rise with every level", function()
	for level = 1, 156 do
		assert(Rules.levelCost(level + 1) > Rules.levelCost(level), level)
	end
end)
s.test("every stat raises something", function()
	local a, b = Rules.newStats(), { Vigor = 2, Breath = 2, Might = 2, Resolve = 2 }
	assert(Rules.maxHealth(b) > Rules.maxHealth(a))
	assert(Rules.maxStamina(b) > Rules.maxStamina(a))
	assert(Rules.maxPoise(b) > Rules.maxPoise(a))
	assert(Rules.power(b, "Axe", 0) > Rules.power(a, "Axe", 0))
	assert(Rules.blockReduction(b) > Rules.blockReduction(a))
	assert(Rules.blockReduction({ Vigor = 1, Breath = 1, Might = 1, Resolve = 40 }) <= 0.95)
end)
s.test("arc: ahead, behind, edge, range, height", function()
	local o, f = V.new(0, 0, 0), V.new(0, 0, -1)
	assert(Rules.inArc(o, f, V.new(0, 0, -7), 8, 90, 6))
	assert(not Rules.inArc(o, f, V.new(0, 0, 7), 8, 90, 6))
	assert(Rules.inArc(o, f, V.new(0, 0, 7), 8, 360, 6))
	assert(Rules.inArc(o, f, V.new(4.9, 0, -5), 8, 90, 6))
	assert(not Rules.inArc(o, f, V.new(5.1, 0, -5), 8, 90, 6))
	assert(not Rules.inArc(o, f, V.new(0, 0, -8.1), 8, 90, 6))
	assert(not Rules.inArc(o, f, V.new(0, 7, -3), 8, 90, 6))
	assert(not Rules.inArc(o, V.new(0, 1, 0), V.new(0, 0, -5), 8, 90, 6))
end)
s.test("every move can be seen coming and ends", function()
	for id, m in Moves do
		assert(m.windup + m.active + m.recover > 0, id)
		if m.damage > 0 then
			assert(m.windup >= 0.2 and m.active > 0 and m.recover > 0 and m.range > 0, id)
		end
	end
end)
s.done()
