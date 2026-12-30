-- lune run tools/clip_dump.luau in.json out.json : poses from the real Clips/PoseSolver modules.
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")
local load = require("./luau_modules")

local input = serde.decode("json", fs.readFile(process.args[1]))
local lib = load()
local rigs = {}
for name, r in input.rigs do
	rigs[name] = lib.rig(r)
end
local result = {}
for i, w in input.wanted do
	local rig = rigs[w.rig]
	local name = w.rig:match("^%a+") -- Guard_Hollowness is a Guard
	local joints
	if rig.lengths then
		joints = lib.live(rig, name, w.clip, w.t, w.times)
	else
		joints = lib.pose(rig, name, w.clip, w.t, w)
	end
	local row = {}
	for n, cf in joints do
		row[n] = { cf:GetComponents() }
	end
	result[i] = row
end
fs.writeFile(process.args[2], serde.encode("json", result))
