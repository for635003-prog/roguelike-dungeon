-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/ResumeIndicator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- WndKeyBindings is the windows package's: its text is asked for by the full key
-- (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Tag = J.Tag
local ResumeIndicator = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ResumeIndicator", Tag)

function ResumeIndicator:init()
	Tag.init(self, 0xA3A695)

	self:setSize(Tag.SIZE, Tag.SIZE)

	self.visible = false
end

function ResumeIndicator:keyAction(): any
	return J.SPDAction.TAG_RESUME
end

function ResumeIndicator:createChildren()
	Tag.createChildren(self)

	local Icons = J.Icons
	self.icon = Icons.get(Icons.ARROW)
	self:add(self.icon)
end

function ResumeIndicator:layout()
	Tag.layout(self)

	local icon, SIZE = self.icon, Tag.SIZE
	if not self.flipped then
		icon.x = self.x + (SIZE - icon:width()) / 2 + 1
	else
		icon.x = self.x + self._width - (SIZE + icon:width()) / 2 - 1
	end
	icon.y = self.y + (self._height - icon._height) / 2
	J.PixelScene.align(icon)
end

function ResumeIndicator:onPointerDown()
	if J.Dungeon.hero._ready then
		self:brightnessWithColor(1.5)
	end
end

function ResumeIndicator:onPointerUp()
	if J.Dungeon.hero._ready then
		self:brightnessWithColor(1)
	end
end

function ResumeIndicator:onClick()
	Tag.onClick(self)
	local hero = J.Dungeon.hero
	if hero._ready then
		hero:resume()
	end
end

function ResumeIndicator:hoverText(): string?
	local Messages = J.Messages
	return Messages.titleCase(Messages.get(J.WndKeyBindings, "tag_resume"))
end

function ResumeIndicator:update()
	local hero = J.Dungeon.hero
	if not hero:isAlive() then
		self.visible = false
	elseif self.visible ~= (hero.lastAction ~= nil) then
		self.visible = hero.lastAction ~= nil
		if self.visible then
			self:flash()
		end
	end
	Tag.update(self)
end

return ResumeIndicator
