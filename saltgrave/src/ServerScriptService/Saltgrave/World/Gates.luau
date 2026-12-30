--!strict
-- The timber gates between the halls. The invisible Gate_<Hall> part blocks; the leaves are for the eye
-- and must not catch anyone once the way is open. The client swings them when `Closed` changes.
local Chapters = require(script.Parent.Parent.Chapters)
local WorldMap = require(script.Parent.Parent.WorldMap)

local Gates = {}

local function set(hall: string, open: boolean)
	local gate = WorldMap.markerPart(`Gate_{hall}`)
	if not gate then
		return
	end
	gate.CanCollide = not open
	gate.CanQuery = not open
	gate:SetAttribute("Closed", not open)
	local world = workspace:FindFirstChild("World")
	local props = if world then world:FindFirstChild("Props") else nil
	local model = if props then props:FindFirstChild(`HallGate_{hall}`, true) else nil
	if not model then
		return
	end
	for _, name in { "LeafL", "LeafR" } do
		local leaf = model:FindFirstChild(name, true)
		for _, part in if leaf then { leaf, table.unpack(leaf:GetDescendants()) } else {} do
			if part:IsA("BasePart") then
				part.CanCollide = false -- the gate part does the blocking
				part.CanQuery = false
			end
		end
	end
end

-- Opens the gates of these halls and shuts the others.
function Gates.apply(halls: { string })
	for _, hall in Chapters.Halls do
		set(hall, table.find(halls, hall) ~= nil)
	end
end

return Gates
