-- Loads the pure pose modules outside Roblox, exactly as they ship.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local PLAY = "src/StarterPlayerScripts/Saltgrave/Play/"

return function()
	local cache = {}
	local function import(name: string)
		if cache[name] == nil then
			local parent = setmetatable({}, { __index = function(_, k) return k end })
			local chunk = luau.load(luau.compile(fs.readFile(PLAY .. name .. ".luau")), {
				debugName = name,
				environment = { script = { Parent = parent }, require = import, CFrame = roblox.CFrame, Vector3 = roblox.Vector3 },
				injectGlobals = true,
			})
			cache[name] = chunk()
		end
		return cache[name]
	end
	local solver, clips = import("PoseSolver"), import("Clips")
	local lib = { solver = solver, clips = clips }
	local V = roblox.Vector3.new

	-- Rig numbers from tools/rig_preview.py -> what the animator reads from the live Motor6Ds.
	function lib.rig(r)
		local j = {}
		for _, o in r.joints do
			j[o.n] = { c0 = V(o.c0[1], o.c0[2], o.c0[3]), c1 = V(o.c1[1], o.c1[2], o.c1[3]), p = o.p, c = o.c }
		end
		local grip = j.WeaponGrip
		local f = r.foot.size
		return {
			joints = r.joints, map = j, weapon = r.weapon, tip = V(r.tip[1], r.tip[2], r.tip[3]), foot = V(f[1], f[2], f[3]), root = r.root,
			dims = solver.dims(j, r.root, V(f[1], f[2], f[3]), grip.c0, r.gripL and V(r.gripL[1], r.gripL[2], r.gripL[3]) or V(-grip.c0.X, grip.c0.Y, grip.c0.Z),
				V(r.off[1], r.off[2], r.off[3]) - grip.c1, V(r.tip[1], r.tip[2], r.tip[3]) - grip.c1),
		}
	end
	function lib.pose(rig, name, clip, t, opt)
		local c = assert(clips.get(clip, name, rig.weapon), "no clip " .. clip)
		local p, out = solver.new(), {}
		clips.sample(c, t, p)
		if opt and opt.dir then
			if c.stride > 0 then
				solver.steer(p, opt.dir[1], opt.dir[2], 1)
			end
			solver.solve(p, rig.dims, out, opt.dir[1], opt.dir[2])
		else
			solver.solve(p, rig.dims, out)
		end
		solver.cloak(p, out, opt and opt.blow or 4, 0)
		return out, p, c
	end
	-- World CFrames of every limb, root at its standing height above ground 0.
	function lib.world(rig, pose)
		local w = { HumanoidRootPart = roblox.CFrame.new(0, rig.root, 0) }
		for _, o in rig.joints do
			local j = rig.map[o.n]
			w[o.c] = w[o.p] * roblox.CFrame.new(j.c0) * (pose[o.n] or roblox.CFrame.new()) * roblox.CFrame.new(-j.c1)
		end
		return w
	end
	return lib
end
