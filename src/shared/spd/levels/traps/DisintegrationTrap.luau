-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/DisintegrationTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Trap = J.Trap
local DisintegrationTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.DisintegrationTrap", Trap)

function DisintegrationTrap:init()
	Trap.init(self)
	self.color = Trap.VIOLET
	self.shape = Trap.CROSSHAIR

	self.canBeHidden = false
	self.avoidsClosedSpaces = true
end

function DisintegrationTrap:activate()
	local Dungeon = J.Dungeon
	local Actor = J.Actor
	local Hero = J.Hero
	local Ballistica = J.Ballistica
	local pos = self.pos

	local target = Actor.findChar(pos)

	--find the closest char that can be aimed at
	--can't target beyond view distance, with a min of 6 (torch range)
	--add 0.5 for better consistency with vision radius shape
	local range = f32(math.max(6, Dungeon.level.viewDistance) + f32(0.5))
	if target == nil then
		local closestDist = Jm.FLOAT_MAX
		for _, ch in Actor.chars() do
			if not ch:isAlive() then
				continue
			end
			local curDist = f32(Dungeon.level:trueDistance(pos, ch.pos))
			--invis targets are considered to be at max range
			if ch.invisible > 0 then
				curDist = math.max(curDist, range)
			end
			local bolt = Class.make(Ballistica, pos, ch.pos, Ballistica.PROJECTILE)
			if
				bolt.collisionPos == ch.pos
				and (curDist < closestDist or (curDist == closestDist and Class.isA(target, Hero)))
			then
				target = ch
				closestDist = curDist
			end
		end
		if closestDist > range then
			target = nil
		end
	end

	local heap = Dungeon.level.heaps:get(pos)
	if heap ~= nil then
		heap:explode()
	end

	if target ~= nil then
		if Class.isA(target, J.Mob) then
			local HazardAssistTracker = Trap.HazardAssistTracker
			J.Buff.prolong(target, HazardAssistTracker, HazardAssistTracker.DURATION)
		end
		if Dungeon.level.heroFOV[pos] or Dungeon.level.heroFOV[target.pos] then
			local Sample = J.Sample
			Sample.INSTANCE:play(J.Assets.Sounds.RAY)
			J.ShatteredPixelDungeon
				.scene()
				:add(Class.make(J.Beam.DeathRay, J.DungeonTilemap.tileCenterToWorld(pos), target.sprite:center()))
			Sample.INSTANCE:play(J.Assets.Sounds.RAY)
		end
		target:damage(J.Random.NormalIntRange(30, 50) + self:scalingDepth(), self)
		if target == Dungeon.hero then
			local hero = target
			if not hero:isAlive() then
				J.Badges.validateDeathFromGrimOrDisintTrap()
				Dungeon.fail(self)
				J.GLog.n(J.Messages.get(self, "ondeath"))
				if self.reclaimed then
					J.Badges.validateDeathFromFriendlyMagic()
				end
			end
		end
	end
end

return DisintegrationTrap
