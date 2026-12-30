-- A small stand-in for the Roblox engine, run by Lune.
-- It loads the built .rbxlx, rejects members the real API does not have, and runs the real
-- server and client scripts on a virtual clock. It is NOT Roblox: no rendering, crude physics.
local rbx = require("@lune/roblox")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")

local API = serde.decode("json", fs.readFile("tests/engine/api.json"))
local V3, CFr, V2, U2 = rbx.Vector3, rbx.CFrame, rbx.Vector2, rbx.UDim2

local E = { clock = 0, errors = {}, warnings = {}, prints = {}, side = "server", storeMode = "ok", stores = {}, quiet = true, stats = {} }
local D = setmetatable({}, { __mode = "k" }) -- proxy -> data
local TYPES = setmetatable({}, { __mode = "k" }) -- other fake userdata -> type name
local hostTypeof = typeof
local function typeof(v) return if D[v] then "Instance" else TYPES[v] or hostTypeof(v) end
E.data = D

-- Lune makes a new EnumItem on each read; tables keyed by them need one object each.
local enumCache, enumSets = {}, {}
local function canon(item)
	local key = tostring(item)
	enumCache[key] = enumCache[key] or item
	return enumCache[key]
end
local EnumShim = setmetatable({}, { __index = function(_, name)
	local set = enumSets[name]
	if set then return set end
	local real = rbx.Enum[name]
	set = setmetatable({
		GetEnumItems = function() local o = {} for i, v in real:GetEnumItems() do o[i] = canon(v) end return o end,
		FromName = function(_, n) for _, v in real:GetEnumItems() do if v.Name == n then return canon(v) end end return nil end,
		FromValue = function(_, n) for _, v in real:GetEnumItems() do if v.Value == n then return canon(v) end end return nil end,
	}, { __index = function(_, k)
		local ok, v = pcall(function() return real[k] end)
		if ok then return canon(v) end
		if name == "KeyCode" and k == "Unknown" then return canon(real.World95) end
		error(`{k} is not a valid member of "Enum.{name}"`, 2)
	end })
	enumSets[name] = set
	return set
end })

------------------------------------------------------------------ scheduler
local sideOf = setmetatable({}, { __mode = "k" })
local sleepers, deferred, cancelled = {}, {}, setmetatable({}, { __mode = "k" })

local function report(side, msg, th)
	local text = `[{side}] {msg}`
	table.insert(E.errors, text .. "\n" .. (th and debug.traceback(th) or ""))
end

local function resume(th, ...)
	if cancelled[th] or coroutine.status(th) ~= "suspended" then
		return
	end
	local prev = E.side
	E.side = sideOf[th] or prev
	local ok, err = coroutine.resume(th, ...)
	if not ok then
		report(E.side, tostring(err), th)
	end
	E.side = prev
end

local task = {}
local function thread(f)
	local th = type(f) == "thread" and f or coroutine.create(f)
	sideOf[th] = sideOf[th] or E.side
	return th
end
function task.spawn(f, ...)
	local th = thread(f)
	resume(th, ...)
	return th
end
function task.defer(f, ...)
	local th = thread(f)
	table.insert(deferred, { th, table.pack(...) })
	return th
end
function task.delay(t, f, ...)
	local th = thread(f)
	table.insert(sleepers, { at = E.clock + (t or 0), th = th, args = table.pack(...) })
	return th
end
function task.wait(t)
	local th = coroutine.running()
	sideOf[th] = sideOf[th] or E.side
	local start = E.clock
	table.insert(sleepers, { at = E.clock + math.max(t or 0, 1e-4), th = th, start = start })
	return coroutine.yield()
end
function task.cancel(th)
	if coroutine.status(th) == "suspended" then
		cancelled[th] = true
	end
end
function task.synchronize() end
function task.desynchronize() end
E.task = task

local function flush()
	local guard = 0
	while #deferred > 0 do
		guard += 1
		if guard > 200 then
			report(E.side, "deferred event loop did not settle")
			deferred = {}
			return
		end
		local q = deferred
		deferred = {}
		for _, d in q do
			resume(d[1], table.unpack(d[2], 1, d[2].n))
		end
	end
end
E.flush = flush

local function wake()
	local due = {}
	for i = #sleepers, 1, -1 do
		if sleepers[i].at <= E.clock then
			table.insert(due, table.remove(sleepers, i))
		end
	end
	table.sort(due, function(a, b) return a.at < b.at end)
	for _, s in due do
		if s.args then
			resume(s.th, table.unpack(s.args, 1, s.args.n))
		else
			resume(s.th, E.clock - s.start)
		end
	end
end

------------------------------------------------------------------ signals
local function newSignal(immediate)
	local conns = {}
	local sig = newproxy(true)
	local mt = getmetatable(sig)
	mt.__type = "RBXScriptSignal" TYPES[sig] = "RBXScriptSignal"
	local api = {}
	local function connect(f, once)
		assert(type(f) == "function", "Connect needs a function")
		local c = { f = f, on = true, side = E.side, once = once }
		table.insert(conns, c)
		local p = newproxy(true)
		local pm = getmetatable(p)
		pm.__type = "RBXScriptConnection" TYPES[p] = "RBXScriptConnection"
		pm.__index = function(_, k)
			if k == "Connected" then return c.on end
			if k == "Disconnect" then
				return function()
					c.on = false
					local i = table.find(conns, c)
					if i then table.remove(conns, i) end
				end
			end
			error(`{k} is not a member of RBXScriptConnection`, 2)
		end
		return p
	end
	function api.Connect(_, f) return connect(f, false) end
	function api.Once(_, f) return connect(f, true) end
	function api.ConnectParallel(_, f) return connect(f, false) end
	function api.Wait()
		local th = coroutine.running()
		sideOf[th] = sideOf[th] or E.side
		connect(function(...) resume(th, ...) end, true)
		return coroutine.yield()
	end
	mt.__index = function(_, k)
		return api[k] or error(`{k} is not a member of RBXScriptSignal`, 2)
	end
	local function fire(...)
		if #conns == 0 then return end
		for _, c in table.clone(conns) do
			if c.on then
				if c.once then
					c.on = false
					table.remove(conns, table.find(conns, c))
				end
				local th = coroutine.create(function(...)
					if c.on or c.once then c.f(...) end
				end)
				sideOf[th] = c.side
				if immediate then resume(th, ...) else table.insert(deferred, { th, table.pack(...) }) end
			end
		end
	end
	return { sig = sig, fire = fire, clear = function() for _, c in conns do c.on = false end table.clear(conns) end, conns = conns }
end

------------------------------------------------------------------ class info
local memberCache = {}
local function members(cls)
	local m = memberCache[cls]
	if not m then
		local info = API[cls] or error("unknown class " .. cls)
		m = API[info[1]] and table.clone(members(info[1])) or {}
		for k, v in info[3] do m[k] = v end
		memberCache[cls] = m
	end
	return m
end
local isaCache = {}
local function isA(cls, base)
	local key = cls .. ":" .. base
	local r = isaCache[key]
	if r == nil then
		local c = cls
		r = false
		while API[c] do
			if c == base then r = true break end
			c = API[c][1]
		end
		isaCache[key] = r
	end
	return r
end
E.isA = isA

local IMMEDIATE = { Heartbeat = true, RenderStepped = true, PreRender = true, PreSimulation = true, PostSimulation = true, Stepped = true, PreAnimation = true }
local defaults = {
	bool = false, float = 0, double = 0, int = 0, int64 = 0, string = "", ContentId = "",
	Vector3 = V3.zero, Vector2 = V2.zero, CFrame = CFr.new(), Color3 = rbx.Color3.new(0, 0, 0), UDim2 = U2.new(), UDim = rbx.UDim.new(),
}
local SPECIAL = {
	Humanoid = { Health = 100, MaxHealth = 100, WalkSpeed = 16, HipHeight = 2, MoveDirection = V3.zero, AutoRotate = true },
	Sound = { IsLoaded = true, TimeLength = 2, Volume = 0.5, PlaybackSpeed = 1 }, SoundGroup = { Volume = 0.5 },
	AudioTextToSpeech = { IsLoaded = false, TimeLength = 2, Volume = 1, Pitch = 0, PlaybackSpeed = 1, Speed = 1 },
	Camera = { ViewportSize = V2.new(1920, 1080), FieldOfView = 70 },
	UserInputService = { KeyboardEnabled = true, MouseEnabled = true, GamepadEnabled = false, TouchEnabled = false, WindowFocused = true },
	Players = { MaxPlayers = 10 }, GuiService = { MenuIsOpen = false, TopbarInset = rbx.Rect.new(0, 0, 1920, 58) }, BaseScript = { Enabled = true },
	BasePart = { AssemblyMass = 10, Mass = 10 },
	TextLabel = { TextFits = true }, GuiBase2d = { AbsoluteSize = V2.new(1920, 1080) },
	ParticleEmitter = { Rate = 20 },
}
local OKTYPE = { bool = "boolean", float = "number", double = "number", int = "number", int64 = "number", string = "string", ContentId = "string",
	Vector3 = "Vector3", Vector2 = "Vector2", CFrame = "CFrame", Color3 = "Color3", UDim2 = "UDim2", UDim = "UDim",
	ColorSequence = "ColorSequence", NumberSequence = "NumberSequence", NumberRange = "NumberRange", Font = "Font", Rect = "Rect", TweenInfo = "TweenInfo" }

