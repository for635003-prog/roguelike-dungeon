-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/PotionOfExperience.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local PotionOfExperience =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfExperience", Potion)

function PotionOfExperience:init()
	Potion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_EXP

	self.bones = true

	self.talentFactor = 2
end

function PotionOfExperience:apply(hero: any)
	self:identify()
	hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(hero:maxExp()), J.FloatingText.EXPERIENCE)
	hero:earnExp(hero:maxExp(), Class.of(self))
	Class.make(J.Flare, 6, 32):color(0xFFFF00, true):show(J.Item.curUser.sprite, 2)
end

function PotionOfExperience:value(): number
	return if self:isKnown() then 50 * self._quantity else Potion.value(self)
end

function PotionOfExperience:energyVal(): number
	return if self:isKnown() then 10 * self._quantity else Potion.energyVal(self)
end

return PotionOfExperience
