-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfShielding.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local ExoticPotion = J.ExoticPotion
local PotionOfShielding =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfShielding", ExoticPotion)

function PotionOfShielding:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_SHIELDING
end

function PotionOfShielding:apply(hero: any)
	self:identify()

	if J.Dungeon.isChallenged(J.Challenges.NO_HEALING) then
		J.PotionOfHealing.pharmacophobiaProc(hero)
	else
		--~75% of a potion of healing
		local shield = J.Jm.toInt(f32(f32(f32(0.6) * hero.HT) + 10))
		J.Buff.affect(hero, J.Barrier):setShield(shield)
		hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(shield), J.FloatingText.SHIELDING)
	end
end

return PotionOfShielding
