-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/ui/BadgesList.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The private inner class ListItem is `BadgesList.ListItem` (marked inner, never saved). ScrollPane's
-- field `content` is `_content`; Component's `width`/`height` fields are `_width`/`_height`.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local ScrollPane = J.ScrollPane
local Component = J.Component
local BadgesList = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.BadgesList", ScrollPane)

local ListItem = Class.new("com.shatteredpixel.shatteredpixeldungeon.ui.BadgesList$ListItem", Component)
Class.inner(ListItem)
BadgesList.ListItem = ListItem

ListItem.HEIGHT = 18

function BadgesList:init(global: boolean)
	ScrollPane.init(self, Class.make(Component))
	self.items = Class.make(J.ArrayList)

	local Badges = J.Badges
	for _, badge in Badges.filterReplacedBadges(global) do
		if badge.type == Badges.BadgeType.HIDDEN then
			continue
		end

		local item = Class.make(ListItem, badge)
		self._content:add(item)
		self.items:add(item)
	end
end

function BadgesList:layout()
	local pos = 0

	local size = self.items:size()
	for i = 0, size - 1 do
		self.items:get(i):setRect(0, pos, self._width, ListItem.HEIGHT)
		pos += ListItem.HEIGHT
	end

	self._content:setSize(self._width, pos)

	ScrollPane.layout(self)
end

function BadgesList:onClick(x: number, y: number)
	local size = self.items:size()
	for i = 0, size - 1 do
		if self.items:get(i):onClick(x, y) then
			break
		end
	end
end

-- ---------- ListItem ----------

function ListItem:init(badge: any)
	Component.init(self)

	self.badge = badge
	self.icon:copy(J.BadgeBanner.image(badge.image))
	self.label:text(badge:title())
end

function ListItem:createChildren()
	self.icon = Class.make(J.Image)
	self:add(self.icon)

	self.label = J.PixelScene.renderTextBlock(6)
	self:add(self.label)
end

function ListItem:layout()
	local PixelScene = J.PixelScene
	local icon, label = self.icon, self.label
	icon.x = self.x
	icon.y = self.y + (self._height - icon._height) / 2
	PixelScene.align(icon)

	label:setPos(icon.x + icon._width + 2, self.y + (self._height - label:height()) / 2)
	PixelScene.align(label)
end

function ListItem:onClick(x: number, y: number): boolean
	if self:inside(x, y) then
		J.Sample.INSTANCE:play(J.Assets.Sounds.CLICK, 0.7, 0.7, 1.2)
		J.Game.scene():addToFront(Class.make(J.WndBadge, self.badge, true))
		return true
	else
		return false
	end
end

return BadgesList
