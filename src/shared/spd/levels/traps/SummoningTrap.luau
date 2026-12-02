-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/SummoningTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local SummoningTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.SummoningTrap", Trap)

local DELAY = 2

-- GameScene.add(Mob mob, float delay)
local function addMob(mob: any, delay: number)
	J.GameScene.add(mob, delay)
end

function SummoningTrap:init()
	Trap.init(self)
	self.color = Trap.TEAL
	self.shape = Trap.WAVES
end

function SummoningTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Random = J.Random
	local PathFinder = J.PathFinder
	local Bestiary = J.Bestiary
	local ArrayList = J.ArrayList

	local nMobs = 1
	if Random.Int(2) == 0 then
		nMobs += 1
		if Random.Int(2) == 0 then
			nMobs += 1
		end
	end

	local candidates = Class.make(ArrayList)

	for i = 0, PathFinder.NEIGHBOURS8.length - 1 do
		local p = self.pos + PathFinder.NEIGHBOURS8[i]
		if Actor.findChar(p) == nil and (Dungeon.level.passable[p] or Dungeon.level.avoid[p]) then
			candidates:add(p)
		end
	end

	local respawnPoints = Class.make(ArrayList)

	while nMobs > 0 and candidates:size() > 0 do
		local index = Random.index(candidates)

		respawnPoints:add(candidates:removeAt(index))
		nMobs -= 1
	end

	local mobs = Class.make(ArrayList)

	for _, point in respawnPoints do
		local mob = Dungeon.level:createMob()
		while Char.hasProp(mob, Char.Property.LARGE) and not Dungeon.level.openSpace[point] do
			mob = Dungeon.level:createMob()
		end
		if mob ~= nil then
			if mob.state ~= mob.PASSIVE then
				mob.state = mob.WANDERING
			end
			mob.pos = point
			addMob(mob, DELAY)
			mobs:add(mob)
		end
	end

	--important to process the visuals and pressing of cells last, so spawned mobs have a chance to occupy cells first
	local t
	for _, mob in mobs do
		--manually trigger traps first to avoid sfx spam
		t = Dungeon.level.traps:get(mob.pos)
		if t ~= nil and t.active then
			if t.disarmedByActivation then
				t:disarm()
			end
			t:reveal()
			Bestiary.setSeen(Class.of(t))
			Bestiary.countEncounter(Class.of(t))
			t:activate()
		end
		J.ScrollOfTeleportation.appear(mob, mob.pos)
		Dungeon.level:occupyCell(mob)
	end
end

return SummoningTrap
