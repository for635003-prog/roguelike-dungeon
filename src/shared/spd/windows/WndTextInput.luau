-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/windows/WndTextInput.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The original's anonymous TextInput and RedButtons are instances with their methods assigned.
-- Gdx.app.getClipboard() is TextInput.clipboard() (see TextInput). onSelect is overridden by
-- callers: assign it on the window, or make it with Class.makeWith.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Window = J.Window
local WndTextInput = Class.new("com.shatteredpixel.shatteredpixeldungeon.windows.WndTextInput", Window)

local WIDTH = 135
local W_LAND_EXTRA = 220 --extra width is sometimes used in landscape
local MARGIN = 1
local BUTTON_HEIGHT = 16

function WndTextInput:init(
	title: string?,
	body: string?,
	initialValue: string?,
	maxLength: number,
	multiLine: boolean,
	posTxt: string,
	negTxt: string?
)
	Window.init(self)
	self.textBox = nil
	self.btnCopy = nil
	self.btnPaste = nil

	local PixelScene, Game, PointerEvent = J.PixelScene, J.Game, J.PointerEvent
	local TextInput, RedButton, Icons = J.TextInput, J.RedButton, J.Icons

	local width
	if PixelScene.landscape() and (multiLine or body ~= nil) then
		width = W_LAND_EXTRA --more space for landscape users
	else
		width = WIDTH
	end

	local pos = 2

	if title ~= nil then
		local txtTitle = PixelScene.renderTextBlock(title, 9)
		txtTitle:maxWidth(width)
		txtTitle:hardlight(Window.TITLE_COLOR)
		txtTitle:setPos(f32((width - txtTitle:width()) / 2), 2)
		self:add(txtTitle)

		pos = f32(txtTitle:bottom() + 4 * MARGIN)
	end

	if body ~= nil then
		local txtBody = PixelScene.renderTextBlock(body, 6)
		txtBody:maxWidth(width)
		txtBody:setPos(0, pos)
		self:add(txtBody)

		pos = f32(txtBody:bottom() + 2 * MARGIN)
	end

	local textSize = Jm.toInt(PixelScene.uiCamera:zoom()) * (if multiLine then 6 else 9)
	local textBox = Class.make(TextInput, J.Chrome.get(J.Chrome.Type.TOAST_WHITE), multiLine, textSize)
	textBox.enterPressed = function(tb: any)
		--triggers positive action on enter pressed, only with non-multiline though.
		self:onSelect(true, tb:getText())
		self:hide()
	end
	textBox.onChanged = function(tb: any)
		TextInput.onChanged(tb)
		if self.btnCopy ~= nil then
			self.btnCopy:enable(tb:getText() ~= "")
		end
	end
	textBox.onClipBoardUpdate = function(tb: any)
		TextInput.onClipBoardUpdate(tb)
		self.btnPaste:enable(TextInput.clipboard():hasContents())
	end
	self.textBox = textBox
	if initialValue ~= nil then
		textBox:setText(initialValue)
	end
	textBox:setMaxLength(maxLength)

	--sets different height depending on whether this is a single or multi line input.
	local inputHeight
	if multiLine then
		inputHeight = 64 --~8 lines of text
	else
		inputHeight = 16
	end

	local textBoxWidth = width - 3 * MARGIN - BUTTON_HEIGHT

	self:add(textBox)
	textBox:setRect(MARGIN, pos, textBoxWidth, inputHeight)

	local function keepKeyboard(button: any)
		button.onPointerDown = function(b: any)
			RedButton.onPointerDown(b)
			PointerEvent.clearKeyboardThisPress = false
		end
		button.onPointerUp = function(b: any)
			RedButton.onPointerUp(b)
			PointerEvent.clearKeyboardThisPress = false
		end
	end

	local btnCopy = Class.make(RedButton, "")
	keepKeyboard(btnCopy)
	btnCopy.onClick = function(b: any)
		RedButton.onClick(b)
		textBox:copyToClipboard()
	end
	self.btnCopy = btnCopy
	btnCopy:icon(Icons.COPY:get())
	btnCopy:enable(textBox:getText() ~= "")
	self:add(btnCopy)

	local btnPaste = Class.make(RedButton, "")
	keepKeyboard(btnPaste)
	btnPaste.onClick = function(b: any)
		RedButton.onClick(b)
		if TextInput.clipboard():hasContents() then
			textBox:pasteFromClipboard()
		else
			b:enable(false)
		end
	end
	self.btnPaste = btnPaste
	btnPaste:icon(Icons.PASTE:get())
	btnPaste:enable(TextInput.clipboard():hasContents())
	self:add(btnPaste)

	btnCopy:setRect(textBoxWidth + 2 * MARGIN, pos, BUTTON_HEIGHT, BUTTON_HEIGHT)
	btnPaste:setRect(textBoxWidth + 2 * MARGIN, btnCopy:bottom() + MARGIN, BUTTON_HEIGHT, BUTTON_HEIGHT)

	pos = f32(pos + inputHeight + MARGIN)

	local positiveBtn = Class.make(RedButton, posTxt)
	positiveBtn.onClick = function(_b: any)
		self:onSelect(true, textBox:getText())
		self:hide()
	end

	local negativeBtn
	if negTxt ~= nil then
		negativeBtn = Class.make(RedButton, negTxt)
		negativeBtn.onClick = function(_b: any)
			self:onSelect(false, textBox:getText())
			self:hide()
		end
	else
		negativeBtn = nil
	end

	local btnWidth = if multiLine then width - 2 * MARGIN else textBoxWidth
	if negTxt ~= nil then
		positiveBtn:setRect(MARGIN, pos, f32((btnWidth - MARGIN) / 2), BUTTON_HEIGHT)
		self:add(positiveBtn)
		negativeBtn:setRect(positiveBtn:right() + MARGIN, pos, f32((btnWidth - MARGIN) / 2), BUTTON_HEIGHT)
		self:add(negativeBtn)
	else
		positiveBtn:setRect(MARGIN, pos, btnWidth, BUTTON_HEIGHT)
		self:add(positiveBtn)
	end

	pos = f32(pos + BUTTON_HEIGHT)

	--need to resize first before laying out the text box, as it depends on the window's camera
	self:resize(width, Jm.toInt(pos))

	--offset 50% up to give space for the soft keyboard
	if not J.DeviceCompat.hasHardKeyboard() then
		self:offset(0, -Jm.toInt(Game.height / (4 * self._camera:zoom())))
		self:boundOffsetWithMargin(0)
	end

	textBox:setRect(MARGIN, textBox:top(), textBoxWidth, inputHeight)

	PointerEvent.clearKeyboardThisPress = false
end

function WndTextInput:offset(xOffset: any, yOffset: number?)
	Window.offset(self, xOffset, yOffset)
	local textBox = self.textBox
	if textBox ~= nil then
		textBox:setRect(textBox:left(), textBox:top(), textBox:width(), textBox:height())
	end
end

function WndTextInput:onSelect(_positive: boolean, _text: string) end

function WndTextInput:onBackPressed()
	--Do nothing, prevents accidentally losing writing
end

return WndTextInput
