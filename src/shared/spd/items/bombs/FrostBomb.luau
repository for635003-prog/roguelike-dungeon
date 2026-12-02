-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/FrostBomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bomb = J.Bomb
local FrostBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.FrostBomb", Bomb)

-- GameScene.add(Blob.seed(cell, amount, X.class)): the blob is an actor whether or not a scene
-- shows it
local function seedBlob(cell: number, amount: number, blobClass: any)
	local gas = J.Blob.seed(cell, amount, blobClass)
	J.GameScene.add(gas)
end

function FrostBomb:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.FROST_BOMB or 0
end

function FrostBomb:explosionRange(): number
	return 2
end

function FrostBomb:explode(cell: number)
	Bomb.explode(self, cell)
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), self:explosionRange())
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			seedBlob(i, 10, J.Freezing)
			local ch = J.Actor.findChar(i)
			if ch ~= nil then
				J.Buff.affect(ch, J.Frost, 2)
			end
		end
	end
end

function FrostBomb:value(): number
	--prices of ingredients
	return self._quantity * (20 + 30)
end

return FrostBomb
