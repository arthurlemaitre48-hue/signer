--!strict
-- Lays the sculpted meshes over the part-built weapons, shield and shore props. Client only: nothing here replicates.
-- A host is a part tagged `Hero`: `HeroMesh` id, `HeroScale`, `HeroOffset` (mesh origin in the host's space),
-- `HeroMirror`, `HeroTint`. Its detail parts carry `HeroHides` = the same id. If anything fails the parts stay as they are.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local HeroForge = require(script.Parent.HeroForge)

local HeroMeshes = {}

local TICK = 0.1
local LEAVE = 1.35 -- how much further than the reach before a mesh is taken off again
local SMALL = 0.3 -- pieces below this many studs throw no shadow

type Hidden = { part: BasePart, transparency: number, shadow: boolean }
type Host = {
	part: BasePart,
	id: string,
	key: string,
	body: Model?, -- the fighter it belongs to
	pieces: { BasePart },
	hidden: { Hidden },
	worn: boolean,
	modifier: number,
}

local hosts: { [BasePart]: Host } = {}
local templates: { [string]: { HeroForge.Piece } | false } = {}
local started = false
local stopped = false

local function complain()
	if not stopped then
		stopped = true
		warn(`[Saltgrave] sculpted meshes are off for whatever is not built yet, the part models stay: {HeroForge.reason}`)
	end
end

local function vector(value: unknown, default: Vector3): Vector3
	return if typeof(value) == "Vector3" then value else default
end

-- The outermost model with a Humanoid, so a weapon in a hand counts as part of its owner.
local function bodyOf(part: BasePart): Model?
	local found: Model? = nil
	local at: Instance? = part.Parent
	while at and at ~= Workspace do
		if at:IsA("Model") and at:FindFirstChildOfClass("Humanoid") then
			found = at
		end
		at = at.Parent
	end
	return found
end

local function hide(host: Host, part: BasePart)
	table.insert(host.hidden, { part = part, transparency = part.Transparency, shadow = part.CastShadow })
	part.Transparency = 1
	part.CastShadow = false
end

local function undress(host: Host)
	host.worn = false
	for _, piece in host.pieces do
		piece:Destroy()
	end
	table.clear(host.pieces)
	for _, h in host.hidden do
		h.part.Transparency = h.transparency
		h.part.CastShadow = h.shadow
	end
	table.clear(host.hidden)
end

local function dress(host: Host, pieces: { HeroForge.Piece })
	local part = host.part
	local parent = part.Parent
	if host.worn or not parent then
		return
	end
	host.worn = true
	host.modifier = part.LocalTransparencyModifier
	local scale = vector(part:GetAttribute("HeroScale"), Vector3.one)
	local offset = vector(part:GetAttribute("HeroOffset"), Vector3.zero)
	local tint = part:GetAttribute("HeroTint")
	for _, piece in pieces do
		local copy = piece.part:Clone()
		local at = CFrame.new(offset + piece.center * scale)
		copy.Size = piece.size * scale
		copy.CFrame = part.CFrame * at
		copy.CastShadow = copy.Size.Magnitude > SMALL
		copy.LocalTransparencyModifier = host.modifier
		if typeof(tint) == "Vector3" then
			local c = Color3.new(piece.tint.R * tint.X, piece.tint.G * tint.Y, piece.tint.B * tint.Z)
			copy.Color = c
			local surface = copy:FindFirstChildOfClass("SurfaceAppearance")
			if surface then
				surface.Color = c
			end
		end
		if part.Anchored then
			copy.Anchored = true
		else
			copy.Anchored = false
			local weld = Instance.new("Weld")
			weld.Name = "HeroWeld"
			weld.Part0, weld.Part1, weld.C0 = part, copy, at
			weld.Parent = copy
		end
		copy.Parent = part
		table.insert(host.pieces, copy)
	end
	-- Left and right limbs share an id, so the limb has to match too.
	local limb = part:GetAttribute("Limb") or part.Name
	hide(host, part)
	for _, d in parent:GetDescendants() do
		if d ~= part and d:IsA("BasePart") and d:GetAttribute("HeroHides") == host.id then
			local of = d:GetAttribute("Limb")
			if of == nil or of == limb then
				hide(host, d)
			end
		end
	end
end

local function forget(part: BasePart)
	local host = hosts[part]
	if host then
		hosts[part] = nil
		undress(host)
	end
end

local function meet(inst: Instance)
	local id = inst:GetAttribute("HeroMesh")
	if not inst:IsA("BasePart") or type(id) ~= "string" or hosts[inst] or not HeroForge.knows(id) then
		return
	end
	hosts[inst] = {
		part = inst,
		id = id,
		key = if inst:GetAttribute("HeroMirror") then `{id}|left` else id,
		body = nil,
		pieces = {},
		hidden = {},
		worn = false,
		modifier = 0,
	}
end

-- What should be worn now, and which mesh to build next.
local function survey(reach: number, propReach: number, crowd: number): string?
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local eye = camera.CFrame.Position
	local away: { [Host]: number } = {}
	local bodies: { [Model]: number } = {}
	for part, host in hosts do
		if not part:IsDescendantOf(Workspace) then
			if host.worn then
				undress(host)
			end
			continue
		end
		local d = (part.Position - eye).Magnitude
		away[host] = d
		local body = bodyOf(part)
		host.body = body
		if body then
			bodies[body] = math.min(bodies[body] or math.huge, d)
		end
	end
	local order: { Model } = {}
	for body in bodies do
		table.insert(order, body)
	end
	table.sort(order, function(a, b)
		return bodies[a] < bodies[b]
	end)
	local chosen: { [Model]: boolean } = {}
	for i, body in order do
		chosen[body] = i <= crowd
	end
	local wanted: string? = nil
	local nearest = math.huge
	for host, own in away do
		local body = host.body
		local d = if body then bodies[body] else own
		local limit = if body then reach else propReach
		if host.worn then
			limit *= LEAVE
		end
		if d > limit or (body and not chosen[body]) then
			if host.worn then
				undress(host)
			end
		elseif not host.worn then
			local ready = templates[host.key]
			if ready then
				dress(host, ready)
			elseif ready == nil and d < nearest then
				wanted, nearest = host.key, d
			end
		end
	end
	return wanted
end

-- Scenes fade and hide whole models through LocalTransparencyModifier; pieces do what their host does.
local function follow()
	for part, host in hosts do
		if host.worn and part.LocalTransparencyModifier ~= host.modifier then
			host.modifier = part.LocalTransparencyModifier
			for _, piece in host.pieces do
				piece.LocalTransparencyModifier = host.modifier
			end
		end
	end
end

function HeroMeshes.start()
	if started or not HeroForge.ready() then
		return
	end
	started = true
	local phone = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	local reach, propReach, crowd = 120, 170, 9
	if phone then
		reach, propReach, crowd = 60, 70, 3
	end
	CollectionService:GetInstanceAddedSignal("Hero"):Connect(meet)
	CollectionService:GetInstanceRemovedSignal("Hero"):Connect(function(inst)
		if inst:IsA("BasePart") then
			forget(inst)
		end
	end)
	for _, inst in CollectionService:GetTagged("Hero") do
		meet(inst)
	end
	RunService.PreRender:Connect(follow)
	-- One mesh at a time, nearest first.
	local building = false
	while true do
		local wanted = survey(reach, propReach, crowd)
		if wanted and not building and not stopped then
			building = true
			task.spawn(function()
				local id = string.split(wanted, "|")[1]
				local pieces = HeroForge.build(id, id ~= wanted)
				templates[wanted] = pieces or false
				if not pieces then
					complain()
				end
				building = false
			end)
		end
		task.wait(TICK)
	end
end

return HeroMeshes
