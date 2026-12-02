-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/RenderedTextBlock.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Word-wrapped text: one RenderedText per token of Game.platform.splitforTextBlock, '_' and '**'
-- toggling the highlight colour. Fields that share their names with methods get a leading
-- underscore (docs/PORTING.md section 9): `_text`, `_tokens`, `_maxWidth`, `_zoom`; width and
-- height are Component's `_width`/`_height`. `text(String)`, `text(String, int)` and `text()` are one `text`, told apart by the
-- arguments; `setHightlighting(enabled[, color])` keeps the original's spelling.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Component = J.Component
local RenderedTextBlock = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.RenderedTextBlock", Component)

local SPACE: any = nil
local NEWLINE: any = nil

function RenderedTextBlock.__clinit()
	SPACE = Class.make(J.RenderedText)
	NEWLINE = Class.make(J.RenderedText)
end

RenderedTextBlock.LEFT_ALIGN = 1
RenderedTextBlock.CENTER_ALIGN = 2
RenderedTextBlock.RIGHT_ALIGN = 3

-- new RenderedTextBlock(int size) or (String text, int size)
function RenderedTextBlock:init(a: any, b: number?)
	Component.init(self)
	self._maxWidth = J.Jm.INT_MAX
	self.nLines = 0

	self._text = nil
	self._tokens = nil
	self.words = Class.make(J.ArrayList)
	self.multiline = false

	self.size = 0
	self._zoom = 0
	self.color = -1

	self.hightlightColor = J.Window.TITLE_COLOR
	self.highlightingEnabled = true

	self.alignment = RenderedTextBlock.LEFT_ALIGN

	-- set when Arabic characters are detected
	self.rightToLeft = false

	if b == nil then
		self.size = a
	else
		self.size = b
		self:text(a)
	end
end

-- text(String), text(String, int maxWidth), text()
function RenderedTextBlock:text(...: any): string?
	local n = select("#", ...)
	if n == 0 then
		return self._text
	end
	local text, maxWidth = ...
	if n >= 2 then
		self._maxWidth = maxWidth
		self.multiline = true
		self:text(text)
		return nil
	end

	-- we persist the text here before editing it for displaying
	self._text = text

	-- if text contains Arabic characters, we need to perform various conversions on it
	if text ~= nil and J.ArabicUtils.containsARChars(text) then
		self.rightToLeft = true
		text = J.ArabicUtils.convertTextBlockForDisplay(text)
	else
		self.rightToLeft = false
	end

	if text ~= nil and text ~= "" then
		-- if we're RTL we have to split on words because of word reversing
		self._tokens = J.Game.platform:splitforTextBlock(text, self.multiline or self.rightToLeft)

		self:build()
	end
	return nil
end

-- for manual text block splitting, a space between each word is assumed
-- tokens(String... words): the words as arguments or one array (WndSettings passes a String[])
function RenderedTextBlock:tokens(...: any)
	local words = ...
	if not J.JArray.isArray(words) then
		words = J.JArray.of(...)
	end
	local fullText = {}
	for _, word in words do
		table.insert(fullText, word)
	end
	self._text = table.concat(fullText)

	self._tokens = words
	self:build()
end

-- maxWidth(int) sets it and lays the text out again; maxWidth() reads it
function RenderedTextBlock:maxWidth(maxWidth: number?): number?
	if maxWidth == nil then
		return self._maxWidth
	end
	if self._maxWidth ~= maxWidth then
		self._maxWidth = maxWidth
		self.multiline = true
		self:text(self._text)
	end
	return nil
end

function RenderedTextBlock:build()
	if self._tokens == nil then
		return
	end

	self:clear()
	self.words = Class.make(J.ArrayList)
	local highlighting = false
	for _, str in self._tokens do
		-- if highlighting is enabled, '_' or '**' is used to toggle highlighting on or off
		-- the actual symbols are not rendered
		if (str == "_" or str == "**") and self.highlightingEnabled then
			highlighting = not highlighting
		elseif str == "\n" then
			self.words:add(NEWLINE)
		elseif str == " " then
			self.words:add(SPACE)
		else
			local word = Class.make(J.RenderedText, str, self.size, J.ArabicUtils.containsARChars(str))

			if highlighting then
				word:hardlight(self.hightlightColor)
			elseif self.color ~= -1 then
				word:hardlight(self.color)
			end
			word.scale:set(self._zoom)

			self.words:add(word)
			self:add(word)

			if self._height < word:height() then
				self._height = word:height()
			end
		end
	end
	self:layout()
end

function RenderedTextBlock:zoom(zoom: number)
	self._zoom = zoom
	for _, word in self.words do
		if word ~= nil then
			word.scale:set(zoom)
		end
	end
	self:layout()
