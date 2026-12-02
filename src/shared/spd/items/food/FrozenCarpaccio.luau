-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/FrozenCarpaccio.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Food = J.Food
local FrozenCarpaccio = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.FrozenCarpaccio", Food)

function FrozenCarpaccio:init()
	Food.init(self)
	self._image = J.ItemSpriteSheet.CARPACCIO or 0
	self.energy = J.Jm.f32(J.Hunger.HUNGRY / 2)
end

function FrozenCarpaccio:satisfy(hero: any)
	Food.satisfy(self, hero)
	FrozenCarpaccio.effect(hero)
end

function FrozenCarpaccio:value(): number
	return 10 * self._quantity
end

function FrozenCarpaccio.effect(hero: any)
	local GLog = J.GLog
	local Messages = J.Messages
	local r = J.Random.Int(5)
	if r == 0 then
		GLog.i(Messages.get(FrozenCarpaccio, "invis"))
		J.Buff.affect(hero, J.Invisibility, J.Invisibility.DURATION)
	elseif r == 1 then
		GLog.i(Messages.get(FrozenCarpaccio, "hard"))
		J.Barkskin.conditionallyAppend(hero, hero.HT // 4, 1)
	elseif r == 2 then
		GLog.i(Messages.get(FrozenCarpaccio, "refresh"))
		J.PotionOfHealing.cure(hero)
	elseif r == 3 then
		GLog.i(Messages.get(FrozenCarpaccio, "better"))
		hero.HP = math.min(hero.HP + hero.HT // 4, hero.HT)
		hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, string.format("%d", hero.HT // 4), J.FloatingText.HEALING)
	end
end

function FrozenCarpaccio.cook(ingredient: any): any
	local result = Class.make(FrozenCarpaccio)
	result._quantity = ingredient:quantity()
	return result
end

return FrozenCarpaccio
