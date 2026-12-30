--!strict
-- Screen layers and the one place that knows the size of the window.
-- Desktop layouts have at least 1920x1080 units, compact ones at least 1140x640, whatever the pixels.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local Theme = require(script.Parent.Theme)
local Focus = require(script.Parent.Focus)

local Stage = {}

type Layer = { gui: ScreenGui, frame: Frame, scale: UIScale }

local layers: { Layer } = {}
local listeners: { (Theme.View) -> () } = {}
local probe: ScreenGui? = nil
local view: Theme.View = { w = 1920, h = 1080, scale = 1, compact = false, touch = false, left = 0, top = 0, right = 0, bottom = 0, barLeft = 0, barHeight = 58 }

local function playerGui(): PlayerGui
	return Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
end

function Stage.measure(px: Vector2, safeAt: Vector2, safeSize: Vector2, bar: Rect, touch: boolean): Theme.View
	local w, h = math.max(px.X, 1), math.max(px.Y, 1)
	local full = math.min(w / 1920, h / 1080)
	local compact = full < 0.62
	local s = if compact then math.min(w / 1140, h / 640) else full
	return {
		w = w / s,
		h = h / s,
		scale = s,
		compact = compact,
		touch = touch,
		left = math.max(0, safeAt.X) / s,
		top = math.max(0, safeAt.Y) / s,
		right = math.max(0, w - safeAt.X - safeSize.X) / s,
		bottom = math.max(0, h - safeAt.Y - safeSize.Y) / s,
		barLeft = math.max(0, bar.Min.X) / s,
		barHeight = math.max(0, bar.Max.Y) / s,
	}
end

local function refresh()
	local first = layers[1]
	local safe = probe
	if not first or not safe then
		return
	end
	local px = first.gui.AbsoluteSize
	if px.X < 2 or px.Y < 2 then
		return
	end
	view = Stage.measure(px, safe.AbsolutePosition - first.gui.AbsolutePosition, safe.AbsoluteSize, GuiService.TopbarInset, Focus.device() == "Touch")
	for _, layer in layers do
		layer.scale.Scale = view.scale
		layer.frame.Size = UDim2.fromOffset(view.w, view.h)
	end
	for _, fn in listeners do
		fn(view)
	end
end

local function screenGui(name: string, order: number, insets: Enum.ScreenInsets): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = order
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = insets
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui()
	return gui
end

-- A full-window layer in design units.
function Stage.layer(name: string, order: number): Frame
	local gui = screenGui("Saltgrave" .. name, order, Enum.ScreenInsets.None)
	local frame = Theme.frame(gui, { name = "Stage", size = UDim2.fromOffset(view.w, view.h) })
	table.insert(layers, { gui = gui, frame = frame, scale = Theme.scaler(frame, view.scale) })
	return frame
end

function Stage.onView(fn: (Theme.View) -> ())
	table.insert(listeners, fn)
	fn(view)
end

function Stage.view(): Theme.View
	return view
end

function Stage.gui(): PlayerGui
	return playerGui()
end

function Stage.start()
	playerGui().ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
	local p = screenGui("SaltgraveSafeArea", 0, Enum.ScreenInsets.DeviceSafeInsets)
	probe = p
	local first = layers[1]
	if first then
		first.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	end
	p:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(refresh)
	Focus.onDevice(function(_d)
		refresh()
	end)
	refresh()
end

return Stage
