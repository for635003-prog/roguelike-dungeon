-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/PotionOfToxicGas.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene.add of a blob adds it as an actor (and its sprite when a scene is up): without
-- GameScene, Actor.add.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local PotionOfToxicGas = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfToxicGas", Potion)

function PotionOfToxicGas:init()
	Potion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_TOXICGAS
end

function PotionOfToxicGas:shatter(cell: number)
	self:splash(cell)
	if J.Dungeon.level.heroFOV[cell] then
		self:identify()

		local Sample = J.Sample
		Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
		Sample.INSTANCE:play(J.Assets.Sounds.GAS)
	end

	J.GameScene.add(J.Blob.seed(cell, 1000, J.ToxicGas))
end

function PotionOfToxicGas:value(): number
	return if self:isKnown() then 30 * self._quantity else Potion.value(self)
end

return PotionOfToxicGas
