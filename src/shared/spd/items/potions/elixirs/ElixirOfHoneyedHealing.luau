-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/elixirs/ElixirOfHoneyedHealing.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Elixir = J.Elixir
local ElixirOfHoneyedHealing =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfHoneyedHealing", Elixir)

function ElixirOfHoneyedHealing:init()
	Elixir.init(self)
	self._image = J.ItemSpriteSheet.ELIXIR_HONEY
end

function ElixirOfHoneyedHealing:apply(hero: any)
	local PotionOfHealing = J.PotionOfHealing
	PotionOfHealing.cure(hero)
	PotionOfHealing.heal(hero)
	local Hunger = J.Hunger
	J.Buff.affect(hero, Hunger):satisfy(Hunger.HUNGRY / 2)
	J.Talent.onFoodEaten(hero, Hunger.HUNGRY / 2, self)
end

function ElixirOfHoneyedHealing:shatter(cell: number)
	self:splash(cell)
	if J.Dungeon.level.heroFOV[cell] then
		J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
	end

	local ch = J.Actor.findChar(cell)
	if ch ~= nil then
		local PotionOfHealing = J.PotionOfHealing
		PotionOfHealing.cure(ch)
		PotionOfHealing.heal(ch)
		if Class.isA(ch, J.Bee) and ch.alignment ~= J.Item.curUser.alignment then
			ch.alignment = J.Char.Alignment.ALLY
			ch:setPotInfo(-1, nil)
		end
	end
end

--lower values, as it's cheaper to make
function ElixirOfHoneyedHealing:value(): number
	return self._quantity * 40
end

function ElixirOfHoneyedHealing:energyVal(): number
	return self._quantity * 8
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfHoneyedHealing$Recipe",
	SimpleRecipe
)
ElixirOfHoneyedHealing.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfHealing, J.Honeypot.ShatteredPot)
	self.inQuantity = J.JArray.of(1, 1)

	self._cost = 2

	self.output = ElixirOfHoneyedHealing
	self.outQuantity = 1
end

return ElixirOfHoneyedHealing
