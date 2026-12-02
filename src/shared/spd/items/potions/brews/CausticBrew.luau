-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/brews/CausticBrew.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Brew = J.Brew
local CausticBrew = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.CausticBrew", Brew)

function CausticBrew:init()
	Brew.init(self)
	self._image = J.ItemSpriteSheet.BREW_CAUSTIC
end

function CausticBrew:shatter(cell: number)
	self:splash(cell)
	local Dungeon = J.Dungeon
	if Dungeon.level.heroFOV[cell] then
		J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
	end

	local PathFinder = J.PathFinder
	local Ooze = J.Ooze
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), 3)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			J.Splash.at(i, 0x000000, 5)
			local ch = J.Actor.findChar(i)

			if ch ~= nil then
				J.Buff.affect(ch, Ooze):set(Ooze.DURATION)
			end
		end
	end
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.CausticBrew$Recipe", SimpleRecipe)
CausticBrew.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfToxicGas, J.GooBlob)
	self.inQuantity = J.JArray.of(1, 1)

	self._cost = 1

	self.output = CausticBrew
	self.outQuantity = 1
end

function Recipe:brew(ingredients: any): any
	J.Catalog.countUse(J.GooBlob)
	return SimpleRecipe.brew(self, ingredients)
end

return CausticBrew
