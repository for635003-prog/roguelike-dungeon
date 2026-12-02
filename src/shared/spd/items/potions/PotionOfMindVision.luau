-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/PotionOfMindVision.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local PotionOfMindVision =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfMindVision", Potion)

function PotionOfMindVision:init()
	Potion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_MINDVIS
end

function PotionOfMindVision:apply(hero: any)
	self:identify()
	J.Buff.prolong(hero, J.MindVision, J.MindVision.DURATION)
	local SpellSprite = J.SpellSprite
	SpellSprite.show(hero, SpellSprite.VISION, 1, J.Jm.f32(0.77), J.Jm.f32(0.9))
	local Dungeon = J.Dungeon
	Dungeon.observe()

	if Dungeon.level.mobs:size() > 0 then
		J.GLog.i(J.Messages.get(self, "see_mobs"))
	else
		J.GLog.i(J.Messages.get(self, "see_none"))
	end
end

function PotionOfMindVision:value(): number
	return if self:isKnown() then 30 * self._quantity else Potion.value(self)
end

return PotionOfMindVision
