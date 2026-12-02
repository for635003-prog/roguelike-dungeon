-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/StewedMeat.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Food = J.Food
local StewedMeat = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.StewedMeat", Food)

function StewedMeat:init()
	Food.init(self)
	self._image = J.ItemSpriteSheet.STEWED or 0
	self.energy = J.Jm.f32(J.Hunger.HUNGRY / 2)
end

function StewedMeat:value(): number
	return 8 * self._quantity
end

-- ---------- oneMeat ----------

local oneMeat =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.StewedMeat$oneMeat", J.Recipe.SimpleRecipe)
StewedMeat.oneMeat = oneMeat

function oneMeat:init()
	J.Recipe.SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.MysteryMeat)
	self.inQuantity = J.JArray.of(1)

	self._cost = 1

	self.output = StewedMeat
	self.outQuantity = 1
end

-- ---------- twoMeat ----------

local twoMeat =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.StewedMeat$twoMeat", J.Recipe.SimpleRecipe)
StewedMeat.twoMeat = twoMeat

function twoMeat:init()
	J.Recipe.SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.MysteryMeat)
	self.inQuantity = J.JArray.of(2)

	self._cost = 2

	self.output = StewedMeat
	self.outQuantity = 2
end

--red meat
--blue meat

-- ---------- threeMeat ----------

local threeMeat =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.StewedMeat$threeMeat", J.Recipe.SimpleRecipe)
StewedMeat.threeMeat = threeMeat

function threeMeat:init()
	J.Recipe.SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.MysteryMeat)
	self.inQuantity = J.JArray.of(3)

	self._cost = 2

	self.output = StewedMeat
	self.outQuantity = 3
end

return StewedMeat
