--!strict
-- The camera while a story is told: one steady hand, one depth of field. close() gives everything back.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local Lens = {}

export type Lens = {
	-- `on` is a point to keep sharp; without it whatever stands ahead is found.
	step: (dt: number, at: CFrame, fov: number, seed: number, on: Vector3?) -> (),
	cut: () -> (), -- the next step starts a new picture
	close: () -> (),
}

local function focusDistance(at: CFrame, models: { Model }): number
	local best: number? = nil
	for _, m in models do
		local to = m:GetPivot().Position - at.Position
		if to.Magnitude > 1 and to.Unit:Dot(at.LookVector) > 0.86 then
			best = math.min(best or math.huge, to.Magnitude)
		end
	end
	if best then
		return best
	end
	local hit = Workspace:Raycast(at.Position, at.LookVector * 300)
	return if hit then hit.Distance else 120
end

local function drift(seed: number, t: number, shake: number): CFrame
	local amount = 0.35 + 0.65 * shake
	local function n(row: number, speed: number): number
		return math.noise(t * speed, row, seed)
	end
	return CFrame.new(n(1, 0.35) * 0.12 * amount, n(2, 0.4) * 0.1 * amount, 0)
		* CFrame.Angles(math.rad(n(3, 0.45) * 0.55 * amount), math.rad(n(4, 0.4) * 0.6 * amount), math.rad(n(5, 0.3) * 0.3 * amount))
end

function Lens.open(camera: Camera, models: { Model }, shake: number): Lens
	local oldType, oldFov = camera.CameraType, camera.FieldOfView
	-- Our own depth of field; two at once would blur twice.
	local dof = Instance.new("DepthOfFieldEffect")
	dof.Name = "SceneDepthOfField"
	dof.FarIntensity = 0.32
	dof.NearIntensity = 0.25
	dof.InFocusRadius = 14
	dof.FocusDistance = 60
	local dimmed: { DepthOfFieldEffect } = {}
	for _, e in Lighting:GetChildren() do
		if e:IsA("DepthOfFieldEffect") and e.Enabled then
			e.Enabled = false
			table.insert(dimmed, e)
		end
	end
	dof.Parent = Lighting
	local focus, fresh = 60, true
	return {
		step = function(dt: number, at: CFrame, fov: number, seed: number, on: Vector3?)
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = at * drift(seed, os.clock(), shake)
			camera.Focus = at * CFrame.new(0, 0, -focus)
			camera.FieldOfView = fov
			local want = if on then math.max(1, (on - at.Position).Magnitude) else focusDistance(at, models)
			focus = if fresh then want else focus + (want - focus) * (1 - math.exp(-2.5 * dt))
			fresh = false
			dof.FocusDistance = math.clamp(focus, 1, 200)
			dof.InFocusRadius = math.clamp(focus * 0.35, 5, 60)
		end,
		cut = function()
			fresh = true
		end,
		close = function()
			camera.CameraType = oldType
			camera.FieldOfView = oldFov
			dof:Destroy()
			for _, e in dimmed do
				e.Enabled = true
			end
		end,
	}
end

return Lens
