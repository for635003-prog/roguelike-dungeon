-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/quest/ImpStatue.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local ImpStatue = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.quest.ImpStatue", Item)

function ImpStatue:init()
	Item.init(self)
	self._image = J.ItemSpriteSheet.STATUE or 0

	self.stackable = true
	self.unique = true
end

function ImpStatue:isUpgradable(): boolean
	return false
end

function ImpStatue:isIdentified(): boolean
	return true
end

return ImpStatue
