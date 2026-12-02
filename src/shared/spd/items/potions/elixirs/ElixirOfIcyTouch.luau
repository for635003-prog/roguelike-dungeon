-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/elixirs/ElixirOfIcyTouch.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Elixir = J.Elixir
local ElixirOfIcyTouch =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfIcyTouch", Elixir)

function ElixirOfIcyTouch:init()
	Elixir.init(self)
	self._image = J.ItemSpriteSheet.ELIXIR_ICY
end

function ElixirOfIcyTouch:apply(hero: any)
	local FrostImbue = J.FrostImbue
	J.Buff.prolong(hero, FrostImbue, FrostImbue.DURATION)
	hero.sprite:emitter():burst(J.SnowParticle.FACTORY, 5)
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfIcyTouch$Recipe", SimpleRecipe)
ElixirOfIcyTouch.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfSnapFreeze)
	self.inQuantity = J.JArray.of(1)

	self._cost = 6

	self.output = ElixirOfIcyTouch
	self.outQuantity = 1
end

return ElixirOfIcyTouch
