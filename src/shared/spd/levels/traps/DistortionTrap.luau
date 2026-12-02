-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/DistortionTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The switch's fall-through from case 1 to the default is kept with a flag, and its `continue`
-- after a wraith with another.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Trap = J.Trap
local DistortionTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.DistortionTrap", Trap)

local DELAY = 2

-- GameScene.add(Mob mob, float delay)
local function addMob(mob: any, delay: number)
	J.GameScene.add(mob, delay)
end

function DistortionTrap:init()
	Trap.init(self)
	self.color = Trap.TEAL
	self.shape = Trap.LARGE_DOT
end

function DistortionTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Random = J.Random
	local PathFinder = J.PathFinder
	local Bestiary = J.Bestiary
	local ArrayList = J.ArrayList
	local Reflection = J.Reflection
	local MobSpawner = J.MobSpawner

	local nMobs = 3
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

	local summoned = 0
	for _, point in respawnPoints do
		summoned += 1
		local mob
		local skip = false
		if summoned == 2 then
			local r = Random.Int(4)
			if r == 1 then
				--yes it's intended that these are likely to die right away
				mob = J.Piranha.random()
			elseif r == 2 then
				mob = J.Mimic.spawnAt(point, false)
				mob:stopHiding()
				mob.alignment = Char.Alignment.ENEMY
			elseif r == 3 then
				mob = J.Statue.random(false)
			else
				J.Wraith.spawnAt(point)
				skip = true --wraiths spawn themselves, no need to do more
			end
		elseif summoned == 4 then
			mob = Reflection.newInstance(Random.element(MobSpawner.RARE_ALTS:values()))
		else
			local done = false
			if summoned == 1 then
				if Dungeon.depth ~= 5 and Random.Int(100) == 0 then
					mob = Class.make(J.RatKing)
					done = true
				end
			end
			if not done then
				local floor
				repeat
					floor = Random.Int(25)
				until not Dungeon.bossLevel(floor)
				mob = Reflection.newInstance(MobSpawner.getMobRotation(floor):get(0))
			end
		end

		if skip then
			continue
		end

		if Char.hasProp(mob, Char.Property.LARGE) and not Dungeon.level.openSpace[point] then
			continue
		end

		mob.maxLvl = J.Hero.MAX_LEVEL - 1
		if mob.state ~= mob.PASSIVE then
			mob.state = mob.WANDERING
		end
		mob.pos = point
		addMob(mob, DELAY)
		mobs:add(mob)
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

return DistortionTrap
