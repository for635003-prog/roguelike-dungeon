-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/PoisonDartTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous Actor is an Actor with act() assigned (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Trap = J.Trap
local PoisonDartTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.PoisonDartTrap", Trap)

function PoisonDartTrap:init()
	Trap.init(self)
	self.color = Trap.GREEN
	self.shape = Trap.CROSSHAIR

	self.canBeHidden = false
	self.avoidsClosedSpaces = true
end

function PoisonDartTrap:poisonAmount(): number
	return 9 + Jm.round(f32(2 * self:scalingDepth() / f32(3)))
end

function PoisonDartTrap:canTarget(_ch: any): boolean
	return true
end

function PoisonDartTrap:activate()
	local trap = self
	local pos = self.pos
	local Actor = J.Actor

	--we handle this inside of a separate actor as the trap may produce a visual effect we need to pause for
	local a = Class.make(Actor)
	a._actPriority = Actor.VFX_PRIO
	a.act = function(this: any): boolean
		local Dungeon = J.Dungeon
		local Hero = J.Hero
		local Random = J.Random
		local Ballistica = J.Ballistica
		local Buff = J.Buff
		local Poison = J.Poison

		Actor.remove(this)
		local target = Actor.findChar(pos)

		if target ~= nil and not trap:canTarget(target) then
			target = nil
		end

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
					trap:canTarget(ch)
					and bolt.collisionPos == ch.pos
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

		if target ~= nil then
			if Class.isA(target, J.Mob) then
				local HazardAssistTracker = Trap.HazardAssistTracker
				Buff.prolong(target, HazardAssistTracker, HazardAssistTracker.DURATION)
			end
			local finalTarget = target
			if Dungeon.level.heroFOV[pos] or Dungeon.level.heroFOV[target.pos] then
				-- the dart's flight: its callback runs when it lands
				local function fly(callback: () -> ())
					J.ShatteredPixelDungeon
						.scene()
						:recycle(J.MissileSprite)
						:reset(pos, finalTarget.sprite, Class.make(J.PoisonDart), callback)
				end
				fly(function()
					local dmg = Random.NormalIntRange(4, 8) - finalTarget:drRoll()
					finalTarget:damage(dmg, trap)
					if finalTarget == Dungeon.hero then
						--for the poison dart traps in the Tengu fight
						if Dungeon.depth == 10 then
							local Statistics = J.Statistics
							Statistics.qualifiedForBossChallengeBadge = false
							Statistics.bossScores[1] -= 100
						end
						if not finalTarget:isAlive() then
							Dungeon.fail(trap)
							J.GLog.n(J.Messages.get(PoisonDartTrap, "ondeath"))
							if trap.reclaimed then
								J.Badges.validateDeathFromFriendlyMagic()
							end
						end
					end
					Buff.affect(finalTarget, Poison):set(trap:poisonAmount())
					J.Sample.INSTANCE:play(J.Assets.Sounds.HIT, 1, 1, Random.Float(f32(0.8), f32(1.25)))
					finalTarget.sprite:bloodBurstA(finalTarget.sprite:center(), dmg)
					finalTarget.sprite:flash()
					this:next()
				end)
				return false
			else
				finalTarget:damage(Random.NormalIntRange(4, 8) - finalTarget:drRoll(), trap)
				Buff.affect(finalTarget, Poison):set(trap:poisonAmount())
				return true
			end
		else
			return true
		end
	end
	Actor.add(a)
end

return PoisonDartTrap
