-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/PotionOfHaste.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local PotionOfHaste = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfHaste", Potion)

function PotionOfHaste:init()
	Potion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_HASTE
end

function PotionOfHaste:apply(hero: any)
	self:identify()

	J.GLog.w(J.Messages.get(self, "energetic"))
	J.Buff.prolong(hero, J.Haste, J.Haste.DURATION)
	local SpellSprite = J.SpellSprite
	SpellSprite.show(hero, SpellSprite.HASTE, 1, 1, 0)
end

function PotionOfHaste:value(): number
	return if self:isKnown() then 40 * self._quantity else Potion.value(self)
end

return PotionOfHaste
