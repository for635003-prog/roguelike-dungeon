-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfEarthenArmor.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticPotion = J.ExoticPotion
local PotionOfEarthenArmor =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfEarthenArmor", ExoticPotion)

function PotionOfEarthenArmor:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_EARTHARMR
end

function PotionOfEarthenArmor:apply(hero: any)
	self:identify()

	J.Barkskin.conditionallyAppend(hero, 2 + hero.lvl // 3, 50)
end

return PotionOfEarthenArmor
