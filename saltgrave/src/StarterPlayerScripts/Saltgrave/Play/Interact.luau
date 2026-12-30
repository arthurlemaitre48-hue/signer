--!strict
-- What a hand can reach: a fire, the toll she dropped, the boat, and people who would talk.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Saltgrave.Net)
local Strings = require(ReplicatedStorage.Saltgrave.Content.Strings)
local Talks = require(ReplicatedStorage.Saltgrave.Content.Talks)
local Types = require(ReplicatedStorage.Saltgrave.Types)
local Ports = require(script.Parent.Ports)

local Interact = {}

type Spot = { id: string, text: string }

local FIRE_REACH, TOLL_REACH, FERRY_REACH, TALK_REACH = 9, 7, 12, 8
local flags: { [string]: boolean } = {}
local active = false
local spot: Spot? = nil
local shown: string? = nil
local nextLook = 0
local usedAt = 0

Net.event("Profile").OnClientEvent:Connect(function(view: Types.ProfileView)
	flags = if view.character then view.character.flags else {}
end)

-- The interface draws "[E]" as a key cap. A thumb needs no key.
local function keyCap(): string
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return ""
	elseif string.find(last.Name, "^Gamepad") then
		return "[A] "
	end
	return "[E] "
end

local function show(words: string?)
	local text = if words then keyCap() .. words else nil
	if text ~= shown then
		shown = text
		Ports.setPrompt(text)
	end
end

local function place(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Model") then
		return inst:GetPivot().Position
	elseif inst:IsA("Attachment") then
		return inst.WorldPosition
	end
	return nil
end

local function nearest(tag: string, from: Vector3, reach: number): Instance?
	local pick: Instance? = nil
	local best = reach
	for _, inst in CollectionService:GetTagged(tag) do
		local at = place(inst)
		local owner = inst:GetAttribute("Owner")
		local mine = owner == nil or owner == Players.LocalPlayer.UserId
		if at and mine and inst:IsDescendantOf(workspace) then
			local d = (at - from).Magnitude
			if d < best then
				pick, best = inst, d
			end
		end
	end
	return pick
end

local function markerNear(name: string, from: Vector3, reach: number): boolean
	local world = workspace:FindFirstChild("World")
	local markers = world and world:FindFirstChild("Markers")
	local part = markers and markers:FindFirstChild(name)
	return part ~= nil and part:IsA("BasePart") and (part.Position - from).Magnitude < reach
end

-- Asked of the world each time, so a change of chapter needs no word here.
local function person(from: Vector3): Spot?
	if workspace:GetAttribute("Chapter") ~= 2 then
		return nil
	end
	for _, name in Talks.Names do
		if markerNear("Talk_" .. name, from, TALK_REACH) then
			local again = flags[string.lower(name)] == true
			local text = if again then string.gsub(Strings.Prompts.Again, "{value}", name) else Strings.Prompts[name]
			return { id = "talk_" .. name, text = text }
		end
	end
	return nil
end

local function find(from: Vector3): Spot?
	local toll = nearest("DroppedToll", from, TOLL_REACH)
	if toll then
		local id = toll:GetAttribute("InteractId")
		return { id = if typeof(id) == "string" then id else "toll", text = "Take back your toll" }
	end
	local fire = nearest("Shorefire", from, FIRE_REACH)
	local id = fire and fire:GetAttribute("FireId")
	if fire and typeof(id) == "string" then
		local title = fire:GetAttribute("Title")
		local name = if typeof(title) == "string" then title else id
		name = string.gsub(name, "^The ", "the ")
		if not string.match(name, "^the ") then
			name = "the " .. name
		end
		return { id = id, text = `Rest at {name}` }
	end
	local talker = person(from)
	if talker then
		return talker
	end
	if flags.hallvard and flags.ending and markerNear("Ferry", from, FERRY_REACH) then
		return { id = "ferry", text = if workspace:GetAttribute("Chapter") == 2 then Strings.Prompts.FerryBack else Strings.Prompts.FerryOut }
	end
	return nil
end

function Interact.setActive(on: boolean)
	active = on
	if not on then
		spot = nil
		show(nil)
	end
end

function Interact.update(me: Model)
	local now = os.clock()
	if not active or now < nextLook then
		return
	end
	nextLook = now + 0.12
	local part = me.PrimaryPart
	local state = me:GetAttribute("State")
	spot = if part and (state == "Idle" or state == "Block") then find(part.Position) else nil
	show(if spot then spot.text else nil)
end

function Interact.use()
	local now = os.clock()
	if active and spot and now - usedAt > 0.4 then
		usedAt = now
		Net.event("Interact"):FireServer(spot.id)
	end
end

return Interact
