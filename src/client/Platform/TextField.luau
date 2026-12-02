-- The text field TextInput asks the platform for (issue #111): libGDX's scene2d TextField on Roblox,
-- a TextBox laid over the game where TextInput's layout puts it (in the presenter's root frame,
-- whose pixels are Game.width/height). Focusing it brings up the on-screen keyboard on phones.
-- The text is drawn by Roblox (the skin's black, in a Roblox font at TextInput's size), not baked
-- like the game's own text. A focused TextBox keeps its keys from the game: Roblox marks them
-- processed and the input adapter (Input.luau) passes those over.
--
-- The field's API is TextInput.MemoryField's (src/shared/watabou/noosa/TextInput.luau).

local TextField = {}
TextField.__index = TextField

-- new(root, multiline, size)
function TextField.new(root: GuiObject, multiline: boolean, size: number): any
	local box = Instance.new("TextBox")
	box.Name = "TextInput"
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.ClearTextOnFocus = false
	-- what the player types is never translated (issue #143; the GUI root has it off too)
	box.AutoLocalize = false
	box.MultiLine = multiline
	box.TextWrapped = multiline
	box.TextColor3 = Color3.new(0, 0, 0)
	box.Font = Enum.Font.Arcade
	box.TextSize = size
	box.TextXAlignment = if multiline then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	box.TextYAlignment = if multiline then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
	box.Text = ""
	-- above every label the presenter draws
	box.ZIndex = 1000000
	box.Parent = root
	local self = setmetatable({
		box = box,
		multiline = multiline,
		maxLength = 0,
		onChange = nil,
		onEnter = nil,
		onClipboard = nil,
		lastText = "",
	}, TextField)
	self.changed = box:GetPropertyChangedSignal("Text"):Connect(function()
		local text = box.Text
		if self.maxLength > 0 and (utf8.len(text) or 0) > self.maxLength then
			text = string.sub(text, 1, (utf8.offset(text, self.maxLength + 1) :: number) - 1)
			box.Text = text
			return
		end
		if text ~= self.lastText then
			self.lastText = text
			if self.onChange then
				self.onChange()
			end
		end
	end)
	self.focusLost = box.FocusLost:Connect(function(enterPressed: boolean)
		if enterPressed and not multiline and self.onEnter then
			self.onEnter()
		end
	end)
	return self
end

function TextField:setText(text: string)
	if self.maxLength > 0 and (utf8.len(text) or 0) > self.maxLength then
		text = string.sub(text, 1, (utf8.offset(text, self.maxLength + 1) :: number) - 1)
	end
	self.box.Text = text
end

function TextField:getText(): string
	return self.box.Text
end

function TextField:setMaxLength(n: number)
	self.maxLength = n
end

function TextField:getCursorPosition(): number
	local p = self.box.CursorPosition
	return if p < 1 then utf8.len(self.box.Text) or 0 else p - 1
end

function TextField:setCursorPosition(i: number)
	self.box.CursorPosition = i + 1
	self.box.SelectionStart = -1
end

function TextField:getSelection(): string
	local a, b = self.box.SelectionStart, self.box.CursorPosition
	if a < 1 or b < 1 or a == b then
		return ""
	end
	local from, to = math.min(a, b), math.max(a, b)
	local text = self.box.Text
	local i = utf8.offset(text, from) or (#text + 1)
	local j = utf8.offset(text, to) or (#text + 1)
	return string.sub(text, i, j - 1)
end

function TextField:selectAll()
	self.box.SelectionStart = 1
	self.box.CursorPosition = (utf8.len(self.box.Text) or 0) + 1
end

-- Roblox gives a game no access to the system clipboard: the platform's clipboard (memory) holds
-- what the window's copy button copies; Ctrl+C in the focused box uses the system's
function TextField:copy()
	local platform = self.platform
	local s = self:getSelection()
	if s ~= "" and platform and platform.clipboard then
		platform.clipboard:setContents(s)
	end
	if self.onClipboard then
		self.onClipboard()
	end
end

function TextField:cut()
	local s = self:getSelection()
	if s ~= "" then
		self:copy()
		local a, b = self.box.SelectionStart, self.box.CursorPosition
		local from, to = math.min(a, b), math.max(a, b)
		local text = self.box.Text
		local i = utf8.offset(text, from) or (#text + 1)
		local j = utf8.offset(text, to) or (#text + 1)
		self.box.Text = string.sub(text, 1, i - 1) .. string.sub(text, j)
		self.box.CursorPosition = from
		self.box.SelectionStart = -1
	end
end

function TextField:setBounds(x: number, y: number, w: number, h: number)
	self.box.Position = UDim2.fromOffset(x, y)
	self.box.Size = UDim2.fromOffset(w, h)
end

function TextField:setVisible(v: boolean)
	self.box.Visible = v
end

function TextField:focus()
	self.box:CaptureFocus()
end

function TextField:release()
	self.box:ReleaseFocus()
end

function TextField:dispose()
	self.changed:Disconnect()
	self.focusLost:Disconnect()
	self.box:Destroy()
end

return TextField
