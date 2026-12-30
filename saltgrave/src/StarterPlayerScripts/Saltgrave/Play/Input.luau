--!strict
-- Hands to intentions: keyboard and mouse, gamepad, touch.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local TouchPad = require(script.Parent.TouchPad)

export type Press = "Light" | "Heavy" | "Dodge" | "Parry" | "Drink" | "Interact" | "Lock"

local Input = {}

local TAP = 0.22
local active = false
local sensitivity = 1
local onPress: (Press) -> () = function() end
local onFlick: (number) -> () = function() end

local shift = false
local mouseBlock, padBlock = false, false
local padRunAt: number? = nil
local stickMove, stickLook = Vector2.zero, Vector2.zero
local flick = 0
local flickAt = 0
local stickWasOut = false

local KEYS: { [Enum.KeyCode]: Press } = {
	[Enum.KeyCode.R] = "Heavy",
	[Enum.KeyCode.Space] = "Dodge",
	[Enum.KeyCode.F] = "Parry",
	[Enum.KeyCode.Q] = "Parry",
	[Enum.KeyCode.E] = "Interact",
	[Enum.KeyCode.X] = "Drink",
	[Enum.KeyCode.One] = "Drink",
	[Enum.KeyCode.Tab] = "Lock",
	[Enum.KeyCode.ButtonR1] = "Light",
	[Enum.KeyCode.ButtonR2] = "Heavy",
	[Enum.KeyCode.ButtonL2] = "Parry",
	[Enum.KeyCode.ButtonX] = "Drink",
	[Enum.KeyCode.ButtonA] = "Interact",
	[Enum.KeyCode.ButtonR3] = "Lock",
}

local function deadzone(v: Vector2): Vector2
	local m = v.Magnitude
	if m < 0.16 then
		return Vector2.zero
	end
	return v.Unit * math.min((m - 0.16) / 0.8, 1)
end

local function clear()
	shift, mouseBlock, padBlock, padRunAt = false, false, false, nil
	stickMove, stickLook, flick = Vector2.zero, Vector2.zero, 0
end

local function press(p: Press)
	if active and not GuiService.MenuIsOpen then
		onPress(p)
	end
end

function Input.setSensitivity(value: number)
	sensitivity = math.clamp(value, 0.2, 3)
end

function Input.setActive(on: boolean)
	if active == on then
		return
	end
	active = on
	clear()
	TouchPad.setVisible(on)
	UserInputService.MouseBehavior = if on then Enum.MouseBehavior.LockCenter else Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = not on
end

function Input.blockHeld(): boolean
	return active and (mouseBlock or padBlock or TouchPad.held("Block"))
end

function Input.runHeld(): boolean
	local since = padRunAt
	return active and (shift or TouchPad.running() or (since ~= nil and os.clock() - since > TAP))
end

-- x is right, y is forward, length 0..1.
function Input.move(): Vector2
	if not active or UserInputService:GetFocusedTextBox() then
		return Vector2.zero
	end
	local function down(a: Enum.KeyCode, b: Enum.KeyCode): number
		return if UserInputService:IsKeyDown(a) or UserInputService:IsKeyDown(b) then 1 else 0
	end
	local v = Vector2.new(
		down(Enum.KeyCode.D, Enum.KeyCode.Right) - down(Enum.KeyCode.A, Enum.KeyCode.Left),
		down(Enum.KeyCode.W, Enum.KeyCode.Up) - down(Enum.KeyCode.S, Enum.KeyCode.Down)
	)
	v += deadzone(stickMove) + TouchPad.stick()
	return if v.Magnitude > 1 then v.Unit else v
end

-- Radians to turn this frame. Also watches for the flick that changes lock target.
function Input.look(dt: number): Vector2
	if not active then
		return Vector2.zero
	end
	if GuiService.MenuIsOpen then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		return Vector2.zero
	end
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
	local mouse = UserInputService:GetMouseDelta()
	local drag = TouchPad.consumeDrag()
	local stick = deadzone(stickLook)

	flick = flick * math.exp(-9 * dt) + mouse.X + drag.X * 1.6
	local now = os.clock()
	local out = math.abs(stick.X) > 0.65
	if now - flickAt > 0.35 then
		if math.abs(flick) > 130 then
			onFlick(math.sign(flick))
			flick, flickAt = 0, now
		elseif out and not stickWasOut then
			onFlick(math.sign(stick.X))
			flickAt = now
		end
	end
	stickWasOut = out

	-- Squaring the stick gives fine aim near the centre.
	local pad = stick * stick.Magnitude * dt * Vector2.new(3.4, -2.4)
	return (mouse * 0.0032 + drag * 0.0065 + pad) * sensitivity
end

function Input.start(pressed: (Press) -> (), flicked: (number) -> ())
	onPress, onFlick = pressed, flicked
	TouchPad.start(function(name)
		press(name :: Press)
	end)

	UserInputService.InputBegan:Connect(function(io, processed)
		if not active or processed then
			return
		end
		local kind, key = io.UserInputType, io.KeyCode
		if kind == Enum.UserInputType.MouseButton1 then
			press(if shift then "Heavy" else "Light")
		elseif kind == Enum.UserInputType.MouseButton2 then
			mouseBlock = true
		elseif kind == Enum.UserInputType.MouseButton3 then
			press("Lock")
		elseif key == Enum.KeyCode.LeftShift then
			shift = true
		elseif key == Enum.KeyCode.ButtonL1 then
			padBlock = true
		elseif key == Enum.KeyCode.ButtonB then
			padRunAt = os.clock()
		elseif KEYS[key] then
			press(KEYS[key])
		end
	end)
	-- Releases are always heard, even over a menu, so nothing sticks.
	UserInputService.InputEnded:Connect(function(io)
		local kind, key = io.UserInputType, io.KeyCode
		if kind == Enum.UserInputType.MouseButton2 then
			mouseBlock = false
		elseif key == Enum.KeyCode.LeftShift then
			shift = false
		elseif key == Enum.KeyCode.ButtonL1 then
			padBlock = false
		elseif key == Enum.KeyCode.ButtonB then
			local since = padRunAt
			padRunAt = nil
			if since and os.clock() - since <= TAP then
				press("Dodge")
			end
		elseif key == Enum.KeyCode.Thumbstick1 then
			stickMove = Vector2.zero
		elseif key == Enum.KeyCode.Thumbstick2 then
			stickLook = Vector2.zero
		end
	end)
	UserInputService.InputChanged:Connect(function(io)
		if io.KeyCode == Enum.KeyCode.Thumbstick1 then
			stickMove = Vector2.new(io.Position.X, io.Position.Y)
		elseif io.KeyCode == Enum.KeyCode.Thumbstick2 then
			stickLook = Vector2.new(io.Position.X, io.Position.Y)
		end
	end)
	UserInputService.WindowFocusReleased:Connect(clear)
	UserInputService.GamepadDisconnected:Connect(clear)
end

return Input
