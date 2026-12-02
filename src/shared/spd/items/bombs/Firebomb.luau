-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/Firebomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bomb = J.Bomb
local Firebomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.Firebomb", Bomb)

-- GameScene.add(Blob.seed(cell, amount, X.class)): the blob is an actor whether or not a scene
-- shows it
local function seedBlob(cell: number, amount: number, blobClass: any)
	local gas = J.Blob.seed(cell, amount, blobClass)
	J.GameScene.add(gas)
end

function Firebomb:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.FIRE_BOMB or 0
end

function Firebomb:explosionRange(): number
	return 2
end

function Firebomb:explode(cell: number)
	Bomb.explode(self, cell)

	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), self:explosionRange())
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			if Dungeon.level.pit[i] then
				seedBlob(i, 2, J.Fire)
			else
				seedBlob(i, 10, J.Fire)
			end
			J.CellEmitter.get(i):burst(J.FlameParticle.FACTORY, 5)
		end
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
end

function Firebomb:value(): number
	--prices of ingredients
	return self._quantity * (20 + 30)
end

return Firebomb
