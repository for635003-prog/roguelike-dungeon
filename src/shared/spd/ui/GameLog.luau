-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/GameLog.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The log listens to GLog.update (Signal.Listener<String>: onSignal). The static lists `entries`
-- and `textsToAdd` outlive the log, as in the original; `synchronized` disappears. The unused
-- PUNCTUATION pattern is left out.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Component = J.Component
local GameLog = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.GameLog", Component)

local MAX_LINES = 3
GameLog.MAX_LINES = MAX_LINES

local Entry = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.GameLog$Entry")
GameLog.Entry = Entry

function Entry:init(text: string, color: number)
	self.text = text
	self.color = color
end

local entries: any = nil
local textsToAdd: any = nil

function GameLog.__clinit()
	entries = Class.make(J.ArrayList)
	textsToAdd = Class.make(J.ArrayList)
end

function GameLog:init()
	self.lastEntry = nil
	self.lastColor = 0
	Component.init(self)
	J.GLog.update:replace(self)
	self:recreateLines()
end

function GameLog:update()
	if not textsToAdd:isEmpty() then
		local SPDSettings, GLog, CharSprite, PixelScene = J.SPDSettings, J.GLog, J.CharSprite, J.PixelScene
		local maxLines = if SPDSettings.interfaceSize() > 0 then 5 else 3
		for _, text in textsToAdd do
			if self.length ~= entries:size() then
				self:clear()
				self:recreateLines()
			end

			if text == GLog.NEW_LINE then
				self.lastEntry = nil
				continue
			end

			local color = CharSprite.DEFAULT
			if string.sub(text, 1, #GLog.POSITIVE) == GLog.POSITIVE then
				text = string.sub(text, #GLog.POSITIVE + 1)
				color = CharSprite.POSITIVE
			elseif string.sub(text, 1, #GLog.NEGATIVE) == GLog.NEGATIVE then
				text = string.sub(text, #GLog.NEGATIVE + 1)
				color = CharSprite.NEGATIVE
			elseif string.sub(text, 1, #GLog.WARNING) == GLog.WARNING then
				text = string.sub(text, #GLog.WARNING + 1)
				color = CharSprite.WARNING
			elseif string.sub(text, 1, #GLog.HIGHLIGHT) == GLog.HIGHLIGHT then
				text = string.sub(text, #GLog.HIGHLIGHT + 1)
				color = CharSprite.NEUTRAL
			end

			local lastEntry = self.lastEntry
			if lastEntry ~= nil and color == self.lastColor and lastEntry.nLines < maxLines then
				local lastMessage = lastEntry:text()
				lastEntry:text(if #lastMessage == 0 then text else lastMessage .. " " .. text)

				entries:get(entries:size() - 1).text = lastEntry:text()
			else
				lastEntry = PixelScene.renderTextBlock(text, 6)
				self.lastEntry = lastEntry
				lastEntry:hardlight(color)
				self.lastColor = color
				self:add(lastEntry)

				entries:add(Class.make(Entry, text, color))
			end

			if self.length > 0 then
				local nLines
				repeat
					nLines = 0
					for i = 0, self.length - 2 do
						nLines += self.members:get(i).nLines
					end

					if nLines > maxLines then
						local r = self.members:get(0)
						self:remove(r)
						r:destroy()

						entries:removeAt(0)
					end
				until not (nLines > maxLines)

				if entries:isEmpty() then
					self.lastEntry = nil
				end
			end
		end

		self:layout()
		textsToAdd:clear()
	end
	Component.update(self)
end

function GameLog:recreateLines()
	local PixelScene = J.PixelScene
	for _, entry in entries do
		self.lastEntry = PixelScene.renderTextBlock(entry.text, 6)
		self.lastColor = entry.color
		self.lastEntry:hardlight(self.lastColor)
		self:add(self.lastEntry)
	end
end

function GameLog:newLine()
	self.lastEntry = nil
end

function GameLog:onSignal(text: string): boolean
	textsToAdd:add(text)
	return false
end

function GameLog:layout()
	local pos = self.y
	for i = self.length - 1, 0, -1 do
		local entry = self.members:get(i)
		entry:setHightlighting(false)
		entry:maxWidth(J.Jm.toInt(self._width))
		entry:setPos(self.x, pos - entry:height())
		pos -= entry:height() + 2
	end
end

function GameLog.wipe()
	entries:clear()
	textsToAdd:clear()
end

return GameLog
