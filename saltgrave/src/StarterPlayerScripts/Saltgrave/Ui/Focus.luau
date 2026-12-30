--!strict
-- Which hand is on the game: mouse and keys, a gamepad, or a finger. Moves the selection for the first two.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Focus = {}

export type Device = "Keys" | "Gamepad" | "Touch"

local device: Device = "Keys"
local home: GuiObject? = nil -- where selection starts on the open screen
local listeners: { (Device) -> () } = {}
local backs: { () -> boolean } = {}

function Focus.device(): Device
	return device
end

function Focus.onDevice(fn: (Device) -> ())
	table.insert(listeners, fn)
	fn(device)
end

-- Back handlers run newest first until one says it took the press.
function Focus.onBack(fn: () -> boolean)
	table.insert(backs, fn)
end

function Focus.enter(button: GuiObject?)
	home = button
	-- Keys that were already walking the menu keep walking it.
	local walking = device == "Gamepad" or GuiService.SelectedObject ~= nil
	if button and walking then
		GuiService.SelectedObject = button
	elseif not button then
		GuiService.SelectedObject = nil
	end
end

function Focus.leave()
	home = nil
	GuiService.SelectedObject = nil
end

local function read()
	local preferred = UserInputService.PreferredInput
	local now: Device = "Keys"
	if preferred == Enum.PreferredInput.Gamepad then
		now = "Gamepad"
	elseif preferred == Enum.PreferredInput.Touch then
		now = "Touch"
	end
	if now ~= device then
		device = now
		if now == "Gamepad" and home and not GuiService.SelectedObject then
			GuiService.SelectedObject = home
		end
		for _, fn in listeners do
			fn(now)
		end
	end
end

local WAKE = {
	[Enum.KeyCode.Up] = true, [Enum.KeyCode.Down] = true, [Enum.KeyCode.Left] = true, [Enum.KeyCode.Right] = true,
	[Enum.KeyCode.DPadUp] = true, [Enum.KeyCode.DPadDown] = true, [Enum.KeyCode.DPadLeft] = true, [Enum.KeyCode.DPadRight] = true,
}

function Focus.start()
	-- Our own look for selection. The engine's blue box never shows.
	GuiService.AutoSelectGuiEnabled = false
	read()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(read)
	UserInputService.InputBegan:Connect(function(input: InputObject, _handled: boolean)
		if WAKE[input.KeyCode] and home and home.Visible and not GuiService.SelectedObject then
			GuiService.SelectedObject = home
		elseif input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Backspace then
			for i = #backs, 1, -1 do
				if backs[i]() then
					break
				end
			end
		end
	end)
end

return Focus
