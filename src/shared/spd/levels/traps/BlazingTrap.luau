-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/BlazingTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local BlazingTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.BlazingTrap", Trap)

function BlazingTrap:init()
	Trap.init(self)
	self.color = Trap.ORANGE
	self.shape = Trap.STARS
end

function BlazingTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local PathFinder = J.PathFinder
	local Blob = J.Blob
	local Fire = J.Fire
	local HazardAssistTracker = Trap.HazardAssistTracker

	PathFinder.buildDistanceMap(self.pos, J.BArray.not_(Dungeon.level.solid, nil), 2)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			if Dungeon.level.pit[i] or Dungeon.level.water[i] then
				J.GameScene.add(Blob.seed(i, 1, Fire))
			else
				J.GameScene.add(Blob.seed(i, 5, Fire))
			end
			J.CellEmitter.get(i):burst(J.FlameParticle.FACTORY, 5)
			if Class.isA(Actor.findChar(i), J.Mob) then
				J.Buff.prolong(Actor.findChar(i), HazardAssistTracker, HazardAssistTracker.DURATION)
			end
		end
	end
	J.Sample.INSTANCE:play(J.Assets.Sounds.BURNING)
end

return BlazingTrap
