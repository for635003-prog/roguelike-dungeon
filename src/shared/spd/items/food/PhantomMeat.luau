-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/PhantomMeat.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Food = J.Food
local PhantomMeat = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.PhantomMeat", Food)

function PhantomMeat:init()
	Food.init(self)
	self._image = J.ItemSpriteSheet.PHANTOM_MEAT or 0
	self.energy = J.Hunger.STARVING
end

function PhantomMeat:satisfy(hero: any)
	Food.satisfy(self, hero)
	PhantomMeat.effect(hero)
end

function PhantomMeat:value(): number
	return 30 * self._quantity
end

function PhantomMeat.effect(hero: any)
	J.Barkskin.conditionallyAppend(hero, hero.HT // 4, 1)
	J.Buff.affect(hero, J.Invisibility, J.Invisibility.DURATION)
	hero.HP = math.min(hero.HP + hero.HT // 4, hero.HT)
	hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, string.format("%d", hero.HT // 4), J.FloatingText.HEALING)
	J.PotionOfHealing.cure(hero)
end

return PhantomMeat