local M = {} -- methods: M[Class][name](self, data, ...)
local GET, SET = {}, {} -- property hooks by name: f(proxy, data[, value]) -> handled value
local byNativeId = {}
E.tagged = {} -- tag -> { [proxy] = true }
local tagSignals = {}
local wrapNew

local function signal(d, name)
	local s = d.signals[name]
	if not s then
		s = newSignal(IMMEDIATE[name])
		d.signals[name] = s
	end
	return s
end
function E.fire(p, name, ...)
	local d = D[p]
	assert(members(d.cls)[name], `{d.cls} has no event {name}`)
	signal(d, name).fire(...)
end

local function fullName(p)
	local out = {}
	while p do table.insert(out, 1, D[p].name) p = D[p].parent end
	return table.concat(out, ".")
end
E.fullName = fullName

local function readProp(p, d, k, info)
	if k == "Enabled" and isA(d.cls, "BaseScript") and d.props[k] == nil then return true end
	local v = d.props[k]
	if v ~= nil then
		if v == E.NIL then return nil end
		return v
	end
	if d.native then
		local ok, nv = pcall(function() return d.native[k] end)
		if ok and nv ~= nil then
			if typeof(nv) == "Instance" then nv = byNativeId[nv:GetAttribute("__id")] end
			if hostTypeof(nv) == "EnumItem" then nv = canon(nv) end
			if nv ~= nil then d.props[k] = nv end
			return nv
		end
	end
	local c = d.cls
	while API[c] do
		if SPECIAL[c] and SPECIAL[c][k] ~= nil then return SPECIAL[c][k] end
		c = API[c][1]
	end
	if info[2] == "E" then
		local e = EnumShim[info[3]]
		return e:GetEnumItems()[1]
	end
	return defaults[info[3]]
end
E.NIL = newproxy()

local function changed(d, p, k)
	local s = d.signals["\0" .. k]
	if s then s.fire() end
	if d.signals.Changed then d.signals.Changed.fire(k) end
end

local function each(p, f)
	for _, c in D[p].children do f(c) each(c, f) end
end
E.each = each
local function setParent(p, d, new)
	if d.parent == new then return end
	if d.destroyed then error(`The Parent property of {d.name} is locked`, 3) end
	local old = d.parent
	if old then
		local od = D[old]
		table.remove(od.children, table.find(od.children, p))
		signal(od, "ChildRemoved").fire(p)
		local a = old
		while a do
			local s = D[a].signals.DescendantRemoving
			if s then s.fire(p) each(p, function(x) s.fire(x) end) end
			a = D[a].parent
		end
	end
	local wasIn = d.inGame
	d.parent = new
	local nowIn = false
	if new then
		local nd = D[new]
		assert(nd, "Parent must be an Instance")
		local q = new
		while q do
			if q == p then error("circular parent", 3) end
			q = D[q].parent
		end
		table.insert(nd.children, p)
		if nd.signals.ChildAdded then nd.signals.ChildAdded.fire(p) end
		if nd.waiters then
			for _, w in table.clone(nd.waiters) do if w.name == d.name then table.remove(nd.waiters, table.find(nd.waiters, w)) table.insert(deferred, { w.th, table.pack(p) }) end end
		end
		local a = new
		while a do
			local s = D[a].signals.DescendantAdded
			if s then s.fire(p) each(p, function(x) s.fire(x) end) end
			a = D[a].parent
		end
		nowIn = nd.inGame
	end
	local function mark(x)
		local xd = D[x]
		xd.inGame = nowIn
		if xd.signals.AncestryChanged then xd.signals.AncestryChanged.fire(p, new) end
		if wasIn ~= nowIn then
			for tag in xd.tags do
				E.tagged[tag] = E.tagged[tag] or {}
				E.tagged[tag][x] = nowIn or nil
				local s = tagSignals[(nowIn and "+" or "-") .. tag]
				if s then s.fire(x) end
			end
		end
	end
	mark(p)
	each(p, mark)
	changed(d, p, "Parent")
end

local function checkValue(d, k, info, v)
	if info[2] == "C" then
		if v ~= nil and not D[v] then error(`{d.cls}.{k}: expected Instance, got {typeof(v)}`, 4) end
	elseif info[2] == "E" then
		if typeof(v) == "EnumItem" then
			if tostring(v.EnumType):gsub("^Enum%.", "") ~= info[3] then error(`{d.cls}.{k}: wrong enum {v}`, 4) end
		else error(`{d.cls}.{k}: expected Enum.{info[3]}, got {typeof(v)}`, 4) end
	else
		local want = OKTYPE[info[3]]
		if want and typeof(v) ~= want and not (want == "string" and type(v) == "number") then
			error(`{d.cls}.{k}: expected {want}, got {typeof(v)}`, 4)
		end
		if type(v) == "number" and v ~= v then error(`{d.cls}.{k}: NaN`, 4) end
	end
end

local function proxyFor(d)
	local p = newproxy(true)
	D[p] = d
	local mt = getmetatable(p)
	mt.__type = "Instance"
	mt.__tostring = function() return d.name end
	mt.__index = function(_, k)
		if k == "Name" then return d.name elseif k == "Parent" then return d.parent elseif k == "ClassName" then return d.cls end
		local info = members(d.cls)[k]
		if info then
			local t = info[1]
			if t == "P" then
				local g = GET[k]
				if g then
					local v = g(p, d)
					if v ~= nil then return v end
				end
				return readProp(p, d, k, info)
			elseif t == "F" then
				local c = d.cls
				while API[c] do
					if M[c] and M[c][k] then
						local f = M[c][k]
						return function(self, ...)
							if self ~= p then error(`call {k} with ':'`, 2) end
							return f(p, d, ...)
						end
					end
					c = API[c][1]
				end
				error(`engine stub: {d.cls}:{k} is not implemented`, 2)
			elseif t == "E" then
				return signal(d, k).sig
			end
			return d.props[k]
		end
		for _, c in d.children do if D[c].name == k then return c end end
		error(`{k} is not a valid member of {d.cls} "{fullName(p)}"`, 2)
	end
	mt.__newindex = function(_, k, v)
		if k == "Name" then
			assert(type(v) == "string", "Name must be a string")
			d.name = v
			changed(d, p, "Name")
			return
		elseif k == "Parent" then
			setParent(p, d, v)
			return
		end
		local info = members(d.cls)[k]
		if not info then error(`{k} is not a valid member of {d.cls} "{fullName(p)}"`, 2) end
		if info[1] == "C" then d.props[k] = v d.props[k .. "\0side"] = E.side return end
		if info[1] ~= "P" or info[4] ~= 1 then error(`{d.cls}.{k} cannot be written by scripts`, 2) end
		checkValue(d, k, info, v)
		if SET[k] and SET[k](p, d, v) then changed(d, p, k) return end
		local old = d.props[k]
		d.props[k] = if v == nil then E.NIL else v
		if old ~= v then changed(d, p, k) end
	end
	return p
end

function wrapNew(cls, name)
	return proxyFor({ cls = cls, name = name or cls, children = {}, props = {}, attrs = {}, tags = {}, signals = {}, inGame = false })
end

------------------------------------------------------------------ physics bits
local grid, CELL = {}, 16
E.ground = function(_x, _z) return 0 end
local function rootOf(p)
	local a = D[p].parent
	while a do
		if D[a].cls == "Model" then
			for _, c in D[a].children do if D[c].name == "HumanoidRootPart" then return c end end
		end
		a = D[a].parent
	end
	return nil
end
local function rawCF(p, d)
	local cf = d.props.CFrame
	if cf == nil then
		cf = d.native and d.native.CFrame or CFr.new()
		d.props.CFrame = cf
	end
	return cf
end
local function cframeOf(p)
	local d = D[p]
	if d.follow == nil then
		local r = rootOf(p)
		if r and r ~= p and not D[r].destroyed then
			d.follow = r
			d.rel = rawCF(r, D[r]):Inverse() * rawCF(p, d)
			if d.rel.Position.Magnitude > 15 then d.rel = CFr.new(1, 0, -2) end
		else
			d.follow = false
		end
	end
	if d.follow then return cframeOf(d.follow) * d.rel end
	return rawCF(p, d)
