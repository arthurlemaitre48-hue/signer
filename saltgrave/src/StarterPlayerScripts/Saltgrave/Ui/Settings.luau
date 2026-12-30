--!strict
-- Sliders in a dark sheet. One sheet, hung in whichever menu asks for it.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Theme = require(script.Parent.Theme)
local Carve = require(script.Parent.Carve)
local Button = require(script.Parent.Button)
local Runes = require(script.Parent.Runes)

local C = Theme.Color
local Settings = {}

type Def = { key: string, title: string, low: number, high: number, start: number, toggle: boolean? }
local DEFS: { Def } = {
	{ key = "Master", title = "All sound", low = 0, high = 1, start = 0.8 },
	{ key = "Music", title = "Music", low = 0, high = 1, start = 0.7 },
	{ key = "Voice", title = "Voices", low = 0, high = 1, start = 1 },
	{ key = "Effects", title = "Wind, wood and iron", low = 0, high = 1, start = 0.9 },
	{ key = "Shake", title = "Camera shake", low = 0, high = 1, start = 0.7 },
	{ key = "Sensitivity", title = "Turning speed", low = 0.2, high = 3, start = 1 },
	{ key = "Subtitles", title = "Subtitles", low = 0, high = 1, start = 1, toggle = true },
}

export type Settings = {
	first: GuiObject,
	hang: (parent: Instance, back: () -> ()) -> (),
	read: ({ [string]: number }) -> (),
	layout: (view: Theme.View) -> (),
}

type Row = { root: Frame, title: TextLabel, value: TextLabel, track: TextButton, set: (number, boolean) -> () }

