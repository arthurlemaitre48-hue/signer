-- Prints every fixed spoken line as JSON. Run from the project root.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")
local ROOT, cache = "src/ReplicatedStorage/Saltgrave/", {}
local function load(path)
	if cache[path] == nil then
		local function node(p)
			return setmetatable({ path = p }, { __index = function(_, k)
				if k == "Parent" then return node(string.match(p, "^(.*)/[^/]*$") or "") end
				return node(if p == "" then k else p .. "/" .. k)
			end })
		end
		cache[path] = luau.load(fs.readFile(ROOT .. path .. ".luau"), { debugName = path, environment = { script = node(path), require = function(n) return load(n.path) end } })()
	end
	return cache[path]
end
local S = load("Content/Scenes")
print(serde.encode("json", S.List or S.All or S))
