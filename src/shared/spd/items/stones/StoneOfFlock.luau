-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfFlock.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- GameScene.add(Mob) puts the mob on the level (and adds its sprite and actor when a scene is up):
-- without GameScene, Dungeon.level.mobs.add.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Runestone = J.Runestone
local StoneOfFlock = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfFlock", Runestone)

function StoneOfFlock:init()
	Runestone.init(self)
	self._image = J.ItemSpriteSheet.STONE_FLOCK or 0
end

function StoneOfFlock:activate(cell: number)
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	local CellEmitter = J.CellEmitter
	local Speck = J.Speck

	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), 2)
	local spawnPoints = Class.make(J.ArrayList)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			spawnPoints:add(i)
		end
	end

	local Sheep = J.Sheep
	for _, i in spawnPoints do
		if Dungeon.level:insideMap(i) and J.Actor.findChar(i) == nil and not Dungeon.level.pit[i] then
			local sheep = Class.make(Sheep)
			sheep:initialize(8)
			sheep.pos = i
			J.GameScene.add(sheep)
			Dungeon.level:occupyCell(sheep)
			CellEmitter.get(i):burst(Speck.factory(Speck.WOOL), 4)
		end
	end

	CellEmitter.get(cell):burst(Speck.factory(Speck.WOOL), 4)
	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.PUFF)
	Sample.INSTANCE:play(J.Assets.Sounds.SHEEP)
end

return StoneOfFlock
