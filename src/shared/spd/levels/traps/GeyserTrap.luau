-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/GeyserTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Trap = J.Trap
local GeyserTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.GeyserTrap", Trap)

-- WandOfBlastWave.throwChar(ch, trajectory, power, closeDoors, collideDmg, cause)
local function throwChar(ch: any, trajectory: any, power: number, closeDoors: boolean, collideDmg: boolean, cause: any)
	local WandOfBlastWave = J.WandOfBlastWave
	WandOfBlastWave.throwChar(ch, trajectory, power, closeDoors, collideDmg, cause)
end

function GeyserTrap:init()
	Trap.init(self)
	self.color = Trap.TEAL
	self.shape = Trap.DIAMOND

	self.centerKnockBackDirection = -1
	self.source = self
end

function GeyserTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Char = J.Char
	local Buff = J.Buff
	local Random = J.Random
	local PathFinder = J.PathFinder
	local Ballistica = J.Ballistica
	local Burning = J.Burning
	local Mob = J.Mob
	local HazardAssistTracker = Trap.HazardAssistTracker
	local PointF = J.PointF
	local pos = self.pos

	J.Splash.at(
		J.DungeonTilemap.tileCenterToWorld(pos),
		f32(-PointF.PI / 2),
		f32(PointF.PI / 2),
		0x5bc1e3,
		100,
		f32(0.01)
	)
	J.Sample.INSTANCE:play(J.Assets.Sounds.GAS, 1, f32(0.75))

	local fire = Dungeon.level.blobs:get(J.Fire)
	PathFinder.buildDistanceMap(pos, J.BArray.not_(Dungeon.level.solid, nil), 2)
	for i = 0, PathFinder.distance.length - 1 do
		-- the original's two branches (selene sees them as the same)
		-- selene: allow(if_same_then_else)
		if PathFinder.distance[i] == 2 and Random.Int(3) > 0 then
			Dungeon.level:setCellToWater(true, i)
			if fire ~= nil then
				fire:clear(i)
			end
		elseif PathFinder.distance[i] < 2 then
			Dungeon.level:setCellToWater(true, i)
			if fire ~= nil then
				fire:clear(i)
			end
		end
	end

	for _, i in PathFinder.NEIGHBOURS8 do
		local ch = Actor.findChar(pos + i)
		if ch ~= nil then
			if self.source == self and Class.isA(ch, Mob) then
				Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
			end

			--does the equivalent of a bomb's damage against fiery enemies.
			if Char.hasProp(ch, Char.Property.FIERY) then
				local dmg = Random.NormalIntRange(5 + self:scalingDepth(), 10 + self:scalingDepth() * 2)
				dmg = Jm.toInt(f32(dmg * f32(0.67)))
				if not ch:isImmune(GeyserTrap) then
					ch:damage(dmg, self)
				end
			end

			if ch:isAlive() then
				if ch:buff(Burning) ~= nil then
					ch:buff(Burning):detach()
				end

				--trace a ballistica to our target (which will also extend past them)
				local trajectory = Class.make(Ballistica, pos, ch.pos, Ballistica.STOP_TARGET)
				--trim it to just be the part that goes past them
				trajectory = Class.make(
					Ballistica,
					trajectory.collisionPos,
					trajectory.path:get(trajectory.path:size() - 1),
					Ballistica.PROJECTILE
				)
				--knock them back along that ballistica
				throwChar(ch, trajectory, 2, true, true, self.source)
			end
		end
	end

	local ch = Actor.findChar(pos)
	if ch ~= nil then
		if self.source == self and Class.isA(ch, Mob) then
			Buff.prolong(ch, HazardAssistTracker, HazardAssistTracker.DURATION)
		end

		local targetpos = -1
		if self.centerKnockBackDirection ~= -1 then
			targetpos = self.centerKnockBackDirection
		elseif ch == Dungeon.hero then
			--if it is the hero, random direction that isn't into a hazard
			local candidates = Class.make(J.ArrayList)
			for _, i in PathFinder.NEIGHBOURS8 do
				--add as a candidate if both cells on the trajectory are safe
				if not Dungeon.level.avoid[pos + i] and not Dungeon.level.avoid[pos + i + i] then
					candidates:add(pos + i)
				end
			end
			if not candidates:isEmpty() then
				targetpos = Random.element(candidates)
			end
		else
			--random direction if it isn't the hero
			targetpos = pos + PathFinder.NEIGHBOURS8[Random.Int(8)]
		end

		--does the equivalent of a bomb's damage against fiery enemies.
		if Char.hasProp(ch, Char.Property.FIERY) then
			local dmg = Random.NormalIntRange(5 + self:scalingDepth(), 10 + self:scalingDepth() * 2)
			if not ch:isImmune(GeyserTrap) then
				ch:damage(dmg, self)
			end
		end

		if ch:isAlive() and targetpos ~= -1 then
			if ch:buff(Burning) ~= nil then
				ch:buff(Burning):detach()
			end
			--trace a ballistica in the direction of our target
			local trajectory = Class.make(Ballistica, pos, targetpos, Ballistica.MAGIC_BOLT)
			--knock them back along that ballistica
			throwChar(ch, trajectory, 2, true, true, self.source)
		end
	end
end

return GeyserTrap
