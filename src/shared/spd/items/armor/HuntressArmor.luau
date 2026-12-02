-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/HuntressArmor.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ClassArmor = J.ClassArmor
local HuntressArmor = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.HuntressArmor", ClassArmor)

function HuntressArmor:init()
	ClassArmor.init(self)
	self._image = J.ItemSpriteSheet.ARMOR_HUNTRESS or 0
end

return HuntressArmor
