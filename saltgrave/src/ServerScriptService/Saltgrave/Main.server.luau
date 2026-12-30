--!strict
-- Wires the server together and nothing else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
Players.CharacterAutoLoads = false

local Net = require(ReplicatedStorage.Saltgrave.Net)
local BossAI = require(script.Parent.BossAI)
local Combat = require(script.Parent.Combat)
local EnemyAI = require(script.Parent.EnemyAI)
local Session = require(script.Parent.Session)
local TerrainLoader = require(script.Parent.World.TerrainLoader)

Net.event("Ready").OnServerEvent:Connect(function(player: Player)
	Session.ready(player)
end)
Net.event("Action").OnServerEvent:Connect(Session.action)
Net.event("SceneDone").OnServerEvent:Connect(Session.sceneDone)
Net.event("Interact").OnServerEvent:Connect(Session.interact)
Net.event("LeaveFire").OnServerEvent:Connect(function(player: Player)
	Session.leaveFire(player)
end)
Net.event("ToMenu").OnServerEvent:Connect(function(player: Player)
	Session.toMenu(player)
end)
Net.event("SaveSetting").OnServerEvent:Connect(Session.setSetting)

Net.fn("Begin").OnServerInvoke = Session.begin
Net.fn("RaiseStat").OnServerInvoke = Session.raiseStat
Net.fn("UpgradeWeapon").OnServerInvoke = Session.upgradeWeapon
Net.fn("EquipWeapon").OnServerInvoke = Session.equipWeapon
Net.fn("Travel").OnServerInvoke = Session.travel

-- Separate connections: a fault in one does not stop the others.
RunService.Heartbeat:Connect(EnemyAI.update)
RunService.Heartbeat:Connect(BossAI.update)
RunService.Heartbeat:Connect(Combat.step)
RunService.Heartbeat:Connect(function()
	Session.update()
end)

Players.PlayerAdded:Connect(Session.join)
Players.PlayerRemoving:Connect(Session.leave)
for _, player in Players:GetPlayers() do
	task.spawn(Session.join, player)
end
game:BindToClose(function()
	Session.closeAll(27)
end)

-- The menu may open meanwhile. Nobody is spawned before the ground is there.
local ok, err = pcall(TerrainLoader.load)
if not ok then
	warn(`[Saltgrave] terrain failed to load: {err}`)
end
Session.setReady()