end
E.cframeOf = cframeOf
function GET.CFrame(p, d) if isA(d.cls, "BasePart") then return cframeOf(p) end return nil end
function GET.Position(p, d) if isA(d.cls, "BasePart") then return cframeOf(p).Position end return nil end
function GET.WorldPosition(p, d) return M.Attachment._world(p, d).Position end
function GET.WorldCFrame(p, d) return M.Attachment._world(p, d) end
function GET.AssemblyRootPart(p, d) return d.follow or p end
function GET.AssemblyLinearVelocity(p, d) cframeOf(p) return d.follow and D[d.follow].props.AssemblyLinearVelocity or d.props.AssemblyLinearVelocity or V3.zero end
function SET.CFrame(p, d, v)
	if not isA(d.cls, "BasePart") then return false end
	cframeOf(p)
	d.follow = false
	d.props.CFrame = v
	return true
end
function SET.Position(p, d, v)
	if not isA(d.cls, "BasePart") then return false end
	return SET.CFrame(p, d, cframeOf(p).Rotation + v)
end
function SET.Character(p, d, v)
	local old = d.props.Character
	if old == E.NIL then old = nil end
	if old == v then return true end
	if old and not D[old].destroyed then signal(d, "CharacterRemoving").fire(old) end
	d.props.Character = if v == nil then E.NIL else v
	if v then signal(d, "CharacterAdded").fire(v) end
	return true
end
function GET.AbsoluteSize(p, d)
	if isA(d.cls, "LayerCollector") or not d.parent then return V2.new(1920, 1080) end
	local ps = GET.AbsoluteSize(d.parent, D[d.parent])
	local s = isA(d.cls, "GuiObject") and p.Size or U2.fromScale(1, 1)
	return V2.new(ps.X * s.X.Scale + s.X.Offset, ps.Y * s.Y.Scale + s.Y.Offset)
