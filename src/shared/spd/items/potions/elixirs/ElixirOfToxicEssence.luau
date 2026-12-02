-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/elixirs/ElixirOfToxicEssence.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Elixir = J.Elixir
local ElixirOfToxicEssence =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfToxicEssence", Elixir)

function ElixirOfToxicEssence:init()
	Elixir.init(self)
	self._image = J.ItemSpriteSheet.ELIXIR_TOXIC
end

function ElixirOfToxicEssence:apply(hero: any)
	local ToxicImbue = J.ToxicImbue
	J.Buff.affect(hero, ToxicImbue):set(ToxicImbue.DURATION)
	hero.sprite:emitter():burst(J.PoisonParticle.SPLASH, 10)
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfToxicEssence$Recipe",
	SimpleRecipe
)
ElixirOfToxicEssence.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfCorrosiveGas)
	self.inQuantity = J.JArray.of(1)

	self._cost = 8

	self.output = ElixirOfToxicEssence
	self.outQuantity = 1
end

return ElixirOfToxicEssence
