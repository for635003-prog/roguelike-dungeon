-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/ActionIndicator.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The nested interface Action is `ActionIndicator.Action`, a Class.interface with its default
-- methods (Class.implements copies them onto an implementing class). The static fields `action`
-- and `instance` are fields of the class. `clearAction()` and `clearAction(Action)` are one.
-- `synchronized` disappears (docs/PORTING.md section 7).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Tag = J.Tag
local ActionIndicator = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.ActionIndicator", Tag)

ActionIndicator.action = nil :: any
ActionIndicator.instance = nil :: any

local Action = Class.interface("com.shatteredpixel.shatteredpixeldungeon.ui.ActionIndicator$Action")
ActionIndicator.Action = Action

function Action:actionIcon(): number
	return J.HeroIcon.NONE
end

-- usually just a static icon, unless overridden
function Action:primaryVisual(): any
	return Class.make(J.HeroIcon, self)
end

-- a smaller visual on the bottom-right, usually a tiny icon or bitmap text
function Action:secondaryVisual(): any
	return nil -- no second visual by default
end

function ActionIndicator:init()
	self.primaryVis = nil
	self.secondVis = nil
	Tag.init(self, 0)
	self.needsRefresh = false

	ActionIndicator.instance = self

	self:setSize(Tag.SIZE, Tag.SIZE)
	self.visible = false
end

function ActionIndicator:keyAction(): any
	return J.SPDAction.TAG_ACTION
end

function ActionIndicator:destroy()
	Tag.destroy(self)
	ActionIndicator.instance = nil
end

function ActionIndicator:layout()
	Tag.layout(self)

	local primaryVis, secondVis = self.primaryVis, self.secondVis
	if primaryVis ~= nil then
		local PixelScene, SIZE = J.PixelScene, Tag.SIZE
		if not self.flipped then
			primaryVis.x = self.x + (SIZE - primaryVis:width()) / 2 + 1
		else
			primaryVis.x = self.x + self._width - (SIZE + primaryVis:width()) / 2 - 1
		end
		primaryVis.y = self.y + (self._height - primaryVis:height()) / 2
		PixelScene.align(primaryVis)
		if secondVis ~= nil then
			if secondVis:width() > 16 then
				secondVis.x = primaryVis:center().x - secondVis:width() / 2
			else
				secondVis.x = primaryVis:center().x + 8 - secondVis:width()
			end
			if Class.isA(secondVis, J.BitmapText) then
				-- need a special case here for text unfortunately
				secondVis.y = primaryVis:center().y + 8 - secondVis:baseLine()
			else
				secondVis.y = primaryVis:center().y + 8 - secondVis:height()
			end
			PixelScene.align(secondVis)
		end
	end
end

function ActionIndicator:update()
	Tag.update(self)

	local action = ActionIndicator.action
	if not self.visible and action ~= nil then
		self.visible = true
		self.needsRefresh = true
		self:flash()
	else
		self.visible = action ~= nil
	end

	if self.needsRefresh then
		if self.primaryVis ~= nil then
			self.primaryVis:destroy()
			self.primaryVis:killAndErase()
			self.primaryVis = nil
		end
		if self.secondVis ~= nil then
			self.secondVis:destroy()
			self.secondVis:killAndErase()
			self.secondVis = nil
		end
		if action ~= nil then
			self.primaryVis = action:primaryVisual()
			self:add(self.primaryVis)

			self.secondVis = action:secondaryVisual()
			if self.secondVis ~= nil then
				self:add(self.secondVis)
			end

			self:setColor(action:indicatorColor())
		end

		self:layout()
		self.needsRefresh = false
	end

	if not J.Dungeon.hero._ready then
		if self.primaryVis ~= nil then
			self.primaryVis:alpha(0.5)
		end
		if self.secondVis ~= nil then
			self.secondVis:alpha(0.5)
		end
	else
		if self.primaryVis ~= nil then
			self.primaryVis:alpha(1)
		end
		if self.secondVis ~= nil then
			self.secondVis:alpha(1)
		end
	end
end

function ActionIndicator:onPointerDown()
	if ActionIndicator.action ~= nil and J.Dungeon.hero._ready then
		self:brightnessWithColor(1.5)
	end
end

function ActionIndicator:onPointerUp()
	if ActionIndicator.action ~= nil and J.Dungeon.hero._ready then
		self:brightnessWithColor(1)
	end
end

function ActionIndicator:onClick()
	Tag.onClick(self)
	if ActionIndicator.action ~= nil and J.Dungeon.hero._ready then
		ActionIndicator.action:doAction()
	end
end

function ActionIndicator:hoverText(): string?
	local text = if ActionIndicator.action == nil then nil else ActionIndicator.action:actionName()
	if text ~= nil then
		return J.Messages.titleCase(text)
	else
		return nil
	end
end

function ActionIndicator.setAction(action: any)
	ActionIndicator.action = action
	ActionIndicator.refresh()
end

-- clearAction() and clearAction(Action)
function ActionIndicator.clearAction(action: any?)
	if action == nil or ActionIndicator.action == action then
		ActionIndicator.action = nil
	end
end

function ActionIndicator.refresh()
	if ActionIndicator.instance ~= nil then
		ActionIndicator.instance.needsRefresh = true
	end
end

return ActionIndicator
