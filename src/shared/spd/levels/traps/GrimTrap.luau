-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/traps/GrimTrap.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The anonymous Actor is an Actor with act() assigned (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Trap = J.Trap
local GrimTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.traps.GrimTrap", Trap)

function GrimTrap:init()
	Trap.init(self)
	self.color = Trap.GREY
	self.shape = Trap.LARGE_DOT

	self.canBeHidden = false
	self.avoidsClosedSpaces = true
end

function GrimTrap:activate()
	local trap = self
	local pos = self.pos
	local Actor = J.Actor

	--we handle this inside of a separate actor as the trap may produce a visual effect we need to pause for
	local a = Class.make(Actor)
	a._actPriority = Actor.VFX_PRIO
	a.act = function(this: any): boolean
		local Dungeon = J.Dungeon
		local Hero = J.Hero
		local Ballistica = J.Ballistica
		local Sample = J.Sample
		local Sounds = J.Assets.Sounds

		Actor.remove(this)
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

		if target ~= nil then
			if Class.isA(target, J.Mob) then
				local HazardAssistTracker = Trap.HazardAssistTracker
				J.Buff.prolong(target, HazardAssistTracker, HazardAssistTracker.DURATION)
			end
			local finalTarget = target
			--instant kill, use a mix of current HP and max HP, just like psi blast (for resistances)
			local damage = Jm.round(f32(f32(finalTarget.HT / f32(2)) + f32(finalTarget.HP / f32(2))))

			--can't do more than 90% HT for the hero specifically
			if finalTarget == Dungeon.hero then
				damage = Jm.toInt(math.min(damage, f32(finalTarget.HT * f32(0.9))))
			end

			local finalDmg = damage
			if Dungeon.level.heroFOV[pos] or Dungeon.level.heroFOV[target.pos] then
				-- the bolt's flight: its callback runs when it lands
				local function fly(callback: () -> ())
					local MagicMissile = J.MagicMissile
					finalTarget.sprite.parent:recycle(MagicMissile):reset(
						MagicMissile.SHADOW,
						J.DungeonTilemap.tileCenterToWorld(pos),
						finalTarget.sprite:center(),
						callback
					)
				end
				fly(function()
					finalTarget:damage(finalDmg, trap)
					if finalTarget == Dungeon.hero then
						Sample.INSTANCE:play(Sounds.CURSED)
						if not finalTarget:isAlive() then
							J.Badges.validateDeathFromGrimOrDisintTrap()
							Dungeon.fail(trap)
							J.GLog.n(J.Messages.get(GrimTrap, "ondeath"))
							if trap.reclaimed then
								J.Badges.validateDeathFromFriendlyMagic()
							end
						end
					else
						Sample.INSTANCE:play(Sounds.BURNING)
					end
					finalTarget.sprite:emitter():burst(J.ShadowParticle.UP, 10)
					this:next()
				end)
				return false
			else
				finalTarget:damage(finalDmg, trap)
				return true
			end
		else
			J.CellEmitter.get(pos):burst(J.ShadowParticle.UP, 10)
			Sample.INSTANCE:play(Sounds.BURNING)
			return true
		end
	end
	Actor.add(a)
end

return GrimTrap
