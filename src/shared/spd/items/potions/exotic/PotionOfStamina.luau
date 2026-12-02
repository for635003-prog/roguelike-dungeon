-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfStamina.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticPotion = J.ExoticPotion
local PotionOfStamina =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfStamina", ExoticPotion)

function PotionOfStamina:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_STAMINA
end

function PotionOfStamina:apply(hero: any)
	self:identify()

	local Stamina = J.Stamina
	J.Buff.prolong(hero, Stamina, Stamina.DURATION)
	local SpellSprite = J.SpellSprite
	SpellSprite.show(hero, SpellSprite.HASTE, 0.5, 1, 0.5)
end

return PotionOfStamina
