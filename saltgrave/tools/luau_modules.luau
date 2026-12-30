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
		local gripR = V(r.gripR[1], r.gripR[2], r.gripR[3])
		local off, tip = r.off and V(r.off[1], r.off[2], r.off[3]), r.tip and V(r.tip[1], r.tip[2], r.tip[3])
		local rig = {
			joints = r.joints, map = j, weapon = r.weapon, tip = tip, foot = V(f[1], f[2], f[3]), root = r.root, end_ = r["end"] and V(r["end"][1], r["end"][2], r["end"][3]),
			dims = solver.dims(j, r.root, V(f[1], f[2], f[3]), gripR, V(-gripR.X, gripR.Y, gripR.Z), off and grip and off - grip.c1, tip and grip and tip - grip.c1),
		}
		if j.Chain1 then
			rig.lengths = solver.chainLengths(function(n) return j["Chain" .. n] end)
			rig.chainRoot = j.Chain1.c0 - grip.c1
		end
		return rig
	end
	-- A pose with everything that needs time to get there: the chain is swung from the start of the clip up to t.
	-- `times` are windup, active, recover of a move; other clips use their own seconds.
	function lib.live(rig, name, clip, t, times)
		if not rig.lengths then
			return lib.pose(rig, name, clip, t)
		end
		local c = assert(clips.get(clip, name, rig.weapon), "no clip " .. clip)
		local chain = solver.newChain(rig.dims.k, rig.chainRoot, rig.lengths)
		local function secs(at)
			if c.kind ~= "move" then return at * (if c.stride > 0 then 0.9 else c.seconds) end
			local s = 0
			for i = 1, 3 do s += math.clamp(at - i + 1, 0, 1) * (times or { 0.95, 0.28, 0.75 })[i] end
			return s
		end
		local total, now, lead = secs(t), 0, -1.2
		local out, p
		now = lead
		while true do
			local at = 0
			if c.kind == "move" then
				local w = times or { 0.95, 0.28, 0.75 }
				at = clips.phase(math.max(0, now), w[1], w[2], w[3])
			else
				at = now / secs(1)
				if c.kind == "once" then at = math.max(0, at) end
			end
			if now >= total then at = t end
			out, p = lib.pose(rig, name, clip, at)
			local body = roblox.CFrame.new(0, rig.root, 0)
			solver.chain(chain, body * solver.grip(out, rig.dims), body.Position, 0, p[44], 1 / 60, out)
			if now >= total then break end
			now = math.min(total, now + 1 / 60)
		end
		return out, p, c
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
