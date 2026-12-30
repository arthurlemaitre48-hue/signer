--!strict
-- Says the name of a hall's grounds when she walks onto them, and only then.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Strings = require(ReplicatedStorage.Saltgrave.Content.Strings)
local UiRoot = require(script.Parent.Parent.Ui.UiRoot)
local Actors = require(script.Parent.Actors)

local Places = {}

local ENTER, LEAVE = 62, 88 -- studs from the hearth or from the one who lives there
local AGAIN = 90 -- seconds before the same name is shown again
local LIVES: { [string]: string } = { AudsFarm = "Aud", Kaldvik = "Asgrim", Hollowness = "Thyra", Ternholt = "Orm" }

local function middles(): { [string]: { Vector3 } }
	local out: { [string]: { Vector3 } } = {}
	local world = Workspace:FindFirstChild("World")
	local fires = world and world:FindFirstChild("Fires")
	for id in Strings.Places do
		local at: { Vector3 } = {}
		local fire = fires and fires:FindFirstChild(id)
		if fire and fire:IsA("PVInstance") then
			table.insert(at, fire:GetPivot().Position)
		end
		local marker = Actors.marker("Talk_" .. LIVES[id])
		if marker then
			table.insert(at, marker.Position)
		end
		out[id] = at
	end
	return out
end

function Places.start(isFree: () -> boolean)
	local inside = ""
	local shownAt: { [string]: number } = {}
	Workspace:GetAttributeChangedSignal("Chapter"):Connect(function()
		inside = ""
		table.clear(shownAt)
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local body = Players.LocalPlayer.Character
			if not body or Workspace:GetAttribute("Chapter") ~= 2 or not isFree() then
				continue
			end
			local here = body:GetPivot().Position
			local nearest, best = "", math.huge
			for id, points in middles() do
				for _, p in points do
					local d = Vector3.new(p.X - here.X, 0, p.Z - here.Z).Magnitude
					if d < best then
						nearest, best = id, d
					end
				end
			end
			if best < ENTER and nearest ~= inside then
				inside = nearest
				local now = os.clock()
				if now - (shownAt[nearest] or -AGAIN) >= AGAIN then
					shownAt[nearest] = now
					UiRoot.placeName(Strings.Places[nearest].title, Strings.Places[nearest].line)
				end
			elseif best > LEAVE then
				inside = ""
			end
		end
	end)
end

return Places
