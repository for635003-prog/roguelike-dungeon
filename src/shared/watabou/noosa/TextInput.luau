-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/noosa/TextInput.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- "essentially contains a libGDX text input field, plus a PD-rendered background". The libGDX
-- Stage, Container and TextField (or TextArea) become one text field the platform makes:
-- Game.platform:newTextField(multiline, size) (a TextBox over the game on Roblox,
-- src/client/Platform/TextField.luau). Without one (tests, a platform with no text entry) it is
-- TextInput.MemoryField, a field in memory with libGDX's text, cursor, selection and max length.
-- A field has: setText, getText, setMaxLength, getCursorPosition, setCursorPosition, getSelection,
-- selectAll, copy, cut, setBounds(x, y, w, h) (device pixels, top-left, y down), setVisible,
-- dispose, and calls its `onChange()` when the text changes and its `onEnter()` when enter is
-- typed in a single-line field (libGDX's ChangeListener and TextFieldListener).
--
-- Gdx.app.getClipboard() is TextInput.clipboard(): the platform's clipboard
-- (Game.platform.clipboard) or one in memory. Roblox gives a game no access to the system
-- clipboard; its TextBox copies and pastes on its own while focused.
--
-- Field names: `textField` is the platform's field; Component's `width`/`height` are
-- `_width`/`_height` (docs/PORTING.md section 9). The Stage's input processor is not added to the
-- InputHandler: a focused TextBox already keeps its keys from the game (Roblox marks them
-- processed, and the input adapter drops those).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Component = J.Component
local TextInput = Class.new("com.watabou.noosa.TextInput", Component)

-- ---------- the clipboard ----------

local memoryClipboard = { contents = nil :: string? }
function memoryClipboard.hasContents(self: any): boolean
	return self.contents ~= nil and self.contents ~= ""
end
function memoryClipboard.getContents(self: any): string?
	return self.contents
end
function memoryClipboard.setContents(self: any, s: string?)
	self.contents = s
end

function TextInput.clipboard(): any
	local platform = J.Game.platform
	if platform ~= nil and platform.clipboard ~= nil then
		return platform.clipboard
	end
	return memoryClipboard
end

-- ---------- a text field in memory (libGDX's TextField without drawing) ----------

local MemoryField = {}
MemoryField.__index = MemoryField
TextInput.MemoryField = MemoryField

function MemoryField.new(multiline: boolean, size: number): any
	return setmetatable({
		multiline = multiline,
		size = size,
		text = "",
		cursor = 0,
		selStart = 0,
		hasSelection = false,
		maxLength = 0,
		visible = true,
		bounds = { 0, 0, 0, 0 },
		onChange = nil,
		onEnter = nil,
	}, MemoryField)
end

function MemoryField:changed(old: string)
	if self.text ~= old and self.onChange then
		self.onChange()
	end
end

-- libGDX's setText: the text as pasted into an empty field, so the max length holds
function MemoryField:setText(text: string)
	local old = self.text
	if self.maxLength > 0 and utf8.len(text) and (utf8.len(text) :: number) > self.maxLength then
		text = string.sub(text, 1, (utf8.offset(text, self.maxLength + 1) :: number) - 1)
	end
	self.text = text
	self.cursor = utf8.len(text) or #text
	self.hasSelection = false
	self:changed(old)
end

function MemoryField:getText(): string
	return self.text
end

function MemoryField:setMaxLength(n: number)
	self.maxLength = n
end

function MemoryField:getCursorPosition(): number
	return self.cursor
end

function MemoryField:setCursorPosition(i: number)
	self.cursor = i
	self.hasSelection = false
end

local function cut(s: string, from: number, to: number): string
	local a = utf8.offset(s, from + 1) or (#s + 1)
	local b = utf8.offset(s, to + 1) or (#s + 1)
	return string.sub(s, a, b - 1)
end

function MemoryField:getSelection(): string
	if not self.hasSelection then
		return ""
	end
	return cut(self.text, math.min(self.selStart, self.cursor), math.max(self.selStart, self.cursor))
end

function MemoryField:selectAll()
	self.selStart = 0
	self.cursor = utf8.len(self.text) or #self.text
	self.hasSelection = true
end

function MemoryField:copy()
	if self.hasSelection then
		TextInput.clipboard():setContents(self:getSelection())
	end
	if self.onClipboard then
		self.onClipboard()
	end
end

function MemoryField:cut()
	if self.hasSelection then
		local old = self.text
		local a, b = math.min(self.selStart, self.cursor), math.max(self.selStart, self.cursor)
		TextInput.clipboard():setContents(self:getSelection())
		self.text = cut(old, 0, a) .. cut(old, b, utf8.len(old) or #old)
		self.cursor = a
		self.hasSelection = false
		self:changed(old)
	end
	if self.onClipboard then
		self.onClipboard()
	end
end

-- typing, as a key typed into the focused field (the specs' keyboard)
function MemoryField:type(s: string)
	for _, c in utf8.codes(s) do
		if c == 13 or c == 10 then
			if not self.multiline then
				if self.onEnter then
					self.onEnter()
				end
				continue
			end
		end
		local old = self.text
		local n = utf8.len(old) or #old
		if self.maxLength == 0 or n < self.maxLength then
			self.text = cut(old, 0, self.cursor) .. utf8.char(c) .. cut(old, self.cursor, n)
			self.cursor += 1
			self:changed(old)
		end
	end
end

function MemoryField:setBounds(x: number, y: number, w: number, h: number)
	self.bounds = { x, y, w, h }
end

function MemoryField:setVisible(v: boolean)
	self.visible = v
end

function MemoryField:dispose() end

-- ---------- TextInput ----------

function TextInput:init(bg: any, multiline: boolean, size: number)
	Component.init(self)
	self.bg = bg
	self:add(bg)

	local platform = J.Game.platform
	-- the stage, its container and the TextField (TextArea when multiline), with the skin's style
	-- and the platform's font of this size
	local field
	if platform ~= nil and platform.newTextField ~= nil then
		field = platform:newTextField(multiline, size)
	else
		field = MemoryField.new(multiline, size)
	end
	self.textField = field
	-- the overridden cut() and copy()
	field.onClipboard = function()
		self:onClipBoardUpdate()
	end

	-- the ChangeListener (it also swaps the font for the text's script; the platform's field shows
	-- any text)
	field.onChange = function()
		self:onChanged()
	end

	if not multiline then
		field.onEnter = function()
			self:enterPressed()
		end
	end

	if field.focus then
		field:focus()
	end
	if platform ~= nil then
		platform:setOnscreenKeyboardVisible(true, multiline)
	end
end

function TextInput:enterPressed()
	--fires any time enter is pressed, do nothing by default
end

function TextInput:onChanged()
	--fires any time the text box is changed, do nothing by default
end

function TextInput:onClipBoardUpdate()
	--fires any time the clipboard is updated via cut or copy, do nothing by default
end

function TextInput:setText(text: string)
	self.textField:setText(text)
	self.textField:setCursorPosition(utf8.len(self.textField:getText()) or #self.textField:getText())
end

function TextInput:setMaxLength(maxLength: number)
	self.textField:setMaxLength(maxLength)
end

function TextInput:getText(): string
	return self.textField:getText()
end

function TextInput:copyToClipboard()
	if self.textField:getSelection() == "" then
		self.textField:selectAll()
	end

	self.textField:copy()
end

function TextInput:pasteFromClipboard()
	local clipboard = TextInput.clipboard()
	local contents = clipboard:getContents()
	if contents == nil then
		return
	end

	if self.textField:getSelection() ~= "" then
		--just use cut, but override clipboard
		self.textField:cut()
		clipboard:setContents(contents)
	end

	local existing = self.textField:getText()
	local cursorIdx = self.textField:getCursorPosition()

	local head = string.sub(existing, 1, (utf8.offset(existing, cursorIdx + 1) or (#existing + 1)) - 1)
	local tail = string.sub(existing, #head + 1)
	self.textField:setText(head .. contents .. tail)
	self.textField:setCursorPosition(cursorIdx + (utf8.len(contents) or #contents))
end

function TextInput:layout()
	Component.layout(self)

	local contX = self.x
	local contY = self.y
	local contW = self._width
	local contH = self._height

	local bg = self.bg
	if bg ~= nil then
		bg.x = self.x
		bg.y = self.y
		bg:size(self._width, self._height)

		contX += bg:marginLeft()
		contY += bg:marginTop()
		contW -= bg:marginHor()
		contH -= bg:marginVer()
	end

	local zoom = J.Camera.main:zoom()
	local c = self:camera()
	if c ~= nil then
		zoom = c:zoom()
		local p = c:cameraToScreen(contX, contY)
		contX = p.x / zoom
		contY = p.y / zoom
	end

	-- container.align(topLeft), at (contX*zoom, Game.height - contY*zoom) in libGDX's y-up pixels:
	-- the field's top-left corner, here in y-down pixels
	self.textField:setBounds(contX * zoom, contY * zoom, contW * zoom, contH * zoom)
end

function TextInput:update()
	Component.update(self)
	-- stage.act(Game.elapsed); the platform's field is shown while this is
	self.textField:setVisible(self:isVisible())
end

function TextInput:destroy()
	Component.destroy(self)
	if self.textField ~= nil then
		self.textField:dispose()
		local platform = J.Game.platform
		if platform ~= nil then
			platform:setOnscreenKeyboardVisible(false, false)
			if not J.DeviceCompat.isDesktop() then
				platform:updateSystemUI()
			end
		end
		self.textField = nil
	end
end

return TextInput
