--!strict
-- Builds bodies from ServerStorage.Rigs and hands them to Combat.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Config = require(ReplicatedStorage.Saltgrave.Config)
local Types = require(ReplicatedStorage.Saltgrave.Types)
local Bosses = require(script.Parent.Bosses)
local Combat = require(script.Parent.Combat)
local WorldMap = require(script.Parent.WorldMap)

local Spawner = {}

local function template(folderName: string, name: string): Model
	local folder = ServerStorage:FindFirstChild(folderName)
	local model = if folder then folder:FindFirstChild(name) else nil
	assert(model and model:IsA("Model"), `ServerStorage.{folderName}.{name} is missing`)
	return model
end

local function body(rig: string, name: string, at: CFrame): (Model, BasePart, Humanoid)
	local model = template("Rigs", rig):Clone()
	model.Name = name
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	assert(root and root:IsA("BasePart") and humanoid, `rig {rig} has no root or humanoid`)
	model.PrimaryPart = root
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
		end
	end
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.MaxHealth = 100
	humanoid.Health = 100
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false)
	humanoid.HealthChanged:Connect(function(health: number)
		if health < humanoid.MaxHealth then
			humanoid.Health = humanoid.MaxHealth
		end
	end)
	model:SetAttribute("Rig", rig)
	local clearance = humanoid.HipHeight + root.Size.Y / 2
	model:PivotTo(WorldMap.standing(at, clearance) * root.CFrame:ToObjectSpace(model:GetPivot()))
	return model, root, humanoid
end

local function findAttachment(part: Instance, name: string): CFrame
	local a = part:FindFirstChild(name)
	return if a and a:IsA("Attachment") then a.CFrame else CFrame.new()
end

-- Replaces whatever weapon the hand holds.
function Spawner.giveWeapon(model: Model, weaponId: string)
	local hand = model:FindFirstChild("RightHand")
	if not hand or not hand:IsA("BasePart") then
		return
	end
	local oldGrip = hand:FindFirstChild("WeaponGrip")
	if oldGrip then
		oldGrip:Destroy()
	end
	local old = model:FindFirstChild("Weapon")
	if old then
		old:Destroy()
	end
	local weapon = template("Weapons", Config.Weapons[weaponId].model):Clone()
	weapon.Name = "Weapon"
	local handle = weapon:FindFirstChild("Handle", true)
	assert(handle and handle:IsA("BasePart"), `weapon {weaponId} has no Handle`)
	for _, d in weapon:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = false
			d.Massless = true
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	local grip = findAttachment(hand, "Grip")
	local held = findAttachment(handle, "Grip")
	-- Pivot by the handle, whatever the model's own pivot is.
	weapon:PivotTo(hand.CFrame * grip * held:Inverse() * handle.CFrame:ToObjectSpace(weapon:GetPivot()))
	local joint = Instance.new("Motor6D")
	joint.Name = "WeaponGrip"
	joint.Part0 = hand
	joint.Part1 = handle
	joint.C0 = grip
	joint.C1 = held
	joint.Parent = hand
	weapon.Parent = model
	model:SetAttribute("Weapon", weaponId)
end

function Spawner.player(player: Player, c: Types.Character, at: CFrame, killed: (cause: string) -> ()): Combat.Fighter
	local model, root, humanoid = body("Ylva", player.Name, at)
	Spawner.giveWeapon(model, c.weapon)
	humanoid.WalkSpeed = Config.WalkSpeed
	local fighter = Combat.add({
		model = model, root = root, humanoid = humanoid, player = player,
		team = "Living", kind = "Player", title = c.name, boss = false,
		hp = 1, stamina = 1, poise = 1, power = 1, killed = killed,
	})
	Combat.applyStats(fighter, c)
	Combat.restore(fighter)
	model.Parent = workspace
	player.Character = model
	CollectionService:AddTag(model, "Combatant")
	pcall(function()
		root:SetNetworkOwner(player)
	end)
	return fighter
end

-- hall: whose colours a guard wears.
function Spawner.enemy(kind: string, at: CFrame, killed: (cause: string) -> (), hall: string?): Combat.Fighter
	local e = Config.Enemies[kind]
	assert(e, `no enemy called {kind}`)
	local model, root, humanoid = body(e.rig, kind, at)
	humanoid.WalkSpeed = 0
	humanoid.AutoRotate = false
	local fighter = Combat.add({
		model = model, root = root, humanoid = humanoid, player = nil,
		team = "Dead", kind = kind, title = e.title, boss = Bosses.List[kind] ~= nil,
		hp = e.health, stamina = if kind == "Shieldman" then 70 else 0, poise = e.poise, power = e.power,
		killed = killed, yields = e.yields,
	})
	model:SetAttribute("Enemy", kind)
	if hall then
		model:SetAttribute("Hall", hall)
	end
	model.Parent = workspace
	CollectionService:AddTag(model, "Combatant")
	-- The server moves the dead, always.
	root:SetNetworkOwner(nil)
	return fighter
end

function Spawner.despawn(fighter: Combat.Fighter)
	local player = fighter.player
	Combat.remove(fighter)
	if player and player.Character == fighter.model then
		player.Character = nil
	end
	fighter.model:Destroy()
end

-- Leaves the body where it fell, out of everyone's way.
function Spawner.layDown(fighter: Combat.Fighter)
	fighter.humanoid:Move(Vector3.zero)
	fighter.root.Anchored = true
	for _, d in fighter.model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
		end
	end
end

-- Kneels where they are until the next rest. Nobody trips over them.
Spawner.kneel = Spawner.layDown

-- Moves a body and stops it.
function Spawner.place(fighter: Combat.Fighter, at: CFrame)
	local clearance = fighter.humanoid.HipHeight + fighter.root.Size.Y / 2
	fighter.root.AssemblyLinearVelocity = Vector3.zero
	fighter.root.CFrame = WorldMap.standing(at, clearance)
end

return Spawner
