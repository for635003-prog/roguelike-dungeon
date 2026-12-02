-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/GnollRockfallTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- MiningLevel, GnollGeomancer and GnollGuard are called directly since the caves-quest package
-- (#140).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local RockfallTrap = J.RockfallTrap
local GnollRockfallTrap =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.GnollRockfallTrap", RockfallTrap)

function GnollRockfallTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Buff = J.Buff
	local Terrain = J.Terrain
	local PathFinder = J.PathFinder
	local MiningLevel = J.MiningLevel

	local rockCells = Class.make(J.ArrayList)

	--drop rocks in a 5x5 grid, ignoring cells next to barricades
	PathFinder.buildDistanceMap(self.pos, J.BArray.not_(Dungeon.level.solid, nil), 2)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < Jm.INT_MAX then
			if Class.isA(Dungeon.level, MiningLevel) then
				local barricade = false
				for _, j in PathFinder.NEIGHBOURS9 do
					if Dungeon.level.map[i + j] == Terrain.BARRICADE then
						barricade = true
					end
				end
				if barricade then
					continue
				end
			end
			rockCells:add(i)
		end
	end

	local seen = false
	for _, cell in rockCells do
		if Dungeon.level.heroFOV[cell] then
			local Speck = J.Speck
			J.CellEmitter.get(cell - Dungeon.level:width()):start(Speck.factory(Speck.ROCK), Jm.f32(0.07), 10)
			seen = true
		end

		local ch = Actor.findChar(cell)

		if ch ~= nil and ch:isAlive() and not Class.isA(ch, J.GnollGeomancer) then
			if Class.isA(ch, J.Mob) then
				local HazardAssistTracker = J.Trap.HazardAssistTracker
				Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
			end

			--deals notably less damage than a regular rockfall trap, but ignores armor
			local damage = J.Random.NormalIntRange(6, 12)
			ch:damage(math.max(damage, 0), self)

			--guards take full paralysis, otherwise just a little
			Buff.prolong(ch, J.Paralysis, if Class.isA(ch, J.GnollGuard) then 10 else 3)

			if not ch:isAlive() and ch == Dungeon.hero then
				Dungeon.fail(self)
				J.GLog.n(J.Messages.get(self, "ondeath"))
				if self.reclaimed then
					J.Badges.validateDeathFromFriendlyMagic()
				end
			end
		elseif
			ch == nil
			and Class.isA(Dungeon.level, MiningLevel)
			and Dungeon.level.traps:get(cell) == nil
			and Dungeon.level.plants:get(cell) == nil
			and J.Random.Int(2) == 0
		then
			J.Level.set(cell, Terrain.MINE_BOULDER)
			J.GameScene.updateMap(cell)
		end
	end

	if seen then
		J.PixelScene.shake(3, Jm.f32(0.7))
		J.Sample.INSTANCE:play(J.Assets.Sounds.ROCKS)
	end
end

return GnollRockfallTrap
