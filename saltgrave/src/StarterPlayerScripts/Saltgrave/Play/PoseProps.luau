--!strict
-- Things in the hands that only a pose needs: the horn while drinking, the oar while rowing.
-- All of it is local to this client.
local PoseProps = {}

export type Props = {
	step: (clip: string, phase: number, root: BasePart, k: number) -> (),
	destroy: () -> (),
}

-- Same numbers as HALLS in builder/blocky_halls.py.
local HALLS: { [string]: Color3 } = {
	Kaldvik = Color3.fromRGB(120, 82, 56),
	Hollowness = Color3.fromRGB(106, 132, 158),
	Ternholt = Color3.fromRGB(52, 122, 106),
}

-- Paints a guard in the colours of the hall named by the Model attribute `Hall`.
function PoseProps.dress(model: Model)
	local hall = model:GetAttribute("Hall")
	local dye = if type(hall) == "string" then HALLS[hall] else nil
	if not dye then
		return
	end
	for _, d in model:GetDescendants() do
		local f = d:GetAttribute("HallShade")
		if type(f) == "number" and d:IsA("BasePart") then
			d.Color = Color3.new(math.min(1, dye.R * f), math.min(1, dye.G * f), math.min(1, dye.B * f))
		end
	end
end

type Horn = { weld: Weld, home: BasePart, c0: CFrame, c1: CFrame, rest: CFrame }

local function part(name: string, size: Vector3, shape: Enum.PartType, material: Enum.Material, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Shape = shape
	p.Size = size
	p.Color = Color3.fromRGB(88, 74, 56)
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

function PoseProps.new(model: Model): Props
	local horns: { Horn }? = nil
	local hornUp = false
	local oar: Folder? = nil
	local shaft: Part? = nil
	local blade: Part? = nil
	local hidden: { BasePart } = {}

	local function findHorn(): { Horn }
		local found: { Horn } = {}
		for _, c in model:GetChildren() do
			local weld = if c.Name == "Horn" then c:FindFirstChildOfClass("Weld") else nil
			local home = if weld then weld.Part0 else nil
			if weld and home then
				-- C0 is the horn piece from the pelvis; keep the pieces together around the first one.
				local first = if found[1] then found[1].c0 else weld.C0
				table.insert(found, { weld = weld, home = home, c0 = weld.C0, c1 = weld.C1, rest = first:Inverse() * weld.C0 })
			end
		end
		return found
	end

	local function setHorn(up: boolean, k: number)
		if up == hornUp then
			return
		end
		hornUp = up
		local list = horns or findHorn()
		horns = list
		local hand = model:FindFirstChild("LeftHand")
		for _, h in list do
			if up and hand and hand:IsA("BasePart") then
				h.weld.Part0 = hand
				-- Wide end to the mouth, tip up and away.
				h.weld.C0 = CFrame.new(0.05 * k, -0.12 * k, -0.12 * k) * CFrame.Angles(math.rad(-70), 0, math.rad(20)) * h.rest
			else
				h.weld.Part0 = h.home
				h.weld.C0 = h.c0
			end
		end
	end

	local function setOar(on: boolean, k: number)
		if on == (oar ~= nil) then
			return
		end
		if on then
			local f = Instance.new("Folder")
			f.Name = "RowingOar"
			oar = f
			shaft = part("OarShaft", Vector3.new(9.5, 0.2, 0.2) * k, Enum.PartType.Cylinder, Enum.Material.Wood, f)
			blade = part("OarBlade", Vector3.new(2, 0.62, 0.12) * k, Enum.PartType.Block, Enum.Material.WoodPlanks, f)
			f.Parent = model
			local weapon = model:FindFirstChild("Weapon")
			if weapon then
				for _, d in weapon:GetDescendants() do
					if d:IsA("BasePart") then
						d.LocalTransparencyModifier = 1
						table.insert(hidden, d)
					end
				end
			end
		else
			if oar then
				oar:Destroy()
			end
			oar, shaft, blade = nil, nil, nil
			for _, d in hidden do
				d.LocalTransparencyModifier = 0
			end
			table.clear(hidden)
		end
	end

	return {
		step = function(clip, phase, root, k)
			setHorn(clip == "Drink" and phase > 0.3 and phase < 2.7, k)
			setOar(clip == "Row", k)
			local s, b = shaft, blade
			if not s or not b then
				return
			end
			local r, l = model:FindFirstChild("RightHand"), model:FindFirstChild("LeftHand")
			if r and l and r:IsA("BasePart") and l:IsA("BasePart") then
				local side = if model:GetAttribute("OarSide") == "Left" then -1 else 1
				local hands = (r.Position + l.Position) / 2
				-- The oar turns in its rowlock at the rail; blade up on the way forward, in the water on the pull.
				local lock = root.CFrame * Vector3.new(2.5 * side * k, -1.0 * k, -1.2 * k)
				local pull = phase % 1
				lock += Vector3.new(0, if pull > 0.08 and pull < 0.5 then -0.1 * k else 0.22 * k, 0)
				local line = lock - hands
				if line.Magnitude > 0.1 then
					local dir = line.Unit
					local at = CFrame.lookAt(hands + dir * 3.9 * k, hands + dir * 9 * k) * CFrame.Angles(0, math.rad(90), 0)
					s.CFrame = at
					local feather = if pull > 0.08 and pull < 0.5 then 0 else 70
					b.CFrame = at * CFrame.new(-5.4 * k, 0, 0) * CFrame.Angles(math.rad(feather), 0, 0)
				end
			end
		end,
		destroy = function()
			setHorn(false, 1)
			setOar(false, 1)
		end,
	}
end

return PoseProps
