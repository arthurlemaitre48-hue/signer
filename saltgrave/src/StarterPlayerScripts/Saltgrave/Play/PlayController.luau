--!strict
-- Joins hands, body, eyes and will. The rest of Play/ does the work.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage.Saltgrave
local Moves = require(Shared.Moves)
local Net = require(Shared.Net)

local Actions = require(script.Parent.Actions)
local CameraRig = require(script.Parent.CameraRig)
local Fx = require(script.Parent.Fx)
local Input = require(script.Parent.Input)
local Interact = require(script.Parent.Interact)
local LockOn = require(script.Parent.LockOn)
local Movement = require(script.Parent.Movement)

local PlayController = {}

local started = false
local enabled = false
local live = false
local body: Model? = nil
local root: BasePart? = nil
local bindId = 0
local backward = Vector3.zero -- direction of the last step back

function PlayController.getLockTarget(): Model?
	return LockOn.get()
end

function PlayController.setSensitivity(value: number)
	Input.setSensitivity(value)
end

local function state(): string
	local s = if body then body:GetAttribute("State") else nil
	return if typeof(s) == "string" then s else "Idle"
end

-- Stick or keys, turned into a flat world direction.
local function wish(): Vector3
	local v = Input.move()
	if v.Magnitude < 0.05 then
		return Vector3.zero
	end
	return (CFrame.Angles(0, CameraRig.yaw(), 0) * Vector3.new(v.X, 0, -v.Y))
end

local function toward(target: Model?): Vector3?
	local r = root
	if not target or not r then
		return nil
	end
	local d = Movement.flat(LockOn.point(target) - r.Position)
	return if d == Vector3.zero then nil else d
end

local function press(p: Input.Press)
	local me = body
	if not me or not live then
		return
	end
	if p == "Interact" then
		Interact.use()
	elseif p == "Lock" then
		if not Actions.helpless() and not LockOn.toggle(me) and root then
			CameraRig.recenter(root)
		end
	elseif p == "Dodge" then
		local move = wish()
		-- With no direction given she steps back, still facing what she faced.
		if move == Vector3.zero then
			backward = -Movement.facing()
		end
		Actions.request("Dodge", if move == Vector3.zero then backward else move.Unit)
	elseif p == "Light" or p == "Heavy" then
		local move = wish()
		local free = if move == Vector3.zero then Movement.facing() else move.Unit
		Actions.request(p, toward(LockOn.get() or LockOn.assist(me, free)) or free)
	else
		Actions.request(p, toward(LockOn.get()) or Movement.facing())
	end
end

local function flick(side: number)
	if body and LockOn.get() then
		LockOn.switch(body, side)
	end
end

-- A lunge ends at arm's length, not inside somebody.
local function lunge(direction: Vector3, wanted: number): number
	local me, r = body, root
	local target = if me then LockOn.get() or LockOn.assist(me, direction) else nil
	if r and target then
		local gap = LockOn.point(target) - r.Position
		local along = gap:Dot(direction)
		if along > 0 then
			local girth = math.min(target:GetExtentsSize().X, 6) * 0.35
			return math.clamp(along - 2.6 - girth, 0, wanted + 1.5)
		end
	end
	return wanted
end

local function setLive(on: boolean)
	if live == on then
		return
	end
	live = on
	Input.setActive(on)
	Interact.setActive(on)
	Fx.setPlaying(on)
	if on and root then
		CameraRig.take(root)
	else
		LockOn.set(nil)
		Actions.setHeld(false, false)
		Movement.walk(Vector3.zero)
		Movement.face(nil)
		CameraRig.release()
	end
end

local function drive(move: Vector3)
	local kind, t = Actions.current()
	local target = LockOn.get()
	local lockDirection = toward(target)
	local s = state()

	if Actions.helpless() or s == "Dead" then
		Movement.walk(Vector3.zero)
		Movement.face(nil)
		return
	end
	if kind == "Light" or kind == "Heavy" or kind == "Parry" then
		-- The blow can still be turned while it is being raised. After that it is spent.
		if kind == "Parry" or t < Moves[if kind == "Heavy" then "Heavy" else "Light1"].windup * 0.7 then
			if lockDirection then
				Actions.steer(lockDirection)
			end
		end
		Movement.walk(Vector3.zero)
		Movement.face(Actions.direction())
	elseif kind == "Dodge" then
		local d = Actions.direction()
		local spent = t > Moves.Dodge.active + 0.06
		Movement.walk(Vector3.zero) -- the server leaves WalkSpeed alone here; the burst does the travelling
		if spent then
			Movement.face(lockDirection)
		elseif d == backward then
			Movement.face(-d)
		else
			Movement.face(d)
		end
	else
		local running = Actions.wantsRun() and move ~= Vector3.zero and s ~= "Block" and kind == nil
		Movement.walk(if kind == "Drink" then move * 0.8 else move)
		if lockDirection and not running then
			Movement.face(lockDirection)
		else
			Movement.face(nil)
		end
	end
end

local function render(dt: number)
	local me, r = body, root
	local usable = enabled and me ~= nil and r ~= nil and r:IsDescendantOf(Workspace)
	-- A scene or the menu owns the camera while the body is in it.
	if usable and state() == "Scene" then
		usable = false
	end
	setLive(usable)
	if not usable or not me or not r then
		if me then
			Actions.update()
		else
			CameraRig.vista()
		end
		return
	end
	local look = Input.look(dt)
	local move = wish()
	Actions.setHeld(Input.blockHeld(), Input.runHeld() and move ~= Vector3.zero)
	Actions.update()
	LockOn.update(me, dt)
	Fx.setFocusTarget(LockOn.get())
	drive(move)
	Interact.update(me)
	local v = r.AssemblyLinearVelocity
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	CameraRig.update(dt, r, look, me:GetAttribute("Running") == true and speed > 12, speed > 1)
end

local function letGo()
	bindId += 1
	setLive(false)
	Fx.setFocusTarget(nil)
	Actions.unbind()
	Movement.unbind()
	body, root = nil, nil
end

local function bind(model: Model)
	letGo()
	local id = bindId
	local humanoid = model:WaitForChild("Humanoid", 15)
	local rootPart = model:WaitForChild("HumanoidRootPart", 15)
	if id ~= bindId then
		return
	end
	if not humanoid or not humanoid:IsA("Humanoid") or not rootPart or not rootPart:IsA("BasePart") then
		warn("[Saltgrave] the body arrived without a Humanoid or root")
		return
	end
	body, root = model, rootPart
	Movement.bind(model, humanoid, rootPart)
	Actions.bind(model)
end

function PlayController.setEnabled(on: boolean)
	enabled = on
	if not on then
		setLive(false)
	end
end

function PlayController.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	Input.start(press, flick)
	Actions.setLunge(lunge)
	Net.event("Reject").OnClientEvent:Connect(function(id: unknown)
		if typeof(id) == "number" then
			Actions.rejected(id)
		end
	end)
	player.CharacterAdded:Connect(bind)
	player.CharacterRemoving:Connect(letGo)
	if player.Character then
		task.spawn(bind, player.Character)
	end
	RunService:BindToRenderStep("SaltgravePlay", Enum.RenderPriority.Camera.Value, render)
	RunService.PreSimulation:Connect(Movement.step)
end

return PlayController
