--!strict
-- The jarls and Aud, at their work whenever the outer shore lies open. Copies on this client only.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Talks = require(ReplicatedStorage.Saltgrave.Content.Talks)
local Actors = require(script.Parent.Actors)

local Folk = {}

local CHAPTER = 2
local standing: { [string]: Model } = {}
local turn = 0
local indoors = false

local function clear()
	for name, model in standing do
		model:Destroy()
		standing[name] = nil
	end
end

local function put(name: string): Model?
	local marker = Actors.marker("Talk_" .. name)
	local model = if marker then Actors.stand(name, marker.CFrame, "Listen") else nil
	if not model then
		return nil
	end
	model:SetAttribute("Speaking", false)
	-- Clones pass through everything. Somebody one can walk through is nobody.
	local body = Instance.new("Part")
	body.Name = "Standing"
	body.Anchored, body.CanCollide, body.CanQuery, body.CanTouch, body.CastShadow = true, true, false, false, false
	body.Transparency = 1
	body.Size = Vector3.new(2, 5, 1.8)
	body.CFrame = model:GetPivot()
	body.Parent = model
	standing[name] = model
	return model
end

-- The one standing there now, placed at once if they were not yet.
function Folk.get(name: string): Model?
	local model = standing[name]
	if model and model.Parent then
		return model
	end
	return if Workspace:GetAttribute("Chapter") == CHAPTER and not indoors then put(name) else nil
end

-- For a scene on their ground that is about somebody else.
function Folk.setAway(on: boolean)
	indoors = on
	if on then
		clear()
	else
		for _, name in Talks.Names do
			Folk.get(name)
		end
	end
end

local function follow()
	turn += 1
	local mine = turn
	clear()
	if Workspace:GetAttribute("Chapter") ~= CHAPTER then
		return
	end
	-- The world may still be arriving. Keep looking until everyone has a place.
	task.spawn(function()
		while mine == turn do
			local missing = false
			for _, name in Talks.Names do
				local model = standing[name]
				if not indoors and not (model and model.Parent) and not put(name) then
					missing = true
				end
			end
			task.wait(if missing then 1 else 5)
		end
	end)
end

function Folk.start()
	Workspace:GetAttributeChangedSignal("Chapter"):Connect(follow)
	follow()
end

return Folk
