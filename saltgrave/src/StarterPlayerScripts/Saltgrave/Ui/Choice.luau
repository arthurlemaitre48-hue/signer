--!strict
-- Two lines cut in a dark board, and under each what follows from it. Nothing is chosen for you.
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Saltgrave"):WaitForChild("Types"))

local Theme = require(script.Parent.Theme)
local Carve = require(script.Parent.Carve)
local Button = require(script.Parent.Button)
local Focus = require(script.Parent.Focus)

local C = Theme.Color
local Choice = {}

local DEAF = 0.6 -- seconds in which a press still belongs to the line before

export type Choice = {
	open: (choices: { Types.TalkChoice }, picked: (string) -> ()) -> (),
	close: () -> (),
	isOpen: () -> boolean,
	layout: (view: Theme.View) -> (),
}

type Row = { id: string, button: Button.Button, label: TextLabel, note: TextLabel }

function Choice.new(parent: Instance): Choice
	local group = Theme.group(parent, { name = "Choice", visible = false, z = 5 })
	local free = Button.bare(group, "FreeMouse")
	free.Modal = true
	free.Selectable = false
	free.Size = UDim2.fromScale(1, 1)
	free.ZIndex = 0
	-- The picture behind sinks a little; her words lie in the dark at the foot of it.
	local dusk = Theme.frame(group, { name = "Dusk", color = C.Night, z = 0 })
	Theme.gradient(dusk, nil, Theme.alphas({ { 0, 1 }, { 0.45, 0.8 }, { 1, 0.15 } }), 90)
	local sheet, inner = Carve.sheet(group, { name = "Board", seed = 37, anchor = Vector2.new(0.5, 1), z = 2 })
	local seam = Carve.rule(inner, UDim2.fromScale(0.5, 0.5), UDim2.new(1, -90, 0, 1), C.IronLit, true)
	seam.Name = "Seam"
	local hint = Theme.text(group, { name = "Hint", color = C.BoneFaint, face = Theme.Face.BodyItalic, x = Enum.TextXAlignment.Center, anchor = Vector2.new(0.5, 0), z = 3 })
	Theme.stroke(hint, C.Night, 1, 0.35, true)

	local rows: { Row } = {}
	local answer: ((string) -> ())? = nil
	local openedAt = 0
	local view: Theme.View? = nil

	local function pick(id: string)
		local fn = answer
		if fn and os.clock() - openedAt >= DEAF then
			answer = nil -- once, whatever is pressed after this
			fn(id)
		end
	end

	local function place()
		local v = view
		if not v then
			return
		end
		local small = v.compact
		local wide = math.min(v.w - 80 - v.left - v.right, if small then 940 else 1180)
		local tall = if small then 98 else 126
		local edge = if small then 18 else 26
		sheet.Size = UDim2.fromOffset(wide, tall * #rows + edge * 2)
		sheet.Position = UDim2.new(0.5, 0, 1, -(v.h * 0.115 + (if small then 34 else 62)))
		hint.TextSize = if small then 21 else 23
		hint.Size = UDim2.fromOffset(wide, if small then 28 else 34)
		hint.Position = UDim2.new(0.5, 0, 1, -(v.h * 0.115 + (if small then 31 else 50)))
		seam.Visible = #rows == 2
		for i, r in rows do
			local px = if small then 35 else 44
			r.button.root.Position = UDim2.fromOffset(edge, edge + (i - 1) * tall + 4)
			r.button.resize(wide - edge * 2, tall - 8, px)
			r.label.Position = UDim2.fromOffset(if small then 26 else 40, if small then 6 else 10)
			r.label.Size = UDim2.new(1, -60, 0, px * 1.25)
			r.note.TextSize = if small then 24 else 27
			r.note.Position = UDim2.fromOffset(if small then 28 else 42, (if small then 6 else 10) + px * 1.25)
			r.note.Size = UDim2.new(1, -60, 0, if small then 32 else 38)
		end
	end

	local function words()
		local d = Focus.device()
		hint.Text = if d == "Touch" then "Touch the line you mean" elseif d == "Gamepad" then "Up and down, then A" else "1 or 2, or W and S, then E"
	end
	Focus.onDevice(words)

	local function selected(): number?
		for i, r in rows do
			if GuiService.SelectedObject == r.button.root then
				return i
			end
		end
		return nil
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, _handled: boolean)
		if not answer or #rows == 0 or UserInputService:GetFocusedTextBox() then
			return
		end
		local key = input.KeyCode
		if key == Enum.KeyCode.W or key == Enum.KeyCode.S then
			local now = selected()
			local step = if key == Enum.KeyCode.S then 1 else -1
			local to = if now then (now - 1 + step) % #rows + 1 elseif step > 0 then 1 else #rows
			GuiService.SelectedObject = rows[to].button.root
		elseif key == Enum.KeyCode.E or key == Enum.KeyCode.Space then
			local now = selected()
			if now then
				Button.sound("ui_press")
				pick(rows[now].id)
			end
		elseif key == Enum.KeyCode.One or key == Enum.KeyCode.Two then
			local row = rows[if key == Enum.KeyCode.One then 1 else 2]
			if row then
				Button.sound("ui_press")
				pick(row.id)
			end
		end
	end)

	return {
		open = function(choices: { Types.TalkChoice }, picked: (string) -> ())
			for _, r in rows do
				r.button.root:Destroy()
			end
			table.clear(rows)
			local chain: { Button.Button } = {}
			for _, c in choices do
				local id = c.id
				local b = Button.option(inner, id, c.text, function()
					pick(id)
				end, { left = true })
				b.root.ZIndex = 4
				local note = Theme.text(b.root, { name = "Note", text = c.note, color = C.BoneFaint, face = Theme.Face.BodyItalic, z = 4 })
				table.insert(chain, b)
				table.insert(rows, { id = id, button = b, label = b.root:FindFirstChild("Label") :: TextLabel, note = note })
			end
			Button.chain(chain)
			for _, r in rows do
				r.button.onFocus = function()
					for _, other in rows do
						other.note.TextColor3 = if other == r then C.BoneDim else C.BoneFaint
					end
				end
			end
			answer = picked
			openedAt = os.clock()
			words()
			place()
			Theme.show(group, true, 0.5)
			local top = rows[1]
			if top then
				task.delay(DEAF, function()
					if answer == picked and rows[1] == top then
						Focus.enter(top.button.root)
					end
				end)
			end
		end,
		close = function()
			answer = nil
			if group.Visible then
				Focus.leave()
				Theme.show(group, false, 0.35)
			end
		end,
		isOpen = function()
			return answer ~= nil
		end,
		layout = function(v: Theme.View)
			view = v
			place()
		end,
	}
end

return Choice
