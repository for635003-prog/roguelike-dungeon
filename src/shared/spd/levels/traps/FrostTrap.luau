-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/FrostTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local FrostTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.FrostTrap", Trap)

function FrostTrap:init()
	Trap.init(self)
	self.color = Trap.WHITE
	self.shape = Trap.STARS
end

function FrostTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local PathFinder = J.PathFinder
	local HazardAssistTracker = Trap.HazardAssistTracker

	if Dungeon.level.heroFOV[self.pos] then
		J.Splash.at(self.pos, 0xFFB2D6FF, 5)
		J.Sample.INSTANCE:play(J.Assets.Sounds.SHATTER)
	end

	PathFinder.buildDistanceMap(self.pos, J.BArray.not_(Dungeon.level.solid, nil), 2)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < J.Jm.INT_MAX then
			J.GameScene.add(J.Blob.seed(i, 20, J.Freezing))
			if Class.isA(Actor.findChar(i), J.Mob) then
				J.Buff.prolong(Actor.findChar(i), HazardAssistTracker, HazardAssistTracker.DURATION)
			end
		end
	end
end

return FrostTrap
