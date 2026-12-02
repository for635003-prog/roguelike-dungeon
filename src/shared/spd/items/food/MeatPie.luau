-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/MeatPie.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Food = J.Food
local MeatPie = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.MeatPie", Food)

function MeatPie:init()
	Food.init(self)
	self._image = J.ItemSpriteSheet.MEAT_PIE or 0
	self.energy = J.Jm.f32(J.Hunger.STARVING * 2)
end

function MeatPie:satisfy(hero: any)
	Food.satisfy(self, hero)
	J.Buff.affect(hero, J.WellFed):reset()
end

function MeatPie:value(): number
	return 40 * self._quantity
end

-- ---------- Recipe ----------

local Recipe = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.MeatPie$Recipe", J.Recipe)
MeatPie.Recipe = Recipe

function Recipe:testIngredients(ingredients: any): boolean
	local pasty = false
	local ration = false
	local meat = false

	for _, ingredient in ingredients do
		if ingredient:quantity() > 0 then
			if Class.isA(ingredient, J.Pasty) or Class.isA(ingredient, J.PhantomMeat) then
				pasty = true
			elseif Class.of(ingredient) == J.Food then
				ration = true
			elseif
				Class.isA(ingredient, J.MysteryMeat)
				or Class.isA(ingredient, J.StewedMeat)
				or Class.isA(ingredient, J.ChargrilledMeat)
				or Class.isA(ingredient, J.FrozenCarpaccio)
			then
				meat = true
			end
		end
	end

	return pasty and ration and meat
end

function Recipe:cost(_ingredients: any): number
	return 6
end

function Recipe:brew(ingredients: any): any
	if not self:testIngredients(ingredients) then
		return nil
	end

	for _, ingredient in ingredients do
		ingredient:quantity(ingredient:quantity() - 1)
	end

	return self:sampleOutput(nil)
end

function Recipe:sampleOutput(_ingredients: any): any
	return Class.make(MeatPie)
end

return MeatPie