end
GET.AbsoluteCanvasSize = GET.AbsoluteSize
function GET.TextBounds(p) return V2.new(#p.Text * p.TextSize * 0.5, p.TextSize) end
function GET.LocalPlayer() return E.side == "client" and E.player or nil end
function GET.CurrentCamera() return E.camera end
function GET.Terrain() return E.terrain end
function GET.IsPlaying(p, d) if isA(d.cls, "Sound") then return (d.playing or 0) > E.clock end return d.playing ~= nil and d.playing > E.clock end

local function gridAdd(p)
	local d = D[p]
	local cf, size = cframeOf(p), p.Size
	local r = size.Magnitude / 2
	for x = (cf.X - r) // CELL, (cf.X + r) // CELL do
		for z = (cf.Z - r) // CELL, (cf.Z + r) // CELL do
			local k = x * 4096 + z
			grid[k] = grid[k] or {}
			table.insert(grid[k], p)
		end
	end
	d.gridded = true
end
local function rayBox(cf, size, o, dir)
	local lo, ld = cf:PointToObjectSpace(o), cf:VectorToObjectSpace(dir)
	local t0, t1, axis, sign = 0, 1, nil, 1
	for _, a in { "X", "Y", "Z" } do
		local h, p0, v = size[a] / 2, lo[a], ld[a]
		if math.abs(v) < 1e-9 then
			if math.abs(p0) > h then return nil end
		else
			local a0, a1 = (-h - p0) / v, (h - p0) / v
			local s = -1
			if a0 > a1 then a0, a1, s = a1, a0, 1 end
			if a0 > t0 then t0, axis, sign = a0, a, s end
			t1 = math.min(t1, a1)
			if t0 > t1 then return nil end
		end
	end
	if not axis then return nil end -- started inside
	return t0, cf:VectorToWorldSpace(V3.new(axis == "X" and sign or 0, axis == "Y" and sign or 0, axis == "Z" and sign or 0))
end
local function under(p, anc)
	while p do if p == anc then return true end p = D[p].parent end
	return false
end
local function allowed(p, params)
	if not params then return true end
	local hit = false
	for _, f in params.FilterDescendantsInstances do if under(p, f) then hit = true break end end
	return hit == (params.FilterType == EnumShim.RaycastFilterType.Include)
end
local function raycast(o, dir, params)
	E.stats.rays = (E.stats.rays or 0) + 1
	local bestT, best, normal = math.huge, nil, nil
	local seen = {}
	local len = V3.new(dir.X, 0, dir.Z).Magnitude
	local function cell(x, z)
		for ox = -1, 1, 2 do for oz = -1, 1, 2 do
			local k = ((x + ox) // CELL) * 4096 + (z + oz) // CELL
			if not seen[k] then
				seen[k] = true
				for _, p in grid[k] or {} do
					local d = D[p]
					if not d.destroyed and d.inGame and p.CanQuery and (not (params and params.RespectCanCollide) or p.CanCollide) then
						local t, n = rayBox(cframeOf(p), p.Size, o, dir)
						if t and t < bestT and allowed(p, params) then bestT, best, normal = t, p, n end
					end
				end
			end
		end end
	end
	for i = 0, math.ceil(len / 8) do
		local t = len == 0 and 0 or math.min(1, i * 8 / len)
		cell(o.X + dir.X * t, o.Z + dir.Z * t)
	end
	for m in E.tagged.Combatant or {} do
		local r = m:FindFirstChild("HumanoidRootPart")
		if r then
			local t, n = rayBox(cframeOf(r), V3.new(3, 5, 3), o, dir)
			if t and t < bestT and allowed(r, params) then bestT, best, normal = t, r, n end
		end
	end
	if allowed(E.terrain, params) then
		local n = math.clamp(math.ceil(dir.Magnitude / 2), 1, 400)
		local above = o.Y >= E.ground(o.X, o.Z)
		if above then
			for i = 1, n do
				local t = i / n
				if t > bestT then break end
				local q = o + dir * t
				if q.Y < E.ground(q.X, q.Z) then
					local a, b = (i - 1) / n, t
					for _ = 1, 8 do
						local mid = (a + b) / 2
						local mq = o + dir * mid
						if mq.Y < E.ground(mq.X, mq.Z) then b = mid else a = mid end
					end
					bestT, best, normal = b, E.terrain, V3.yAxis
					break
				end
			end
		end
	end
	if not best then return nil end
	return { Instance = best, Position = o + dir * bestT, Normal = normal or V3.yAxis, Distance = dir.Magnitude * bestT,
		Material = best == E.terrain and EnumShim.Material.Snow or best.Material }
end
E.raycast = raycast

------------------------------------------------------------------ methods
M.Instance = {}
local I = M.Instance
function I.IsA(_, d, c) return isA(d.cls, c) end
function I.GetChildren(_, d) return table.clone(d.children) end
function I.GetDescendants(p) local o = {} each(p, function(c) table.insert(o, c) end) return o end
function I.GetFullName(p) return fullName(p) end
function I.GetDebugId(p) return tostring(p) end
function I.FindFirstChild(p, d, n, rec)
	assert(type(n) == "string", "FindFirstChild needs a string")
	for _, c in d.children do if D[c].name == n then return c end end
	if rec then for _, c in d.children do local r = I.FindFirstChild(c, D[c], n, true) if r then return r end end end
	return nil
end
function I.FindFirstChildOfClass(_, d, n) for _, c in d.children do if D[c].cls == n then return c end end return nil end
function I.FindFirstChildWhichIsA(_, d, n, rec)
	for _, c in d.children do if isA(D[c].cls, n) then return c end end
	if rec then for _, c in d.children do local r = I.FindFirstChildWhichIsA(c, D[c], n, true) if r then return r end end end
	return nil
end
function I.FindFirstAncestor(_, d, n) local a = d.parent while a do if D[a].name == n then return a end a = D[a].parent end return nil end
function I.FindFirstAncestorOfClass(_, d, n) local a = d.parent while a do if D[a].cls == n then return a end a = D[a].parent end return nil end
function I.FindFirstAncestorWhichIsA(_, d, n) local a = d.parent while a do if isA(D[a].cls, n) then return a end a = D[a].parent end return nil end
function I.IsDescendantOf(_, d, a) return d.parent ~= nil and under(d.parent, a) end
function I.IsAncestorOf(p, _, c) return D[c].parent ~= nil and under(D[c].parent, p) end
function I.WaitForChild(p, d, n, timeout)
	local c = I.FindFirstChild(p, d, n)
	if c then return c end
	d.waiters = d.waiters or {}
	local th = coroutine.running()
	sideOf[th] = sideOf[th] or E.side
	local w = { name = n, th = th }
	table.insert(d.waiters, w)
	if timeout then
		task.delay(timeout, function()
			local i = table.find(d.waiters, w)
			if i then table.remove(d.waiters, i) resume(th, nil) end
		end)
	else
		task.delay(5, function() if table.find(d.waiters, w) then table.insert(E.warnings, `infinite yield: {fullName(p)}:WaitForChild("{n}")`) end end)
	end
	return coroutine.yield()
end
function I.SetAttribute(p, d, k, v)
	local t = typeof(v)
	assert(v == nil or t == "string" or t == "number" or t == "boolean" or t == "Vector3" or t == "Color3" or t == "CFrame" or t == "Vector2" or t == "UDim2" or t == "NumberRange" or t == "EnumItem", `attribute {k}: bad type {t}`)
	if v ~= v then error(`attribute {k}: NaN`, 2) end
	if d.attrs[k] == v then return end
	d.attrs[k] = v
	local s = d.signals["\1" .. k]
	if s then s.fire() end
	if d.signals.AttributeChanged then d.signals.AttributeChanged.fire(k) end
end
function I.GetAttribute(_, d, k) return d.attrs[k] end
function I.GetAttributes(_, d) return table.clone(d.attrs) end
function I.GetAttributeChangedSignal(_, d, k) d.signals["\1" .. k] = d.signals["\1" .. k] or newSignal() return d.signals["\1" .. k].sig end
function I.GetPropertyChangedSignal(_, d, k)
	assert(k == "Parent" or k == "Name" or members(d.cls)[k], `{k} is not a property of {d.cls}`)
	d.signals["\0" .. k] = d.signals["\0" .. k] or newSignal()
	return d.signals["\0" .. k].sig
end
function I.AddTag(p, d, t)
	if d.tags[t] then return end
	d.tags[t] = true
	if d.inGame then
		E.tagged[t] = E.tagged[t] or {}
		E.tagged[t][p] = true
		if tagSignals["+" .. t] then tagSignals["+" .. t].fire(p) end
	end
end
function I.RemoveTag(p, d, t)
	if not d.tags[t] then return end
	d.tags[t] = nil
	if E.tagged[t] then E.tagged[t][p] = nil end
	if tagSignals["-" .. t] then tagSignals["-" .. t].fire(p) end
end
function I.HasTag(_, d, t) return d.tags[t] == true end
function I.GetTags(_, d) local o = {} for t in d.tags do table.insert(o, t) end return o end
function I.Destroy(p, d)
	if d.destroyed then return end
	if d.signals.Destroying then d.signals.Destroying.fire() end
	setParent(p, d, nil)
	d.destroyed = true
	for _, c in table.clone(d.children) do I.Destroy(c, D[c]) end
	table.insert(deferred, { thread(function() for _, s in d.signals do s.clear() end end), table.pack() })
end
function I.ClearAllChildren(_, d) for _, c in table.clone(d.children) do I.Destroy(c, D[c]) end end
function I.Clone(p, d0)
	local map = {}
	local function copy(q)
		local d = D[q]
		if isA(d.cls, "BasePart") then cframeOf(q) end
		local n = wrapNew(d.cls, d.name)
		local nd = D[n]
		nd.native = d.native
		for k, v in d.props do nd.props[k] = v end
		nd.attrs = table.clone(d.attrs)
		nd.tags = table.clone(d.tags)
		nd.rel, nd.followOf = d.rel, d.follow
		map[q] = n
		for _, c in d.children do
			local cn = copy(c)
			D[cn].parent = n
			table.insert(nd.children, cn)
		end
		return n
	end
	-- resolve Refs before copying
	local function touch(q)
		local d = D[q]
		for k, info in members(d.cls) do if info[1] == "P" and info[2] == "C" and k ~= "Parent" and d.native then readProp(q, d, k, info) end end
	end
	touch(p) each(p, touch)
	local n = copy(p)
	for old, new in map do
		local nd = D[new]
		for k, v in nd.props do if map[v] then nd.props[k] = map[v] end end
		if nd.followOf then nd.follow = map[nd.followOf] or nil if not nd.follow then nd.rel = nil end nd.followOf = nil end
	end
	return n
end
M.Model = {}
local function mainPart(p)
	local r = I.FindFirstChild(p, D[p], "HumanoidRootPart") or p.PrimaryPart
	if r then return r end
	return I.FindFirstChildWhichIsA(p, D[p], "BasePart", true)
end
function M.Model.GetPivot(p) local r = mainPart(p) return r and cframeOf(r) or CFr.new() end
function M.Model.PivotTo(p, _, cf)
	assert(typeof(cf) == "CFrame", "PivotTo needs a CFrame")
	local r = mainPart(p)
	if not r then return end
	local delta = cf * cframeOf(r):Inverse()
	local move = {}
	each(p, function(c) if isA(D[c].cls, "BasePart") then local x = cframeOf(c) if not D[c].follow then table.insert(move, { c, x }) end end end)
	for _, m in move do D[m[1]].props.CFrame = delta * m[2] end
end
function M.Model.GetExtentsSize() return V3.new(4, 6, 3) end
function M.Model.GetBoundingBox(p) return M.Model.GetPivot(p), V3.new(4, 6, 3) end
function M.Model.MoveTo(p, d, v) M.Model.PivotTo(p, d, CFr.new(v)) end
function M.Model.GetScale() return 1 end
function M.Model.ScaleTo() end
M.PVInstance = { GetPivot = function(p) return cframeOf(p) end, PivotTo = function(p, d, cf) SET.CFrame(p, d, cf) end }
M.BasePart = {
	SetNetworkOwner = function(p, d, o) assert(d.inGame, "SetNetworkOwner: part not in Workspace") assert(not p.Anchored, "SetNetworkOwner on anchored part") d.owner = o end,
	SetNetworkOwnershipAuto = function() end, GetNetworkOwner = function(_, d) return d.owner end, CanSetNetworkOwnership = function() return true end,
	GetMass = function() return 10 end, ApplyImpulse = function() end, GetConnectedParts = function() return {} end, GetTouchingParts = function() return {} end,
	GetJoints = function() return {} end, ApplyAngularImpulse = function() end,
}
M.Attachment = { _world = function(p, d) local par = d.parent return (par and isA(D[par].cls, "BasePart") and cframeOf(par) or CFr.new()) * p.CFrame end }
local C0 = GET.CFrame
M.Humanoid = {
	Move = function(_, d, v) assert(v == v, "Move NaN") d.move = v d.goal = nil end,
	MoveTo = function(_, d, v) assert(v == v, "MoveTo NaN") d.goal = v d.move = nil end,
	ChangeState = function(_, d, s) d.state = s end, SetStateEnabled = function() end, GetState = function(_, d) return d.state or EnumShim.HumanoidStateType.Running end, GetStateEnabled = function() return true end,
	TakeDamage = function(p, _, n) p.Health -= n end, UnequipTools = function() end, BuildRigFromAttachments = function() end,
}
M.Animator = { GetPlayingAnimationTracks = function() return {} end }
M.Player = {
	GetMouse = function() error("use UserInputService") end, LoadCharacter = function() error("LoadCharacter must not be used") end, LoadCharacterAsync = function() error("no default characters") end,
	Kick = function(_, _, m) table.insert(E.prints, "KICK " .. tostring(m)) end, IsFriendsWith = function() return false end, DistanceFromCharacter = function() return 0 end,
	GetNetworkPing = function() return 0.05 end, ClearCharacterAppearance = function() end,
}
M.Players = {
	GetPlayers = function() return E.player and D[E.player].inGame and { E.player } or {} end, GetPlayerByUserId = function(_, _, id) return E.player and E.player.UserId == id and E.player or nil end,
	GetPlayerFromCharacter = function(_, _, c) return E.player and c ~= nil and E.player.Character == c and E.player or nil end,
}
local function cleanArgs(v, depth)
	local t = typeof(v)
	if t == "function" or t == "thread" then return nil end
	if type(v) == "table" then
		assert(depth < 20, "cyclic table in remote")
		local numeric, other, o = false, false, {}
		for k, x in v do
			if type(k) == "number" then numeric = true else other = true end
			o[k] = cleanArgs(x, depth + 1)
		end
		assert(not (numeric and other), "mixed table sent through a remote")
		return o
	end
	return v
end
local function pack(...)
	local a = table.pack(...)
	for i = 1, a.n do a[i] = cleanArgs(a[i], 0) end
	return a
end
E.remoteLog = {}
M.RemoteEvent = {
	FireServer = function(p, d, ...) assert(E.side == "client", "FireServer from server") local a = pack(...) table.insert(E.remoteLog, { E.clock, "C>S", d.name, a }) task.delay(0.03, function() signal(d, "OnServerEvent").fire(E.player, table.unpack(a, 1, a.n)) end) end,
	FireClient = function(p, d, pl, ...) assert(E.side == "server" and pl == E.player, "FireClient: bad player or side") local a = pack(...) table.insert(E.remoteLog, { E.clock, "S>C", d.name, a }) d.queue = d.queue or {} task.delay(0.03, function() if #signal(d, "OnClientEvent").conns == 0 then table.insert(d.queue, a) else signal(d, "OnClientEvent").fire(table.unpack(a, 1, a.n)) end end) end,
	FireAllClients = function(p, d, ...) if E.player then M.RemoteEvent.FireClient(p, d, E.player, ...) end end,
}
M.UnreliableRemoteEvent = M.RemoteEvent
M.RemoteFunction = {
	InvokeServer = function(_, d, ...)
		assert(E.side == "client")
		local a = pack(...)
		table.insert(E.remoteLog, { E.clock, "INV", d.name, a })
		task.wait(0.03)
		local th, out = coroutine.running(), nil
		local f
		for _ = 1, 100 do f = d.props.OnServerInvoke if f then break end task.wait(0.1) end
		assert(f, d.name .. " has no OnServerInvoke")
		local w = coroutine.create(function()
			out = table.pack(pcall(f, E.player, table.unpack(a, 1, a.n)))
			if not out[1] then report("server", `{d.name}: {out[2]}`) end
			if coroutine.status(th) == "suspended" then resume(th) end
		end)
		sideOf[w] = "server"
		resume(w)
		if not out then coroutine.yield() end
		if not out[1] then error(out[2], 2) end
		return table.unpack(pack(table.unpack(out, 2, out.n)), 1, out.n - 1)
	end,
}
M.BindableEvent = { Fire = function(_, d, ...) signal(d, "Event").fire(...) end }
M.BindableFunction = { Invoke = function(_, d, ...) return d.props.OnInvoke(...) end }
M.RunService = {
	IsServer = function() return E.side == "server" end, IsClient = function() return E.side == "client" end, IsStudio = function() return E.studio ~= false end, IsRunning = function() return true end, IsRunMode = function() return false end,
	BindToRenderStep = function(_, d, n, prio, f) d.binds = d.binds or {} d.binds[n] = { type(prio) == "number" and prio or prio.Value, f } end,
	UnbindFromRenderStep = function(_, d, n) if d.binds then d.binds[n] = nil end end,
}
M.CollectionService = {
	GetTagged = function(_, _, t) local o = {} for p in E.tagged[t] or {} do table.insert(o, p) end return o end,
	HasTag = function(_, _, p, t) return D[p].tags[t] == true end, AddTag = function(_, _, p, t) I.AddTag(p, D[p], t) end, RemoveTag = function(_, _, p, t) I.RemoveTag(p, D[p], t) end, GetTags = function(_, _, p) return I.GetTags(p, D[p]) end,
	GetInstanceAddedSignal = function(_, _, t) tagSignals["+" .. t] = tagSignals["+" .. t] or newSignal() return tagSignals["+" .. t].sig end,
	GetInstanceRemovedSignal = function(_, _, t) tagSignals["-" .. t] = tagSignals["-" .. t] or newSignal() return tagSignals["-" .. t].sig end,
}
local function lerp(a, b, t)
	if type(a) == "number" then return a + (b - a) * t end
	if t >= 1 then return b end
	local ok, v = pcall(function() return a:Lerp(b, t) end)
	return ok and v or a
end
M.TweenService = {
	Create = function(_, _, inst, info, goals)
		assert(D[inst] and typeof(info) == "TweenInfo", "TweenService:Create: bad arguments")
		for k, v in goals do
			local mi = members(D[inst].cls)[k]
			assert(mi and mi[1] == "P" and mi[4] == 1, `cannot tween {D[inst].cls}.{k}`)
			checkValue(D[inst], k, mi, v)
		end
		local t = wrapNew("Tween", "Tween")
		D[t].tween = { inst = inst, info = info, goals = goals }
		return t
	end,
	GetValue = function(_, _, a) return a end,
}
E.tweens = {}
M.TweenBase = {
	Play = function(p, d) local t = d.tween t.t0 = E.clock + t.info.DelayTime t.from = {} for k in t.goals do t.from[k] = t.inst[k] end E.tweens[p] = t end,
	Cancel = function(p, d) if E.tweens[p] then E.tweens[p] = nil signal(d, "Completed").fire(EnumShim.PlaybackState.Cancelled) end end, Pause = function(p) E.tweens[p] = nil end,
}
local function stepTweens()
	for p, t in table.clone(E.tweens) do
		local dead = D[t.inst].destroyed
		local a = t.info.Time <= 0 and 1 or math.clamp((E.clock - t.t0) / t.info.Time, 0, 1)
		if not dead then for k, g in t.goals do t.inst[k] = lerp(t.from[k], g, a) end end
		if a >= 1 or dead then
			if t.info.RepeatCount ~= 0 and not dead then t.t0 = E.clock else
				E.tweens[p] = nil
				signal(D[p], "Completed").fire(EnumShim.PlaybackState.Completed)
			end
		end
	end
end
M.WorldRoot = {
	Raycast = function(_, _, o, d, params) assert(typeof(o) == "Vector3" and typeof(d) == "Vector3") return raycast(o, d, params) end,
	Spherecast = function(_, _, o, _r, d, params) return raycast(o, d, params) end,
	Blockcast = function(_, _, cf, _s, d, params) return raycast(cf.Position, d, params) end, Shapecast = function(_, _, p, d, params) return raycast(cframeOf(p).Position, d, params) end,
	GetPartBoundsInRadius = function(_, _, c, r, params) local o = {} for m in E.tagged.Combatant or {} do local q = m:FindFirstChild("HumanoidRootPart") if q and (cframeOf(q).Position - c).Magnitude < r and allowed(q, params) then table.insert(o, q) end end return o end,
	GetPartBoundsInBox = function(p, d, cf, s, params) return M.WorldRoot.GetPartBoundsInRadius(p, d, cf.Position, s.Magnitude / 2, params) end,
	GetPartsInPart = function() return {} end, BulkMoveTo = function(_, _, ps, cfs) for i, p in ps do SET.CFrame(p, D[p], cfs[i]) end end,
}
M.Workspace = { GetServerTimeNow = function() return 1.7e9 + E.clock end, GetRealPhysicsFPS = function() return 60 end, GetNumAwakeParts = function() return 0 end }
M.Terrain = {
	WriteVoxels = function(_, _, region, res, mats, occ)
		assert(res == 4, "resolution must be 4")
		local s = region.Size / 4
		assert(#mats == s.X and #mats[1] == s.Y and #mats[1][1] == s.Z, `WriteVoxels size mismatch {#mats}x{#mats[1]}x{#mats[1][1]} vs {s}`)
		assert(#occ == #mats and #occ[1] == #mats[1] and #occ[1][1] == #mats[1][1], "occupancy size mismatch")
		for x = 1, #mats do for y = 1, #mats[1] do for z = 1, #mats[1][1] do
			local o = occ[x][y][z]
			if typeof(mats[x][y][z]) ~= "EnumItem" or type(o) ~= "number" or o < 0 or o > 1 then error("bad voxel") end
		end end end
		E.stats.voxels = (E.stats.voxels or 0) + s.X * s.Y * s.Z
	end,
	WriteVoxelChannels = function(_, _, region, res, ch) assert(res == 4 and type(ch) == "table") local s = region.Size / 4 E.stats.voxels = (E.stats.voxels or 0) + s.X * s.Y * s.Z end,
	FillBlock = function() end, FillRegion = function() end, FillBall = function() end, FillCylinder = function() end, FillWedge = function() end, Clear = function() end, SetMaterialColor = function(_, _, m, c) assert(typeof(m) == "EnumItem" and typeof(c) == "Color3") end, GetMaterialColor = function() return rbx.Color3.new() end,
	WorldToCell = function(_, _, v) return v / 4 end, CellCenterToWorld = function(_, _, x, y, z) return V3.new(x, y, z) * 4 end,
}
function E.toView(v)
	local l = E.camera.CFrame:PointToObjectSpace(v)
	local h = math.tan(math.rad(E.camera.FieldOfView / 2))
	local z = math.max(1e-3, -l.Z)
	return V3.new((l.X / z / h / (16 / 9) + 1) * 960, (1 - l.Y / z / h) * 540, -l.Z), l.Z < 0 and math.abs(l.X / z / h) < 16 / 9 and math.abs(l.Y / z / h) < 1
end
M.Camera = {
	WorldToViewportPoint = function(_, _, v) return E.toView(v) end, WorldToScreenPoint = function(_, _, v) return E.toView(v) end,
	ViewportPointToRay = function() return rbx.Ray.new(E.camera.CFrame.Position, E.camera.CFrame.LookVector) end, ScreenPointToRay = function() return rbx.Ray.new(E.camera.CFrame.Position, E.camera.CFrame.LookVector) end,
	GetPartsObscuringTarget = function() return {} end,
}
E.keys = {}
M.UserInputService = {
	GetMouseDelta = function() return E.mouseDelta or V2.zero end, GetMouseLocation = function() return V2.new(960, 540) end, IsKeyDown = function(_, _, k) return E.keys[k] == true end,
	IsMouseButtonPressed = function(_, _, k) return E.keys[k] == true end, GetGamepadState = function() return {} end, GetConnectedGamepads = function() return {} end, IsGamepadButtonDown = function() return false end,
	GetKeysPressed = function() return {} end, GetLastInputType = function() return EnumShim.UserInputType.Keyboard end, GetGamepadConnected = function() return false end, GetNavigationGamepads = function() return {} end,
	GetFocusedTextBox = function() return nil end, GetStringForKeyCode = function(_, _, k) return k.Name end, GetImageForKeyCode = function() return "" end, SetNavigationGamepad = function() end, GetMouseButtonsPressed = function() return {} end, GetSupportedGamepadKeyCodes = function() return {} end, GamepadSupports = function() return true end,
}
M.ContextActionService = {
	BindAction = function(_, d, n, f, _t, ...) d.acts = d.acts or {} d.acts[n] = { f = f, keys = { ... }, prio = 2000, side = E.side } end,
	BindActionAtPriority = function(_, d, n, f, _t, prio, ...) d.acts = d.acts or {} d.acts[n] = { f = f, keys = { ... }, prio = prio, side = E.side } end,
	UnbindAction = function(_, d, n) if d.acts then d.acts[n] = nil end end, UnbindAllActions = function(_, d) d.acts = {} end,
}
M.StarterGui = { SetCore = function() end, SetCoreGuiEnabled = function() end, GetCoreGuiEnabled = function() return false end, GetCore = function() return nil end }
M.GuiService = { GetGuiInset = function() return V2.new(0, 36), V2.zero end, IsTenFootInterface = function() return false end, Select = function() end, GetEmotesMenuOpen = function() return false end }
M.HttpService = { JSONEncode = function(_, _, t) return serde.encode("json", t) end, JSONDecode = function(_, _, s) return serde.decode("json", s) end, GenerateGUID = function() return "00000000-0000-0000-0000-000000000000" end }
M.TextService = { GetTextSize = function(_, _, t, s) return V2.new(#t * s * 0.5, s) end, GetTextBoundsAsync = function(_, _, p) return V2.new(#p.Text * p.Size * 0.5, p.Size) end }
M.ContentProvider = { PreloadAsync = function() task.wait(0.1) end }
M.Debris = { AddItem = function(_, _, i, t) task.delay(t or 10, function() I.Destroy(i, D[i]) end) end }
M.SoundService = { PlayLocalSound = function() end, SetListener = function() end, GetListener = function() return EnumShim.ListenerType.Camera end }
M.Sound = {
	Play = function(p, d) d.playing = p.Looped and math.huge or E.clock + 1 if not p.Looped then task.delay(1, function() if not d.destroyed then signal(d, "Ended").fire(p.SoundId) end end) end E.stats.sounds = (E.stats.sounds or 0) + 1 end,
	Stop = function(_, d) d.playing = 0 end, Pause = function(_, d) d.playing = 0 end, Resume = function(_, d) d.playing = math.huge end,
}
M.AudioTextToSpeech = {
	LoadAsync = function(p) task.wait(0.3) assert(#p.Text <= 300, "text too long") if E.ttsFails then return EnumShim.AssetFetchStatus.Failure end D[p].props.IsLoaded = true return EnumShim.AssetFetchStatus.Success end,
	Play = function(p, d) d.playing = E.clock + 2 E.stats.voices = (E.stats.voices or 0) + 1 task.delay(2, function() if not d.destroyed then signal(d, "Ended").fire() end end) end, Pause = function(_, d) d.playing = 0 end, Unload = function() end,
	GetConnectedWires = function() return {} end,
}
M.ParticleEmitter = { Emit = function(_, _, n) assert(type(n) == "number") E.stats.particles = (E.stats.particles or 0) + n end, Clear = function() end, FastForward = function() end }
M.Trail = { Clear = function() end }
M.Beam = { SetTextureOffset = function() end }
M.ScrollingFrame = {}
M.GuiObject = { TweenPosition = function() end }
M.GuiBase2d = {}
M.Path2D = { SetControlPoints = function() end, GetControlPoints = function() return {} end, InsertControlPoint = function() end, UpdateControlPoint = function() end }
M.PathfindingService = { CreatePath = function() return wrapNew("Path", "Path") end }
M.Path = {
	ComputeAsync = function(_, d, a, b) task.wait(0.03) d.pts = { a, a:Lerp(b, 0.5), b } d.props.Status = EnumShim.PathStatus.Success end,
	GetWaypoints = function(_, d) local o = {} for _, p in d.pts or {} do table.insert(o, { Position = p, Action = EnumShim.PathWaypointAction.Walk, Label = "" }) end return o end,
	CheckOcclusionAsync = function() return -1 end,
}
M.PhysicsService = { RegisterCollisionGroup = function() end, CollisionGroupSetCollidable = function() end, IsCollisionGroupRegistered = function() return false end, CollisionGroupsAreCollidable = function() return true end, GetRegisteredCollisionGroups = function() return {} end }
M.TeleportService = { TeleportAsync = function() end, ReserveServer = function() return "" end }
M.HapticService = { SetMotor = function() end, IsVibrationSupported = function() return false end, IsMotorSupported = function() return false end }
M.Lighting = { GetSunDirection = function() return V3.new(0.3, 0.3, 0.9).Unit end, GetMinutesAfterMidnight = function() return 600 end, SetMinutesAfterMidnight = function() end }
M.LogService = {}
-- Editable meshes and images: enough to run the real builder and check the shapes it hands over.
local function fakeContent(object) local p = newproxy(true) TYPES[p] = "Content" getmetatable(p).__index = { Object = object } return p end
E.noMeshes = false
M.AssetService = {
	CreateEditableMesh = function() if E.noMeshes then error("EditableMesh is not enabled for this experience", 0) end local p = wrapNew("EditableMesh") D[p].counts = {} D[p].faces = {} return p end,
	CreateEditableImage = function(_, _, o) if E.noMeshes then error("EditableImage is not enabled", 0) end assert(typeof(o.Size) == "Vector2" and o.Size.X <= 1024) local p = wrapNew("EditableImage") D[p].size = o.Size return p end,
	CreateDataModelContentAsync = function(_, _, c) assert(typeof(c) == "Content") task.wait() return EnumShim.CreateContentResult.Success, c end,
	CreateSurfaceAppearanceAsync = function(_, _, maps) for k, v in maps do assert(table.find({ "ColorMap", "NormalMap", "RoughnessMap", "MetalnessMap" }, k) and typeof(v) == "Content") end task.wait() return wrapNew("SurfaceAppearance") end,
	CreateMeshPartAsync = function(_, _, c)
		task.wait()
		assert(typeof(c) == "Content")
		local d = D[c.Object]
		assert(#d.faces > 0 and d.counts.Vertex <= 60000 and #d.faces <= 20000, "mesh over the limits")
		E.stats.meshes, E.stats.triangles = (E.stats.meshes or 0) + 1, (E.stats.triangles or 0) + #d.faces
		return wrapNew("MeshPart")
	end,
}
M.EditableMesh = {
	Destroy = function(_, d) d.destroyed = true end,
	BatchAdd = function(_, d, kind, a, b)
		local n = kind.Name
		local base = d.counts[n] or 0
		local want = ({ Vertex = "Vector3", Normal = "Vector3", UV = "Vector2", Color = "Color3", Face = "table" })[n]
		local ids = table.create(#a)
		for i, v in a do
			if typeof(v) ~= want then error(`BatchAdd {n}: expected {want}, got {typeof(v)}`) end
			if n == "Face" then for c = 1, 3 do assert(v[c] >= 1 and v[c] <= d.counts.Vertex, "face uses an unknown vertex") end table.insert(d.faces, v)
			elseif n ~= "Color" and v ~= v then error("NaN in mesh") end
			ids[i] = base + i
		end
		assert(b == nil or #b == #a)
		d.counts[n] = base + #a
		return ids
	end,
	BatchSetFaceAttributes = function(_, d, faces, ids) assert(#faces == #ids and #faces == #d.faces) end,
	RemoveUnused = function() return {} end,
}
M.EditableImage = { Destroy = function(_, d) d.destroyed = true end, WritePixelsBuffer = function(_, d, _p, size, b) assert(size == d.size and buffer.len(b) == size.X * size.Y * 4, "wrong pixel count") end }
M.MaterialService = { GetMaterialVariant = function() return nil end }
M.DataModel = { BindToClose = function(_, _, f) E.onClose = E.onClose or {} table.insert(E.onClose, f) end, IsLoaded = function() return true end }
local function store(name)
	local s = E.stores[name] or {}
	E.stores[name] = s
	local function gate() task.wait(0.05) if E.storeMode == "down" then error("DataStore: 502 service unavailable", 0) end end
	local ds = wrapNew("GlobalDataStore", name)
	D[ds].store = s
	D[ds].gate = gate
	return ds
end
local function jsonable(v)
	if type(v) == "table" then for k, x in v do assert(type(k) == "string" or type(k) == "number") jsonable(x) end else assert(v == nil or type(v) == "string" or type(v) == "number" or type(v) == "boolean", `cannot store {typeof(v)}`) assert(v == v, "NaN in DataStore") end
end
local function deep(v) if type(v) ~= "table" then return v end local o = {} for k, x in v do o[k] = deep(x) end return o end
E.saves = 0
M.GlobalDataStore = {
	GetAsync = function(_, d, k) d.gate() return deep(d.store[k]) end,
	SetAsync = function(_, d, k, v) d.gate() jsonable(v) d.store[k] = deep(v) E.saves += 1 end,
	UpdateAsync = function(_, d, k, f) d.gate() local v = f(deep(d.store[k]), nil) if v ~= nil then jsonable(v) d.store[k] = deep(v) E.saves += 1 end return deep(d.store[k]) end,
	RemoveAsync = function(_, d, k) d.gate() d.store[k] = nil end,
}
M.DataStoreService = { GetDataStore = function(_, _, n) if E.storeMode == "none" then error("You must publish this place to the web to access DataStore.", 0) end return store(n) end, GetRequestBudgetForRequestType = function() return 100 end }

------------------------------------------------------------------ data model
local game, services = nil, {}
function M.DataModel.GetService(_, _, n)
	if E.side == "client" and (n == "ServerStorage" or n == "ServerScriptService") then
		E.fakeEmpty = E.fakeEmpty or {}
		E.fakeEmpty[n] = E.fakeEmpty[n] or wrapNew(n, n)
		return E.fakeEmpty[n]
	end
	local s = services[n]
	if not s then
		assert(API[n], `'{n}' is not a valid Service name`)
		s = wrapNew(n, n)
		services[n] = s
		setParent(s, D[s], game)
	end
	return s
end
M.ServiceProvider = { GetService = M.DataModel.GetService, FindService = M.DataModel.GetService }

function E.load(path, ground)
	E.ground = ground or E.ground
	local native = rbx.deserializePlace(fs.readFile(path))
	local n = 0
	game = wrapNew("DataModel", "Game")
	D[game].inGame = true
	E.game = game
	local all = {}
	local function adopt(nat, parent)
		n += 1
		local p = wrapNew(nat.ClassName, nat.Name)
		local d = D[p]
		d.native = nat
		for k, v in nat:GetAttributes() do d.attrs[k] = v end
		for _, t in nat:GetTags() do d.tags[t] = true end
		nat:SetAttribute("__id", n)
		byNativeId[n] = p
		d.parent = parent
		d.inGame = true
		table.insert(D[parent].children, p)
		for t in d.tags do E.tagged[t] = E.tagged[t] or {} E.tagged[t][p] = true end
		for _, c in nat:GetChildren() do adopt(c, p) end
		return p
	end
	for _, s in native:GetChildren() do services[s.ClassName] = adopt(s, game) end
	E.count = n
	local ws = services.Workspace
	E.workspace = ws
	E.terrain = I.FindFirstChildOfClass(ws, D[ws], "Terrain") or wrapNew("Terrain", "Terrain")
	setParent(E.terrain, D[E.terrain], ws)
	E.camera = wrapNew("Camera", "Camera")
	setParent(E.camera, D[E.camera], ws)
	each(ws, function(p)
		if isA(D[p].cls, "BasePart") and p ~= E.terrain then
			if (p.CanCollide or p.CanQuery) and p.Anchored then gridAdd(p) end
		end
	end)
	return game
end

------------------------------------------------------------------ environments
local function plain(proto, typename)
	return function(...)
		local o = proto(...)
		local p = newproxy(true)
		local mt = getmetatable(p)
		mt.__type = typename TYPES[p] = typename
		mt.__index = function(_, k) if o[k] == nil and k ~= "X" then error(`{k} is not a member of {typename}`, 2) end return o[k] end
		mt.__newindex = function(_, k, v) if o[k] == nil then error(`{k} is not a member of {typename}`, 2) end o[k] = v end
		return p
	end
end
local rayProto = plain(function() return { FilterDescendantsInstances = {}, FilterType = EnumShim.RaycastFilterType.Exclude, IgnoreWater = false, RespectCanCollide = false, CollisionGroup = "Default", BruteForceAllSlow = false,
	AddToFilter = function(self, x) local l = table.clone(self.FilterDescendantsInstances) for _, i in type(x) == "table" and x or { x } do table.insert(l, i) end self.FilterDescendantsInstances = l end } end, "RaycastParams")
local modules = { server = {}, client = {} }
local function newRandom(seed)
	local s = math.floor(seed or 12345) % 2147483647
	if s == 0 then s = 7 end
	local function nxt() s = s * 16807 % 2147483647 return s / 2147483647 end
	local r = {}
	function r.NextNumber(_, a, b) if a then return a + (b - a) * nxt() end return nxt() end
	function r.NextInteger(_, a, b) assert(a <= b, "invalid interval") return a + math.floor(nxt() * (b - a + 1)) end
	function r.NextUnitVector() return V3.new(nxt() - 0.5, nxt() - 0.5, nxt() - 0.5).Unit end
	function r.Shuffle(_, t) for i = #t, 2, -1 do local j = r:NextInteger(1, i) t[i], t[j] = t[j], t[i] end end
	function r.Clone() return newRandom(s) end
	return r
end
local envFor
local function run(scriptInst, side)
	local src = scriptInst.Source
	local fn = luau.load(src, { debugName = fullName(scriptInst), environment = envFor(scriptInst, side), injectGlobals = true })
	return fn
end
local function require_(side, m)
	assert(typeof(m) == "Instance" and D[m] and D[m].cls == "ModuleScript", `require: expected ModuleScript, got {tostring(m)}`)
	local c = modules[side][m]
	if c then
		if c.loading then
			while c.loading do task.wait() if E.clock > c.t + 20 then error("cyclic require " .. fullName(m)) end end
		end
		if c.err then error("Requested module experienced an error while loading", 2) end
		return c.v
	end
	c = { loading = true, t = E.clock }
	modules[side][m] = c
	local ok, res = xpcall(run(m, side), function(e) return tostring(e) .. "\n" .. debug.traceback() end)
	c.loading = nil
	if not ok then
		c.err = true
		report(side, `module {fullName(m)}: {res}`)
		error("Requested module experienced an error while loading: " .. fullName(m), 2)
	end
	assert(res ~= nil, "Module code did not return exactly one value: " .. fullName(m))
	c.v = res
	return res
end
E.require = require_

local TweenInfoNew = function(t, style, dir, rep, rev, delay)
	local o = { Time = t or 1, EasingStyle = style or EnumShim.EasingStyle.Quad, EasingDirection = dir or EnumShim.EasingDirection.Out, RepeatCount = rep or 0, Reverses = rev or false, DelayTime = delay or 0 }
	local p = newproxy(true)
	local mt = getmetatable(p)
	mt.__type = "TweenInfo" TYPES[p] = "TweenInfo"
	mt.__index = o
	return p
end
local function say(list, side) return function(...) local a = table.pack(...) for i = 1, a.n do a[i] = tostring(a[i]) end local s = `[{side}] {table.concat(a, " ")}` table.insert(list, s) if not E.quiet then print(s) end end end
function envFor(scriptInst, side)
	local env = {
		typeof = typeof,
		game = game, Game = game, workspace = services.Workspace, script = scriptInst, task = task,
		wait = function() error("use task.wait") end, spawn = function() error("use task.spawn") end, delay = function() error("use task.delay") end,
		print = say(E.prints, side), warn = say(E.warnings, side),
		time = function() return E.clock end, tick = function() return 1.7e9 + E.clock end, elapsedTime = function() return E.clock end,
		os = { clock = function() return E.clock end, time = function(t) return t and os.time(t) or math.floor(1.7e9 + E.clock) end, date = os.date, difftime = os.difftime },
		require = function(m) return require_(side, m) end,
		Instance = { new = function(c, parent)
			assert(API[c] and API[c][2] == 1, `Unable to create an Instance of type "{c}"`)
			local p = wrapNew(c)
			pcall(function() D[p].native = rbx.Instance.new(c) end)
			if parent then setParent(p, D[p], parent) end
			return p
		end, fromExisting = function(p) return I.Clone(p, D[p]) end },
		TweenInfo = { new = TweenInfoNew },
		RaycastParams = { new = rayProto }, OverlapParams = { new = plain(function() return { FilterDescendantsInstances = {}, FilterType = EnumShim.RaycastFilterType.Exclude, MaxParts = 0, RespectCanCollide = false, CollisionGroup = "Default", Tolerance = 0 } end, "OverlapParams") },
		Random = { new = newRandom },
		DateTime = { now = function() return { UnixTimestamp = 1.7e9 + E.clock, UnixTimestampMillis = (1.7e9 + E.clock) * 1000 } end },
		Path2DControlPoint = { new = function(a, b, c) return { Position = a, LeftTangent = b, RightTangent = c } end },
		RotationCurveKey = nil, shared = {}, _G = {},
	}
	for _, k in { "Vector3", "Vector2", "CFrame", "Color3", "UDim2", "UDim", "Enum", "ColorSequence", "ColorSequenceKeypoint", "NumberSequence", "NumberSequenceKeypoint", "NumberRange", "Rect", "Region3", "Ray", "BrickColor", "Font", "PhysicalProperties", "Content", "Vector3int16", "Region3int16", "Vector2int16", "Faces", "Axes" } do env[k] = rbx[k] end
	env.Enum = EnumShim
	env.Content = { fromObject = fakeContent, fromUri = function(u) return u end, none = nil }
	return env
end

function E.runScripts(root, cls, side)
	local list = {}
	each(root, function(p) if D[p].cls == cls and p.Enabled ~= false then table.insert(list, p) end end)
	for _, s in list do
		local prev = E.side
		E.side = side
		task.spawn(run(s, side))
		E.side = prev
	end
	return #list
end

function E.join(userId)
	local players = game:GetService("Players")
	local p = wrapNew("Player", "Tester")
	D[p].props.UserId = userId or 1001
	D[p].props.DisplayName = "Tester"
	E.player = p
	for _, n in { "PlayerGui", "PlayerScripts", "Backpack" } do local c = wrapNew(n, n) setParent(c, D[c], p) end
	setParent(p, D[p], players)
	E.fire(players, "PlayerAdded", p)
	local sps = services.StarterPlayer:FindFirstChild("StarterPlayerScripts")
	for _, c in sps:GetChildren() do c:Clone().Parent = p.PlayerScripts end
	E.runScripts(p.PlayerScripts, "LocalScript", "client")
	return p
end
function E.leave()
	local players = game:GetService("Players")
	E.fire(players, "PlayerRemoving", E.player)
	E.run(1)
	if E.player.Character then E.player.Character:Destroy() end
	setParent(E.player, D[E.player], nil)
	-- the leaving client's world is gone
	modules.client = {}
	E.player = nil
end
function E.close() for _, f in E.onClose or {} do task.spawn(f) end E.run(5) end

-- Turns the server into a new one, keeping the DataStores.
local function humanoids()
	local out = {}
	for m in E.tagged.Combatant or {} do
		local h, r = I.FindFirstChildOfClass(m, D[m], "Humanoid"), I.FindFirstChild(m, D[m], "HumanoidRootPart")
		if h and r and not r.Anchored then table.insert(out, { h, r, m }) end
	end
	return out
end
E.wall = nil -- optional (from, to) -> Vector3, for walls
local function physics(dt)
	for _, hr in humanoids() do
		local h, r, m = hr[1], hr[2], hr[3]
		local hd, rd = D[h], D[r]
		local pos = cframeOf(r).Position
		local dir = V3.zero
		if hd.goal then
			local g = V3.new(hd.goal.X - pos.X, 0, hd.goal.Z - pos.Z)
			if g.Magnitude < 1 then hd.goal = nil signal(hd, "MoveToFinished").fire(true) else dir = g.Unit end
		elseif hd.move and hd.move.Magnitude > 0.01 then
			dir = V3.new(hd.move.X, 0, hd.move.Z)
			if dir.Magnitude > 1 then dir = dir.Unit end
		end
		hd.props.MoveDirection = dir
		local v = dir * h.WalkSpeed
		local face = nil
		each(r, function(c)
			local cd = D[c]
			if cd.cls == "LinearVelocity" and c.Enabled then
				v = c.VelocityConstraintMode == EnumShim.VelocityConstraintMode.Plane and c.PrimaryTangentAxis * c.PlaneVelocity.X + c.SecondaryTangentAxis * c.PlaneVelocity.Y or c.VectorVelocity
			elseif cd.cls == "AlignOrientation" and c.Enabled then face = c.CFrame end
		end)
		local set = rd.props.AssemblyLinearVelocity
		if set and rd.lastV ~= set then v = V3.new(set.X, 0, set.Z) end
		v = V3.new(v.X, 0, v.Z)
		assert(v == v, "velocity NaN on " .. m.Name)
		local np = pos + v * dt
		local hit = v.Magnitude > 0.1 and E.gate and E.gate(pos, np)
		if hit then np = pos v = V3.zero end
		local g = E.ground(np.X, np.Z)
		local want = g + h.HipHeight + r.Size.Y / 2
		local y = math.abs(want - pos.Y) < 3 and want or (pos.Y > want and math.max(want, pos.Y - 60 * dt) or want)
		np = V3.new(np.X, y, np.Z)
		local rot = cframeOf(r).Rotation
		if face then rot = face.Rotation elseif h.AutoRotate and dir.Magnitude > 0.1 then rot = CFr.lookAlong(V3.zero, dir) end
		rd.props.CFrame = rot + np
		rd.follow = false
		rd.props.AssemblyLinearVelocity = v
		rd.lastV = v
	end
end
E.steps = 0
function E.step(dt)
	dt = dt or 1 / 60
	E.clock += dt
	E.steps += 1
	local rs = services.RunService or game:GetService("RunService")
	local rd = D[rs]
	if rd.binds and E.player then
		local l = {}
		for _, b in rd.binds do table.insert(l, b) end
		table.sort(l, function(a, b) return a[1] < b[1] end)
		for _, b in l do local th = coroutine.create(b[2]) sideOf[th] = "client" resume(th, dt) end
	end
	signal(rd, "RenderStepped").fire(dt)
	signal(rd, "PreRender").fire(dt)
	signal(rd, "PreAnimation").fire(dt)
	signal(rd, "Stepped").fire(E.clock, dt)
	signal(rd, "PreSimulation").fire(dt)
	flush()
	physics(dt)
	stepTweens()
	wake()
	signal(rd, "PostSimulation").fire(dt)
	signal(rd, "Heartbeat").fire(dt)
	flush()
	-- remotes that arrived before the client listened
	local rem = services.ReplicatedStorage:FindFirstChild("SaltgraveRemotes")
	if rem then
		for _, r in D[rem].children do
			local q = D[r]
			if q.queue and #q.queue > 0 and #signal(q, "OnClientEvent").conns > 0 then
				for _, a in q.queue do signal(q, "OnClientEvent").fire(table.unpack(a, 1, a.n)) end
				q.queue = {}
			end
		end
	end
end
function E.run(seconds, each_)
	local stop = E.clock + seconds
	while E.clock < stop do
		E.step()
		if each_ and each_() then return true end
	end
	return false
end

local function inputObject(t, key, pos, delta)
	return { UserInputType = t, KeyCode = key or EnumShim.KeyCode.Unknown, Position = pos or V3.zero, Delta = delta or V3.zero, UserInputState = EnumShim.UserInputState.Begin, GetPropertyChangedSignal = function() return newSignal().sig end, Changed = newSignal().sig, IsModifierKeyDown = function() return false end }
end
function E.input(name, down)
	local isMouse = name:sub(1, 5) == "Mouse"
	local item = isMouse and EnumShim.UserInputType[name] or EnumShim.KeyCode[name]
	E.keys[item] = down or nil
	local io = inputObject(isMouse and item or EnumShim.UserInputType.Keyboard, isMouse and EnumShim.KeyCode.Unknown or item)
	io.UserInputState = down and EnumShim.UserInputState.Begin or EnumShim.UserInputState.End
	local cas = D[game:GetService("ContextActionService")]
	for n, a in table.clone(cas.acts or {}) do
		if table.find(a.keys, item) then
			local th = coroutine.create(a.f)
			sideOf[th] = "client"
			resume(th, n, io.UserInputState, io)
		end
	end
	local uis = game:GetService("UserInputService")
	E.fire(uis, down and "InputBegan" or "InputEnded", io, false)
end
function E.tap(name, hold) E.input(name, true) E.run(hold or 0.05) E.input(name, false) end

return E
