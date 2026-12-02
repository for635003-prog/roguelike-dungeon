-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/elixirs/ElixirOfArcaneArmor.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Elixir = J.Elixir
local ElixirOfArcaneArmor =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfArcaneArmor", Elixir)

function ElixirOfArcaneArmor:init()
	Elixir.init(self)
	self._image = J.ItemSpriteSheet.ELIXIR_ARCANE
end

function ElixirOfArcaneArmor:apply(hero: any)
	J.Buff.affect(hero, J.ArcaneArmor):set(5 + hero.lvl // 2, 80)
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.elixirs.ElixirOfArcaneArmor$Recipe", SimpleRecipe)
ElixirOfArcaneArmor.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfEarthenArmor, J.GooBlob)
	self.inQuantity = J.JArray.of(1, 1)

	self._cost = 8

	self.output = ElixirOfArcaneArmor
	self.outQuantity = 1
end

function Recipe:brew(ingredients: any): any
	J.Catalog.countUse(J.GooBlob)
	return SimpleRecipe.brew(self, ingredients)
end

return ElixirOfArcaneArmor
