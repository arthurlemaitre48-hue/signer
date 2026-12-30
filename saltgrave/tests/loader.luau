-- Runs game modules outside Roblox. Maps `script.Parent.X` and `ReplicatedStorage.Saltgrave.X`
-- to files in src/.
--   local load = require("./loader")
--   local world = load.new({ services = {...}, modules = {...}, env = {...} })
--   local Rules = world.require("ReplicatedStorage/Saltgrave/Rules")
-- services: fakes for game:GetService. modules: fakes by the same path as require takes.
-- jobId: what game.JobId says. env: extra or replaced globals. Each world has its own module cache.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local loader = {}
loader.root = string.gsub(process.cwd, "/+$", "") .. "/src"
if not fs.isDir(loader.root) then
	error("run the tests from the project folder, where src/ is")
end

function loader.new(options)
	options = options or {}
	local services = options.services or {}
	local modules = options.modules or {}
	local cache = {}
	local nodes = {}
	local world = {}
	local env = {}

	local function node(path)
		if nodes[path] then
			return nodes[path]
		end
		local self = setmetatable({}, {
			__index = function(_, key)
				if key == "Parent" then
					return node((string.match(path, "^(.*)/[^/]+$")))
				elseif key == "Name" then
					return string.match(path, "([^/]+)$")
				elseif key == "WaitForChild" or key == "FindFirstChild" then
					return function(_, name)
						return node(path .. "/" .. name)
					end
				elseif key == "__path" then
					return path
				end
				return node(path .. "/" .. key)
			end,
		})
		nodes[path] = self
		return self
	end

	function world.require(path)
		if modules[path] ~= nil then
			return modules[path]
		end
		if cache[path] == nil then
			local file = loader.root .. "/" .. path .. ".luau"
			if not fs.isFile(file) then
				error("no module at " .. file, 2)
			end
			local own = table.clone(env)
			own.script = node(path)
			local chunk = luau.load(fs.readFile(file), { debugName = path, environment = own })
			cache[path] = { chunk() }
		end
		return cache[path][1]
	end

	env.require = function(target)
		return world.require(target.__path)
	end
	env.game = {
		JobId = options.jobId or "test",
		PlaceId = 1,
		GetService = function(_, name)
			return services[name] or node(name)
		end,
	}
	for _, name in { "Vector3", "Vector2", "CFrame", "Color3", "Enum" } do
		env[name] = roblox[name]
	end
	for name, value in options.env or {} do
		env[name] = value
	end
	world.env = env
	return world
end

-- A very small test runner, shared by all test files.
function loader.suite(name)
	local suite = { passed = 0, failed = 0 }
	function suite.test(title, run)
		local ok, err = pcall(run)
		if ok then
			suite.passed += 1
		else
			suite.failed += 1
			print(`  FAIL {title}\n    {err}`)
		end
	end
	function suite.equal(actual, expected, what)
		if actual ~= expected then
			error(`{what or "value"}: expected {expected}, got {actual}`, 2)
		end
	end
	function suite.near(actual, expected, margin, what)
		if math.abs(actual - expected) > margin then
			error(`{what or "value"}: expected {expected} within {margin}, got {actual}`, 2)
		end
	end
	function suite.done()
		print(`{name}: {suite.passed} passed, {suite.failed} failed`)
		if suite.failed > 0 then
			process.exit(1)
		end
	end
	return suite
end

return loader
