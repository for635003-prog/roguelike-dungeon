-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/MysteryMeat.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Food = J.Food
local MysteryMeat = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.MysteryMeat", Food)

function MysteryMeat:init()
	Food.init(self)
	self._image = J.ItemSpriteSheet.MEAT or 0
	self.energy = J.Jm.f32(J.Hunger.HUNGRY / 2)
end

function MysteryMeat:satisfy(hero: any)
	Food.satisfy(self, hero)
	MysteryMeat.effect(hero)
end

function MysteryMeat:value(): number
	return 5 * self._quantity
end

function MysteryMeat.effect(hero: any)
	local Buff = J.Buff
	local GLog = J.GLog
	local Messages = J.Messages
	local r = J.Random.Int(5)
	if r == 0 then
		GLog.w(Messages.get(MysteryMeat, "hot"))
		Buff.affect(hero, J.Burning):reignite(hero)
	elseif r == 1 then
		GLog.w(Messages.get(MysteryMeat, "legs"))
		Buff.prolong(hero, J.Roots, J.Jm.f32(J.Roots.DURATION * 2))
	elseif r == 2 then
		GLog.w(Messages.get(MysteryMeat, "not_well"))
		-- harms the hero for ~40% of their max HP in poison
		Buff.affect(hero, J.Poison):set(4 + hero.lvl // 2)
	elseif r == 3 then
		GLog.w(Messages.get(MysteryMeat, "stuffed"))
		Buff.prolong(hero, J.Slow, J.Slow.DURATION)
	end
end

local PlaceHolder =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.MysteryMeat$PlaceHolder", MysteryMeat)
MysteryMeat.PlaceHolder = PlaceHolder

function PlaceHolder:init()
	MysteryMeat.init(self)
	self._image = J.ItemSpriteSheet.FOOD_HOLDER or 0
end

function PlaceHolder:isSimilar(item: any): boolean
	return Class.isA(item, MysteryMeat)
		or Class.isA(item, J.StewedMeat)
		or Class.isA(item, J.ChargrilledMeat)
		or Class.isA(item, J.FrozenCarpaccio)
end

function PlaceHolder:info(): string
	return ""
end

return MysteryMeat
