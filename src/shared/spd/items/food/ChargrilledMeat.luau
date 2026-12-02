-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/ChargrilledMeat.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Food = J.Food
local ChargrilledMeat = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.ChargrilledMeat", Food)

function ChargrilledMeat:init()
	Food.init(self)
	self._image = J.ItemSpriteSheet.STEAK or 0
	self.energy = J.Jm.f32(J.Hunger.HUNGRY / 2)
end

function ChargrilledMeat:value(): number
	return 8 * self._quantity
end

function ChargrilledMeat.cook(quantity: number): any
	local result = Class.make(ChargrilledMeat)
	result._quantity = quantity
	return result
end

return ChargrilledMeat
