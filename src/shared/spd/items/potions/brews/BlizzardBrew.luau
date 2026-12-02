-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/brews/BlizzardBrew.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Brew = J.Brew
local BlizzardBrew = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.BlizzardBrew", Brew)

function BlizzardBrew:init()
	Brew.init(self)
	self._image = J.ItemSpriteSheet.BREW_BLIZZARD
end

function BlizzardBrew:shatter(cell: number)
	self:splash(cell)
	local Dungeon = J.Dungeon
	local Sample = J.Sample
	local Sounds = J.Assets.Sounds
	if Dungeon.level.heroFOV[cell] then
		Sample.INSTANCE:play(Sounds.SHATTER)
		Sample.INSTANCE:play(Sounds.GAS)
	end

	local Blob, GameScene, Blizzard = J.Blob, J.GameScene, J.Blizzard
	local centerVolume = 120
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if not Dungeon.level.solid[cell + i] then
			GameScene.add(Blob.seed(cell + i, 120, Blizzard))
		else
			centerVolume += 120
		end
	end

	GameScene.add(Blob.seed(cell, centerVolume, Blizzard))
end

-- ---------- Recipe ----------

local SimpleRecipe = J.Recipe.SimpleRecipe
local Recipe =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.brews.BlizzardBrew$Recipe", SimpleRecipe)
BlizzardBrew.Recipe = Recipe

function Recipe:init()
	SimpleRecipe.init(self)
	self.inputs = J.JArray.of(J.PotionOfFrost)
	self.inQuantity = J.JArray.of(1)

	self._cost = 8

	self.output = BlizzardBrew
	self.outQuantity = 1
end

return BlizzardBrew
