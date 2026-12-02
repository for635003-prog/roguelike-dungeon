-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfMagicalSight.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticPotion = J.ExoticPotion
local PotionOfMagicalSight =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfMagicalSight", ExoticPotion)

function PotionOfMagicalSight:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_MAGISIGHT
end

function PotionOfMagicalSight:apply(hero: any)
	self:identify()
	local MagicalSight = J.MagicalSight
	J.Buff.prolong(hero, MagicalSight, MagicalSight.DURATION)
	local SpellSprite = J.SpellSprite
	SpellSprite.show(hero, SpellSprite.VISION)
	J.Dungeon.observe()
end

return PotionOfMagicalSight
