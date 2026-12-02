-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/bombs/WoollyBomb.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene.add(Mob) puts the mob on the level (and adds its sprite and actor when a scene is up):
-- without GameScene, Dungeon.level.mobs.add, as the original does with no scene.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Bomb = J.Bomb
local WoollyBomb = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.bombs.WoollyBomb", Bomb)

function WoollyBomb:init()
	Bomb.init(self)
	self._image = J.ItemSpriteSheet.WOOLY_BOMB or 0
end

function WoollyBomb:explosionRange(): number
	return 2
end

function WoollyBomb:explode(cell: number)
	Bomb.explode(self, cell)

	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), self:explosionRange() + 2)
	local spawnPoints = Class.make(J.ArrayList)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			spawnPoints:add(i)
		end
	end

	local Speck = J.Speck
	for _, i in spawnPoints do
		if Dungeon.level:insideMap(i) and J.Actor.findChar(i) == nil and not Dungeon.level.pit[i] then
			local sheep = Class.make(J.Sheep)
			sheep:initialize(if Dungeon.bossLevel() then 20 else 200)
			sheep.pos = i
			J.GameScene.add(sheep)
			Dungeon.level:occupyCell(sheep)
			J.CellEmitter.get(i):burst(Speck.factory(Speck.WOOL), 4)
		end
	end

	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.PUFF)
	Sample.INSTANCE:play(J.Assets.Sounds.SHEEP)
end

function WoollyBomb:value(): number
	--prices of ingredients
	return self._quantity * (20 + 30)
end

return WoollyBomb
