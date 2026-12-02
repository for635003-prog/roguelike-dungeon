-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/PotionOfInvisibility.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local PotionOfInvisibility =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfInvisibility", Potion)

function PotionOfInvisibility:init()
	Potion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_INVIS
end

function PotionOfInvisibility:apply(hero: any)
	self:identify()
	J.Buff.prolong(hero, J.Invisibility, J.Invisibility.DURATION)
	J.GLog.i(J.Messages.get(self, "invisible"))
	J.Sample.INSTANCE:play(J.Assets.Sounds.MELD)
end

function PotionOfInvisibility:value(): number
	return if self:isKnown() then 40 * self._quantity else Potion.value(self)
end

return PotionOfInvisibility
