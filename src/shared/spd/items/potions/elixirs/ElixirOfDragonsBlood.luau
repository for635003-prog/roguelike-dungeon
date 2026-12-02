-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/elixirs/ElixirOfDragonsBlood.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Elixir = J.Elixir
local ElixirOfDragonsBlood =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfDragonsBlood", Elixir)

function ElixirOfDragonsBlood:init()
	Elixir.init(self)
	self._image = J.ItemSpriteSheet.ELIXIR_DRAGON
end

function ElixirOfDragonsBlood:apply(hero: any)
	local FireImbue = J.FireImbue
	J.Buff.affect(hero, FireImbue):set(FireImbue.DURATION)
	J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
	hero.sprite:emitter():burst(J.FlameParticle.FACTORY, 10)
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe = Class.new(
	"com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfDragonsBlood$Recipe",
	SimpleRecipe
)
ElixirOfDragonsBlood.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfDragonsBreath)
	self.inQuantity = J.JArray.of(1)

	self._cost = 10

	self.output = ElixirOfDragonsBlood
	self.outQuantity = 1
end

return ElixirOfDragonsBlood
