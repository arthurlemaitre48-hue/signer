--!strict
-- Scene actors: copies that exist only on this client, and the hiding of the bodies they stand in for.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Scenes = require(ReplicatedStorage.Saltgrave.Content.Scenes)

export type Troupe = {
	models: { Model },
	update: () -> (), -- every frame: keeps the originals hidden
	destroy: () -> (),
}

local Actors = {}

function Actors.marker(name: string): BasePart?
	local world = Workspace:FindFirstChild("World")
	local markers = world and world:FindFirstChild("Markers")
	local m = markers and markers:FindFirstChild(name, true)
	return if m and m:IsA("BasePart") then m else nil
end

-- A copy of a rig with its feet at `at`. The caller destroys it.
function Actors.stand(rig: string, at: CFrame, pose: string): Model?
	local rigs = ReplicatedStorage:FindFirstChild("ActorRigs")
	local source = rigs and rigs:FindFirstChild(rig)
	if not source or not source:IsA("Model") then
		return nil
	end
	local model = source:Clone()
	model.Name = "Actor_" .. rig
	CollectionService:RemoveTag(model, "Combatant")
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d == root
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
		end
	end
	if humanoid then
		humanoid.EvaluateStateMachine = false
	end
	model.PrimaryPart = root
	-- The marker lies on the ground, the root hangs above it.
	local lift = root.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 0)
	model:PivotTo(at * CFrame.new(0, lift, 0) * root.CFrame:ToObjectSpace(model:GetPivot()))
	model:SetAttribute("ActorPose", pose)
	model.Parent = Workspace
	CollectionService:AddTag(model, "Actor")
	return model
end

local function place(cue: Scenes.ActorCue): Model?
	local marker = Actors.marker(cue.marker)
	if not marker then
		return nil
	end
	local at, step = marker.CFrame, cue.step
	if step then
		at = at * CFrame.new(step[1], step[2], step[3]) * CFrame.Angles(0, math.rad(step[4]), 0)
	end
	local model = Actors.stand(cue.rig, at, cue.pose)
	if model then
		model:SetAttribute("OarSide", marker:GetAttribute("OarSide"))
	end
	return model
end

-- The living originals an actor replaces: the player for Ylva, the boss for his own copy.
local function doubles(rig: string): { Model }
	local out: { Model } = {}
	local character = Players.LocalPlayer.Character
	if rig == "Ylva" and character then
		table.insert(out, character)
	elseif rig == "Hallvard" or rig == "Canvas" then
		for _, m in CollectionService:GetTagged("Combatant") do
			if m:IsA("Model") and m:GetAttribute("Rig") == rig then
				table.insert(out, m)
			end
		end
	end
	return out
end

export type Standing = { rig: string, at: CFrame, pose: string }

-- `also` are people whose place is worked out and not marked.
function Actors.cast(cues: { Scenes.ActorCue }, also: { Standing }?): Troupe
	local models: { Model } = {}
	local hidden: { BasePart } = {}
	local glows: { ParticleEmitter | Light | Trail } = {}
	local function add(rig: string, model: Model?)
		if model then
			table.insert(models, model)
			for _, double in doubles(rig) do
				for _, d in double:GetDescendants() do
					if d:IsA("BasePart") then
						table.insert(hidden, d)
					elseif (d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Trail")) and d.Enabled then
						d.Enabled = false
						table.insert(glows, d)
					end
				end
			end
		end
	end
	for _, cue in cues do
		add(cue.rig, place(cue))
	end
	for _, one in also or {} do
		add(one.rig, Actors.stand(one.rig, one.at, one.pose))
	end
	local function hide(amount: number)
		for _, part in hidden do
			part.LocalTransparencyModifier = amount
		end
	end
	return {
		models = models,
		update = function()
			hide(1)
		end,
		destroy = function()
			hide(0)
			for _, g in glows do
				g.Enabled = true
			end
			for _, m in models do
				m:Destroy()
			end
			table.clear(models)
		end,
	}
end

return Actors
