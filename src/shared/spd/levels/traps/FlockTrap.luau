-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/FlockTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Trap = J.Trap
local FlockTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.FlockTrap", Trap)

-- GameScene.add(Mob mob)
local function addMob(mob: any)
	J.GameScene.add(mob)
end

function FlockTrap:init()
	Trap.init(self)
	self.color = Trap.WHITE
	self.shape = Trap.WAVES
end

function FlockTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local PathFinder = J.PathFinder
	local Bestiary = J.Bestiary
	local HazardAssistTracker = Trap.HazardAssistTracker
	local Speck = J.Speck

	PathFinder.buildDistanceMap(self.pos, J.BArray.not_(Dungeon.level.solid, nil), 2)
	local spawnPoints = Class.make(J.ArrayList)
	for i = 0, PathFinder.distance.length - 1 do
		if PathFinder.distance[i] < Jm.INT_MAX then
			spawnPoints:add(i)
		end
	end

	for _, i in spawnPoints do
		local t
		if Dungeon.level:insideMap(i) and Actor.findChar(i) == nil and not Dungeon.level.pit[i] then
			local sheep = Class.make(J.Sheep)
			sheep:initialize(6)
			sheep.pos = i
			addMob(sheep)
			J.CellEmitter.get(i):burst(Speck.factory(Speck.WOOL), 4)
			--before the tile is pressed, directly trigger traps to avoid sfx spam
			t = Dungeon.level.traps:get(i)
			if t ~= nil and t.active then
				if t.disarmedByActivation then
					t:disarm()
				end
				t:reveal()
				Bestiary.setSeen(Class.of(t))
				Bestiary.countEncounter(Class.of(t))
				t:activate()
			end
			Dungeon.level:occupyCell(sheep)
		elseif Class.isA(Actor.findChar(i), J.Mob) then
			J.Buff.prolong(Actor.findChar(i), HazardAssistTracker, HazardAssistTracker.DURATION)
		end
	end

	local Sample = J.Sample
	Sample.INSTANCE:play(J.Assets.Sounds.PUFF)
	Sample.INSTANCE:play(J.Assets.Sounds.SHEEP)
end

return FlockTrap
