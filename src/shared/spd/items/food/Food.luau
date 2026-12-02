-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/Food.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Item = J.Item
local Food = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.Food", Item)

Food.TIME_TO_EAT = 3

Food.AC_EAT = "EAT"

function Food:init()
	Item.init(self)
	self.energy = J.Hunger.HUNGRY

	self.stackable = true
	self._image = J.ItemSpriteSheet.RATION or 0

	self._defaultAction = Food.AC_EAT

	self.bones = true
end

function Food:actions(hero: any): any
	local actions = Item.actions(self, hero)
	actions:add(Food.AC_EAT)
	return actions
end

function Food:execute(hero: any, action: string?)
	Item.execute(self, hero, action)

	if action == Food.AC_EAT then
		self:detach(hero.belongings.backpack)
		J.Catalog.countUse(Class.of(self))

		self:satisfy(hero)
		J.GLog.i(J.Messages.get(self, "eat_msg"))

		hero.sprite:operate(hero.pos)
		hero:busy()
		local SpellSprite = J.SpellSprite
		SpellSprite.show(hero, SpellSprite.FOOD)
		self:eatSFX()

		hero:spend(self:eatingTime())

		J.Talent.onFoodEaten(hero, self.energy, self)

		J.Statistics.foodEaten += 1
		J.Badges.validateFoodEaten()
	end
end

function Food:eatSFX()
	J.Sample.INSTANCE:play(J.Assets.Sounds.EAT)
end

function Food:eatingTime(): number
	local hero = J.Dungeon.hero
	local Talent = J.Talent
	if
		hero:hasTalent(Talent.IRON_STOMACH)
		or hero:hasTalent(Talent.ENERGIZING_MEAL)
		or hero:hasTalent(Talent.MYSTICAL_MEAL)
		or hero:hasTalent(Talent.INVIGORATING_MEAL)
		or hero:hasTalent(Talent.FOCUSED_MEAL)
		or hero:hasTalent(Talent.ENLIGHTENING_MEAL)
	then
		return Food.TIME_TO_EAT - 2
	else
		return Food.TIME_TO_EAT
	end
end

function Food:satisfy(hero: any)
	local Jm = J.Jm
	local foodVal = self.energy
	if J.Dungeon.isChallenged(J.Challenges.NO_FOOD) then
		foodVal = Jm.f32(foodVal / 3)
	end

	local Hunger = J.Hunger
	local buff = hero:buff(J.HornOfPlenty.hornRecharge)
	if buff ~= nil and buff:isCursed() then
		foodVal = Jm.f32(foodVal * Jm.f32(0.67))
		J.GLog.n(J.Messages.get(Hunger, "cursedhorn"))
	end

	J.Buff.affect(hero, Hunger):satisfy(foodVal)
end

function Food:isUpgradable(): boolean
	return false
end

function Food:isIdentified(): boolean
	return true
end

function Food:value(): number
	return 10 * self._quantity
end

return Food
