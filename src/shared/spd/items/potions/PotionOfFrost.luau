-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/potions/PotionOfFrost.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene.add of a blob adds it as an actor (and its sprite when a scene is up): without
-- GameScene, Actor.add.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Potion = J.Potion
local PotionOfFrost = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.potions.PotionOfFrost", Potion)

function PotionOfFrost:init()
	Potion.init(self)
	self.icon = J.ItemSpriteSheet.Icons.POTION_FROST
end

function PotionOfFrost:shatter(cell: number)
	self:splash(cell)
	local Dungeon = J.Dungeon
	if Dungeon.level.heroFOV[cell] then
		self:identify()

		J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
	end

	for _, offset in J.PathFinder.NEIGHBOURS9 do
		if not Dungeon.level.solid[cell + offset] then
			J.GameScene.add(J.Blob.seed(cell + offset, 10, J.Freezing))
		end
	end
end

function PotionOfFrost:value(): number
	return if self:isKnown() then 30 * self._quantity else Potion.value(self)
end

return PotionOfFrost
