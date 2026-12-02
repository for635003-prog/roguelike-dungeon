-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/items/stones/StoneOfShock.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Runestone = J.Runestone
local StoneOfShock = Class.new("com.shatteredpixel.shatteredpixeldungeon.items.stones.StoneOfShock", Runestone)

function StoneOfShock:init()
	Runestone.init(self)
	self._image = J.ItemSpriteSheet.STONE_SHOCK or 0
end

function StoneOfShock:activate(cell: number)
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	local Sample = J.Sample

	Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)

	local arcs = Class.make(J.ArrayList)
	local hits = 0

	local Paralysis = J.Paralysis
	PathFinder.buildDistanceMap(cell, J.BArray.not_(Dungeon.level.solid, nil), 2)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			local n = J.Actor.findChar(i)
			if n ~= nil then
				arcs:add(Class.make(J.Lightning.Arc, cell, n.sprite:center()))
				J.Buff.prolong(n, Paralysis, 1)
				hits += 1
			end
		end
	end

	J.CellEmitter.center(cell):burst(J.SparkParticle.FACTORY, 3)

	if hits > 0 then
		local curUser = J.Item.curUser
		curUser.sprite.parent:addToFront(Class.make(J.Lightning, arcs, nil))
		curUser.sprite:centerEmitter():burst(J.EnergyParticle.FACTORY, 10)
		Sample.INSTANCE:play(J.Assets.Sounds.LIGHTNING)

		curUser.belongings:charge(1 + hits)
	end
end

return StoneOfShock
