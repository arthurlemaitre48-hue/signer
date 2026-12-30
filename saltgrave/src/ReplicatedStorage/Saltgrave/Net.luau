--!strict
-- The only place remotes are named. The server creates them, the client waits.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EVENTS = {
	-- client -> server
	"Ready", -- () every client module is listening; the server repeats what may have been missed
	"Action", -- (kind: ActionKind, direction: Vector3?, seq: number)
	"SceneDone", -- (sceneId: string)
	"Interact", -- (targetId: string) a fire, the dropped toll, or a story spot
	"LeaveFire", -- ()
	"ToMenu", -- () save and return to the menu
	"SaveSetting", -- (key: string, value: number)
	"TalkDone", -- (talkId: string, choiceId: string?) the talk was read to its end
	-- server -> client
	"PlayTalk", -- (talkId: string)
	"Profile", -- (view: Types.ProfileView)
	"Phase", -- (phase: "Menu"|"Play"|"Dead"|"Fire", data: {[string]: any})
	"PlayScene", -- (sceneId: string)
	"Hit", -- (info: Types.HitInfo)
	"Boss", -- (model: Model?, title: string) nil when the fight ends
	"Toast", -- (textKey: string, value: string?)
	"Reject", -- (seq: number) the server refused an action
}
local FUNCTIONS = {
	"Begin", -- (mode: Types.Mode) -> (ok: boolean, reason: string?)
	"RaiseStat", -- (stat: Types.StatName) -> boolean
	"UpgradeWeapon", -- (weapon: string) -> boolean
	"EquipWeapon", -- (weapon: string) -> boolean
	"Travel", -- (fireId: string) -> boolean
}

local folder: Instance
if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild("SaltgraveRemotes") or Instance.new("Folder")
	folder.Name = "SaltgraveRemotes"
	for _, name in EVENTS do
		if not folder:FindFirstChild(name) then
			local e = Instance.new("RemoteEvent")
			e.Name = name
			e.Parent = folder
		end
	end
	for _, name in FUNCTIONS do
		if not folder:FindFirstChild(name) then
			local f = Instance.new("RemoteFunction")
			f.Name = name
			f.Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
else
	folder = ReplicatedStorage:WaitForChild("SaltgraveRemotes")
end

export type ActionKind = "Light" | "Heavy" | "Dodge" | "BlockOn" | "BlockOff" | "Parry" | "Drink" | "RunOn" | "RunOff"

local Net = {}

function Net.event(name: string): RemoteEvent
	return folder:WaitForChild(name) :: RemoteEvent
end

function Net.fn(name: string): RemoteFunction
	return folder:WaitForChild(name) :: RemoteFunction
end

return Net
