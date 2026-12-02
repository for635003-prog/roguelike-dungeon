-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/DangerIndicator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- WndKeyBindings is the windows package's: its text is asked for by the full key
-- (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Tag = J.Tag
local DangerIndicator = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.DangerIndicator", Tag)

DangerIndicator.COLOR = 0xC03838

DangerIndicator.HEIGHT = 16

function DangerIndicator:init()
	Tag.init(self, DangerIndicator.COLOR)
	self.enemyIndex = 0
	self.lastNumber = -1

	self:setSize(Tag.SIZE, DangerIndicator.HEIGHT)

	self.visible = false
end

function DangerIndicator:keyAction(): any
	return J.SPDAction.CYCLE
end

function DangerIndicator:createChildren()
	Tag.createChildren(self)

	self.number = Class.make(J.BitmapText, J.PixelScene.pixelFont)
	self:add(self.number)

	local Icons = J.Icons
	self.icon = Icons.get(Icons.SKULL)
	self:add(self.icon)
end

function DangerIndicator:layout()
	Tag.layout(self)

	local icon = self.icon
	icon.x = self:left() + 14
	icon.y = self.y + (self._height - icon._height) / 2

	self:placeNumber()
end

function DangerIndicator:placeNumber()
	local number = self.number
	number.x = self:left() + 13 - number:width()
	number.y = self.y + (self._height - number:baseLine()) / 2
	J.PixelScene.align(number)
end

function DangerIndicator:update()
	local hero = J.Dungeon.hero
	if hero:isAlive() then
		local v = hero:visibleEnemies()
		if v ~= self.lastNumber then
			self.lastNumber = v
			self.visible = self.lastNumber > 0
			if self.visible then
				self.number:text(tostring(self.lastNumber))
				self.number:measure()
				self:placeNumber()

				self:flash()
			end
		end
	else
		self.visible = false
	end

	Tag.update(self)
end

function DangerIndicator:onPointerDown()
	self:brightnessWithColor(1.5)
end

function DangerIndicator:onPointerUp()
	self:brightnessWithColor(1)
end

function DangerIndicator:onClick()
	Tag.onClick(self)
	local hero = J.Dungeon.hero
	if hero:visibleEnemies() > 0 then
		self.enemyIndex += 1
		local target = hero:visibleEnemy(self.enemyIndex)

		J.QuickSlotButton.target(target)
		if hero:canAttack(target) then
			J.AttackIndicator.target(target)
		end

		if hero.curAction == nil and target.sprite ~= nil then
			J.Camera.main:panFollow(target.sprite, 5)
		end
	end
end

function DangerIndicator:hoverText(): string?
	local Messages = J.Messages
	return Messages.titleCase(Messages.get(J.WndKeyBindings, "tag_danger"))
end

return DangerIndicator
