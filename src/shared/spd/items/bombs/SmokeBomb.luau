-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/SmokeBomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its simple name is shared with the rogue's armor ability SmokeBomb: reach it as
-- J.get("spd/items/bombs/SmokeBomb").

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bomb = J.Bomb
local SmokeBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.SmokeBomb", Bomb)

-- GameScene.add(Blob.seed(cell, amount, X.class)): the blob is an actor whether or not a scene
-- shows it
local function seedBlob(cell: number, amount: number, blobClass: any)
	local gas = J.Blob.seed(cell, amount, blobClass)
	J.GameScene.add(gas)
end

function SmokeBomb:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.SMOKE_BOMB or 0
end

function SmokeBomb:explosionRange(): number
	return 2
end

function SmokeBomb:explode(cell: number)
	Bomb.explode(self, cell)

	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	local centerVolume = 1000 --40*25
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), self:explosionRange())
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			seedBlob(i, 40, J.SmokeScreen)
			centerVolume -= 40
		end
	end

	--excess volume if some cells were blocked
	if centerVolume > 0 then
		seedBlob(cell, centerVolume, J.SmokeScreen)
	end
end

function SmokeBomb:value(): number
	--prices of ingredients
	return self._quantity * (20 + 40)
end

return SmokeBomb
