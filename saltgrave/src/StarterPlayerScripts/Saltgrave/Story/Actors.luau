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

local function place(cue: Scenes.ActorCue): Model?
	local rigs = ReplicatedStorage:FindFirstChild("ActorRigs")
	local source = rigs and rigs:FindFirstChild(cue.rig)
	local marker = Actors.marker(cue.marker)
	if not source or not source:IsA("Model") or not marker then
		return nil
	end
	local model = source:Clone()
	model.Name = "Actor_" .. cue.rig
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
	model:PivotTo(marker.CFrame * CFrame.new(0, lift, 0) * root.CFrame:ToObjectSpace(model:GetPivot()))
	model:SetAttribute("ActorPose", cue.pose)
	model:SetAttribute("OarSide", marker:GetAttribute("OarSide"))
	model.Parent = Workspace
	CollectionService:AddTag(model, "Actor")
	return model
end

-- The living originals an actor replaces: the player for Ylva, the boss for Hallvard.
local function doubles(rig: string): { Model }
	local out: { Model } = {}
	local character = Players.LocalPlayer.Character
	if rig == "Ylva" and character then
		table.insert(out, character)
	elseif rig == "Hallvard" then
		for _, m in CollectionService:GetTagged("Combatant") do
			if m:IsA("Model") and m:GetAttribute("Rig") == rig then
				table.insert(out, m)
			end
		end
	end
	return out
end

function Actors.cast(cues: { Scenes.ActorCue }): Troupe
	local models: { Model } = {}
	local hidden: { BasePart } = {}
	local glows: { ParticleEmitter | Light | Trail } = {}
	for _, cue in cues do
		local model = place(cue)
		if model then
			table.insert(models, model)
			for _, double in doubles(cue.rig) do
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
