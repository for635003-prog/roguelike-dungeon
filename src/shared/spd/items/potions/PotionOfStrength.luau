-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/PotionOfStrength.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Hero's field STR is `_STR` beside the method STR() (docs/PORTING.md section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local PotionOfStrength = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfStrength", Potion)

function PotionOfStrength:init()
	Potion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_STRENGTH

	self.unique = true

	self.talentFactor = 2
end

function PotionOfStrength:apply(hero: any)
	self:identify()

	hero._STR += 1
	hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, "1", J.FloatingText.STRENGTH)

	J.GLog.p(J.Messages.get(self, "msg", hero:STR()))

	local Badges = J.Badges
	Badges.validateStrengthAttained()
	Badges.validateDuelistUnlock()
end

function PotionOfStrength:value(): number
	return if self:isKnown() then 50 * self._quantity else Potion.value(self)
end

function PotionOfStrength:energyVal(): number
	return if self:isKnown() then 10 * self._quantity else Potion.energyVal(self)
end

return PotionOfStrength
