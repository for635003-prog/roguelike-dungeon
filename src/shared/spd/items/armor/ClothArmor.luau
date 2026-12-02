-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/armor/ClothArmor.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Armor = J.Armor
local ClothArmor = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.armor.ClothArmor", Armor)

function ClothArmor:init()
	Armor.init(self, 1)
	self._image = J.ItemSpriteSheet.ARMOR_CLOTH or 0

	self.bones = false --Finding them in bones would be semi-frequent and disappointing.
end

return ClothArmor