function Settings.new(save: (key: string, value: number) -> (), changed: (key: string, value: number) -> ()): Settings
	local root, inner = Carve.sheet(nil, { name = "Settings", seed = 41, anchor = Vector2.new(0.5, 0.5) })
	local head = Runes.line(inner, "Settings", { height = 38, thickness = 4, gap = 0.36 })
	head.root.AnchorPoint = Vector2.new(0.5, 0)
	local rows: { Row } = {}
	local current: { [string]: number } = {}
	local dragging: string? = nil
	local pending: { [string]: number } = {} -- newest unsaved change of each key, nil when all is saved
	local onBack = function() end

	local function saveSoon(key: string)
		local token = (pending[key] or 0) + 1
		pending[key] = token
		task.delay(0.4, function()
			if pending[key] == token then
				pending[key] = nil
				save(key, current[key])
			end
		end)
	end

	for _, def in DEFS do
		local row = Theme.frame(inner, { name = def.key })
		local title = Theme.text(row, { name = "Title", text = def.title, color = C.BoneDim })
		local value = Theme.text(row, { name = "Value", x = Enum.TextXAlignment.Right, color = C.BoneDim })
		local track = Button.bare(row, "Track")
		track.AnchorPoint = Vector2.new(1, 0.5)
		local trough = Theme.frame(track, { name = "Trough", color = Color3.fromRGB(5, 5, 5), size = UDim2.new(1, 0, 0, 6), pos = UDim2.fromScale(0, 0.5), anchor = Vector2.new(0, 0.5) })
		Theme.stroke(trough, C.Iron, 1, 0.3)
		local fill = Theme.frame(trough, { name = "Fill", color = Color3.new(1, 1, 1), size = UDim2.fromScale(0.5, 1), z = 2 })
		Theme.gradient(fill, Theme.colors(C.EmberDeep, C.Ember), nil, 0)
		local peg = Theme.frame(trough, { name = "Peg", size = UDim2.fromOffset(8, 30), anchor = Vector2.new(0.5, 0.5), color = Color3.new(1, 1, 1), z = 4 })
		Theme.gradient(peg, Theme.colors(C.Iron, C.IronLit, C.Iron), nil, 90)
		local rim = Theme.stroke(peg, C.IronDeep, 1, 0)

		local function show(v: number)
			local part = (v - def.low) / (def.high - def.low)
			fill.Size = UDim2.fromScale(part, 1)
			peg.Position = UDim2.fromScale(part, 0.5)
			value.Text = if def.toggle then (if v >= 0.5 then "On" else "Off") elseif def.key == "Sensitivity" then string.format("%.1f", v) else tostring(math.floor(v * 100 + 0.5))
		end
		local function set(wanted: number, mine: boolean)
			local v = math.clamp(wanted, def.low, def.high)
			if def.toggle then
				v = if v >= 0.5 then 1 else 0
			end
			if mine and current[def.key] == v then
				return
			end
			current[def.key] = v
			show(v)
			changed(def.key, v)
			if mine then
				saveSoon(def.key)
			end
		end
		local function step(by: number)
			set(current[def.key] + (def.high - def.low) * by, true)
			Button.sound("ui_hover")
		end
		local function drag(x: number)
			local w = track.AbsoluteSize.X
			if w > 1 then
				set(def.low + (def.high - def.low) * math.clamp((x - track.AbsolutePosition.X) / w, 0, 1), true)
			end
		end
		Button.wire(track, function()
			return true
		end, function(focus: boolean)
			rim.Color = if focus then C.Ember else C.IronDeep
			rim.Thickness = if focus then 2 else 1
			title.TextColor3 = if focus then C.Bone else C.BoneDim
			value.TextColor3 = if focus then C.Ember else C.BoneDim
		end, function() end, function()
			if def.toggle then
				set(1 - current[def.key], true)
			end
		end, not def.toggle)
		track.InputBegan:Connect(function(input: InputObject)
			if not def.toggle and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
				dragging = def.key
				drag(input.Position.X)
			end
		end)
		UserInputService.InputChanged:Connect(function(input: InputObject)
			if dragging == def.key and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
				drag(input.Position.X)
			end
		end)
		UserInputService.InputBegan:Connect(function(input: InputObject)
			if GuiService.SelectedObject ~= track then
				return
			end
			local k = input.KeyCode
			if k == Enum.KeyCode.Left or k == Enum.KeyCode.DPadLeft then
				step(if def.toggle then -1 else -0.05)
			elseif k == Enum.KeyCode.Right or k == Enum.KeyCode.DPadRight then
				step(if def.toggle then 1 else 0.05)
			end
		end)
		-- Left and right turn the slider, so they must not leave it.
		track.NextSelectionLeft = track
		track.NextSelectionRight = track
		current[def.key] = def.start
		show(def.start)
		table.insert(rows, { root = row, title = title, value = value, track = track, set = set })
	end
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = nil
		end
	end)

	local back = Button.option(inner, "Back", "Back", function()
		onBack()
	end)
	for i, row in rows do
		row.track.NextSelectionUp = if i > 1 then rows[i - 1].track else back.root
		row.track.NextSelectionDown = if i < #rows then rows[i + 1].track else back.root
	end
	back.root.NextSelectionUp = rows[#rows].track
	back.root.NextSelectionDown = rows[1].track

	return {
		first = rows[1].track,
		hang = function(parent: Instance, onClose: () -> ())
			onBack = onClose
			root.Parent = parent
		end,
		read = function(settings: { [string]: number })
			for i, def in DEFS do
				if dragging ~= def.key and not pending[def.key] then
					rows[i].set(Theme.setting(settings, def.key, def.start), false)
				end
			end
		end,
		layout = function(view: Theme.View)
			local small = view.compact
			local high = if small then view.h - 36 - view.bottom else 860
			root.Size = UDim2.fromOffset(if small then 940 else 1180, high)
			root.Position = UDim2.fromScale(0.5, 0.5)
			head.root.Position = UDim2.new(0.5, 0, 0, if small then 26 else 58)
			local pad = if small then 70 else 130
			local top = if small then 78 else 138
			local tall = (high - top - (if small then 76 else 130)) / #rows
			for _, row in rows do
				local i = table.find(rows, row) :: number
				row.root.Position = UDim2.fromOffset(pad, top + (i - 1) * tall)
				row.root.Size = UDim2.new(1, -pad * 2, 0, tall)
				row.title.Size = UDim2.fromScale(0.42, 1)
				row.title.TextSize = if small then 25 else 26
				row.value.TextSize = if small then 25 else 26
				row.value.AnchorPoint = Vector2.new(1, 0)
				row.value.Position = UDim2.fromScale(1, 0)
				row.value.Size = UDim2.new(0, 80, 1, 0)
				row.track.Position = UDim2.new(1, -110, 0.5, 0)
				row.track.Size = UDim2.new(0.55, -110, 1, 0)
			end
			back.root.AnchorPoint = Vector2.new(0.5, 1)
			back.root.Position = UDim2.new(0.5, 0, 1, if small then -18 else -44)
			back.resize(300, 54, 34)
		end,
	}
end

return Settings
