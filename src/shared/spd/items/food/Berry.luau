-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/Berry.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Food = J.Food
local Berry = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.Berry", Food)

function Berry:init()
	Food.init(self)
	self._image = J.ItemSpriteSheet.BERRY or 0
	self.energy = J.Jm.f32(J.Hunger.HUNGRY / 3) --100 food value

	self.bones = false
end

function Berry:eatingTime(): number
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
		return 0
	else
		return 1
	end
end

function Berry:satisfy(hero: any)
	Food.satisfy(self, hero)
	local counter = J.Buff.count(hero, Berry.SeedCounter, 1)
	if counter:count() >= 2 then
		local Generator = J.Generator
		J.Dungeon.level:drop(Generator.randomUsingDefaults(Generator.Category.SEED), hero.pos).sprite:drop()
		counter:detach()
	end
end

function Berry:value(): number
	return 5 * self._quantity
end

local CounterBuff = J.CounterBuff
local SeedCounter = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.Berry$SeedCounter", CounterBuff)
Berry.SeedCounter = SeedCounter

function SeedCounter:init()
	CounterBuff.init(self)
	self.revivePersists = true
end

return Berry
