--!strict
-- Opens one chapter's world and puts the other away. One swap at a time.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Chapters = require(script.Parent.Parent.Chapters)
local TerrainLoader = require(script.Parent.TerrainLoader)
local WorldMap = require(script.Parent.Parent.WorldMap)

local Stage = {}

local current = 1 -- the build leaves the first chapter open
local busy = false

local function shelf(): Instance
	local found = ServerStorage:FindFirstChild("Worlds")
	if found then
		return found
	end
	local made = Instance.new("Folder")
	made.Name = "Worlds"
	made.Parent = ServerStorage
	return made
end

local function terrainModule(chapter: number): ModuleScript?
	local shared = ReplicatedStorage:FindFirstChild("Saltgrave")
	local module = if shared then shared:FindFirstChild(Chapters.List[chapter].terrain) else nil
	return if module and module:IsA("ModuleScript") then module else nil
end

function Stage.current(): number
	return current
end

function Stage.busy(): boolean
	return busy
end

-- Is there anything to open?
function Stage.has(chapter: number): boolean
	if chapter == current then
		return true
	end
	local info = Chapters.List[chapter]
	return info ~= nil and shelf():FindFirstChild(info.folder) ~= nil and terrainModule(chapter) ~= nil
end

-- For the start of the server. Yields until the ground is there.
function Stage.start()
	busy = true
	workspace:SetAttribute("Chapter", current)
	local ok, err = pcall(TerrainLoader.load, Chapters.List[current].terrain)
	if not ok then
		warn(`[Saltgrave] terrain failed to load: {err}`)
	end
	busy = false
end

local function swap(chapter: number)
	-- Read first: a broken module must not cost anyone the world they stand in.
	TerrainLoader.prepare(Chapters.List[chapter].terrain)
	local worlds = shelf()
	local old = workspace:FindFirstChild("World")
	local new = worlds:FindFirstChild(Chapters.List[chapter].folder)
	assert(new, `ServerStorage.Worlds.{Chapters.List[chapter].folder} is missing`)
	if old then
		old.Name = Chapters.List[current].folder
		old.Parent = worlds
	end
	new.Name = "World"
	new.Parent = workspace
	current = chapter
	WorldMap.reset()
	local ok, err = pcall(TerrainLoader.load, Chapters.List[chapter].terrain)
	if not ok then
		warn(`[Saltgrave] terrain failed to load: {err}`)
	end
	workspace:SetAttribute("Chapter", chapter)
end

-- Yields. `clear` runs once it is this caller's turn; it takes everyone off the ground, or returns
-- false to call the whole thing off. It must not yield. True: the chapter is open now.
function Stage.open(chapter: number, clear: () -> boolean): boolean
	while busy do
		task.wait(0.05)
	end
	if current == chapter then
		return true
	end
	if not Stage.has(chapter) then
		warn(`[Saltgrave] chapter {chapter} is not in this place`)
		return false
	end
	if not clear() then
		return false
	end
	busy = true
	local ok, err = pcall(swap, chapter)
	busy = false
	if not ok then
		warn(`[Saltgrave] chapter {chapter} did not open: {err}`)
	end
	return current == chapter
end

return Stage
