-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfShroudingFog.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticPotion = J.ExoticPotion
local PotionOfShroudingFog =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfShroudingFog", ExoticPotion)

function PotionOfShroudingFog:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_SHROUDFOG
end

function PotionOfShroudingFog:shatter(cell: number)
	self:splash(cell)
	local Dungeon = J.Dungeon
	local Sample = J.Sample
	local Sounds = J.Assets.Sounds
	if Dungeon.level.heroFOV[cell] then
		self:identify()

		Sample.INSTANCE:play(Sounds.SHATTER)
		Sample.INSTANCE:play(Sounds.GAS)
	end

	local Blob, GameScene, SmokeScreen = J.Blob, J.GameScene, J.SmokeScreen
	local centerVolume = 180
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if not Dungeon.level.solid[cell + i] then
			GameScene.add(Blob.seed(cell + i, 180, SmokeScreen))
		else
			centerVolume += 180
		end
	end

	GameScene.add(Blob.seed(cell, centerVolume, SmokeScreen))
end

return PotionOfShroudingFog
