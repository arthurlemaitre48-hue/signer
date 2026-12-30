--!strict
-- Things a hand can reach: a fire, the toll she dropped.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Saltgrave.Net)
local Ports = require(script.Parent.Ports)

local Interact = {}

type Spot = { id: string, text: string }

local FIRE_REACH, TOLL_REACH = 9, 7
local active = false
local spot: Spot? = nil
local shown: string? = nil
local nextLook = 0
local usedAt = 0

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
