-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/brews/ShockingBrew.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Brew = J.Brew
local ShockingBrew = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.ShockingBrew", Brew)

function ShockingBrew:init()
	Brew.init(self)
	self._image = J.ItemSpriteSheet.BREW_SHOCKING
end

function ShockingBrew:shatter(cell: number)
	self:splash(cell)
	local Dungeon = J.Dungeon
	if Dungeon.level.heroFOV[cell] then
		local Sample = J.Sample
		Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
		Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)
	end
	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), 3)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			J.GameScene.add(J.Blob.seed(i, 20, J.Electricity))
		end
	end
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.ShockingBrew$Recipe", SimpleRecipe)
ShockingBrew.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfParalyticGas)
	self.inQuantity = J.JArray.of(1)

	self._cost = 10

	self.output = ShockingBrew
	self.outQuantity = 1
end

return ShockingBrew
