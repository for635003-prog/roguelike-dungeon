-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/food/SupplyRation.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Food = J.Food
local SupplyRation = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.food.SupplyRation", Food)

function SupplyRation:init()
	Food.init(self)
	self._image = J.ItemSpriteSheet.SUPPLY_RATION or 0
	self.energy = J.Jm.f32(J.Jm.f32(2 * J.Hunger.HUNGRY) / 3) --200 food value

	self.bones = false
end

function SupplyRation:eatingTime(): number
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

function SupplyRation:satisfy(hero: any)
	Food.satisfy(self, hero)

	hero.HP = math.min(hero.HP + 5, hero.HT)
	hero.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, "5", J.FloatingText.HEALING)

	local cloak = hero.belongings:getItem(J.CloakOfShadows)
	if cloak ~= nil then
		cloak:directCharge(1)
		J.ScrollOfRecharging.charge(hero)
	end
end

function SupplyRation:value(): number
	return 10 * self._quantity
end

return SupplyRation
