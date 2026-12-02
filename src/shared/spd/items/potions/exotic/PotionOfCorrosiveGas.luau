-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/exotic/PotionOfCorrosiveGas.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local ExoticPotion = J.ExoticPotion
local PotionOfCorrosiveGas =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.exotic.PotionOfCorrosiveGas", ExoticPotion)

function PotionOfCorrosiveGas:init()
	ExoticPotion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_CORROGAS
end

function PotionOfCorrosiveGas:shatter(cell: number)
	self:splash(cell)
	local Dungeon = J.Dungeon
	local Sample = J.Sample
	local Sounds = J.Assets.Sounds
	if Dungeon.level.heroFOV[cell] then
		self:identify()

		Sample.INSTANCE:play(Sounds.SHATTER)
		Sample.INSTANCE:play(Sounds.GAS)
	end

	local Blob, GameScene, CorrosiveGas = J.Blob, J.GameScene, J.CorrosiveGas
	local centerVolume = 25
	for _, i in J.PathFinder.NEIGHBOURS8 do
		if not Dungeon.level.solid[cell + i] then
			GameScene.add(Blob.seed(cell + i, 25, CorrosiveGas):setStrength(2 + Dungeon.scalingDepth() // 5))
		else
			centerVolume += 25
		end
	end

	GameScene.add(Blob.seed(cell, centerVolume, CorrosiveGas):setStrength(2 + Dungeon.scalingDepth() // 5))
end

return PotionOfCorrosiveGas