end

function RenderedTextBlock:hardlight(color: number)
	self.color = color
	for _, word in self.words do
		if word ~= nil then
			word:hardlight(color)
		end
	end
end

function RenderedTextBlock:resetColor()
	self.color = -1
	for _, word in self.words do
		if word ~= nil then
			word:resetColor()
		end
	end
end

function RenderedTextBlock:alpha(value: number)
	for _, word in self.words do
		if word ~= nil then
			word:alpha(value)
		end
	end
end

-- setHightlighting(enabled) and setHightlighting(enabled, color)
function RenderedTextBlock:setHightlighting(enabled: boolean, color: number?)
	if color == nil then
		color = J.Window.TITLE_COLOR
	end
	if enabled ~= self.highlightingEnabled or color ~= self.hightlightColor then
		self.hightlightColor = color
		self.highlightingEnabled = enabled
		self:build()
	end
end

function RenderedTextBlock:invert()
	if self.words ~= nil then
		for _, word in self.words do
			if word ~= nil then
				word.ra = 0.77
				word.ga = 0.73
				word.ba = 0.62
				word.rm = -0.77
				word.gm = -0.73
				word.bm = -0.62
			end
		end
	end
end

function RenderedTextBlock:align(align: number)
	self.alignment = align
	self:layout()
end

function RenderedTextBlock:layout()
	Component.layout(self)
	local PixelScene = J.PixelScene
	local Messages, Languages = J.Messages, J.Languages
	local x = self.x
	local y = self.y
	local height = 0
	self.nLines = 1

	local lines = Class.make(J.ArrayList)
	local curLine = Class.make(J.ArrayList)
	lines:add(curLine)

	local words = self.words
	local size = words:size()
	local lang = Messages.lang()
	-- Chinese/Japanese always render every character separately without spaces however
	local grouped = lang ~= Languages.CHI_SMPL and lang ~= Languages.CHI_TRAD and lang ~= Languages.JAPANESE

	self._width = 0
	local i = 0
	while i < size do
		local word = words:get(i)
		if word == SPACE then
			x = f32(x + f32(1.667))
		elseif word == NEWLINE then
			-- newline
			y = f32(y + f32(height + 2))
			x = self.x
			self.nLines += 1
			curLine = Class.make(J.ArrayList)
			lines:add(curLine)
		else
			if word:height() > height then
				height = word:height()
			end

			local fullWidth = f32(word:width())
			local j = i + 1

			-- this is so that words split only by highlighting are still grouped in layout
			while grouped and j < size and words:get(j) ~= SPACE and words:get(j) ~= NEWLINE do
				fullWidth = f32(fullWidth + f32(f32(words:get(j):width()) - f32(0.667)))
				j += 1
			end

			if f32(f32(f32(x - self.x) + fullWidth) - f32(0.001)) > self._maxWidth and not curLine:isEmpty() then
				y = f32(y + f32(height + 2))
				x = self.x
				self.nLines += 1
				curLine = Class.make(J.ArrayList)
				lines:add(curLine)
			end

			word.x = x
			word.y = y
			PixelScene.align(word)
			x = f32(x + f32(word:width()))
			curLine:add(word)

			if f32(x - self.x) > self._width then
				self._width = f32(x - self.x)
			end

			-- Note that spacing currently doesn't factor in halfwidth and fullwidth characters
			-- (e.g. Ideographic full stop)
			x = f32(x - f32(0.667))
		end
		i += 1
	end
	self._height = f32(f32(y - self.y) + height)

	if self.alignment ~= RenderedTextBlock.LEFT_ALIGN then
		for _, line in lines do
			if line:size() == 0 then
				continue
			end
			local last = line:get(line:size() - 1)
			-- in Java's floats: a centred word can land on half a device pixel, which align() rounds
			local lineWidth = f32(f32(f32(last:width()) + last.x) - self.x)
			if self.alignment == RenderedTextBlock.CENTER_ALIGN then
				for _, text in line do
					text.x = f32(text.x + f32(f32(self:width() - lineWidth) / 2))
					PixelScene.align(text)
				end
			elseif self.alignment == RenderedTextBlock.RIGHT_ALIGN then
				for _, text in line do
					text.x = f32(text.x + f32(self:width() - lineWidth))
					PixelScene.align(text)
				end
			end
		end
	end

	if self.rightToLeft then
		for _, line in lines do
			for _, text in line do
				local ofs = text.x - self.x
				text.x = self.x + self:width() - ofs - text:width()
				PixelScene.align(text)
			end
		end
	end
end

return RenderedTextBlock
