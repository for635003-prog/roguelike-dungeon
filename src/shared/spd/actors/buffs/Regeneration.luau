-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Regeneration.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Floats are rounded to float32 at every step, as the original's.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local Regeneration = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Regeneration", Buff)

local REGENERATION_DELAY = 10 -- 1HP every 10 turns

function Regeneration:init()
	Buff.init(self)
	-- unlike other buffs, this one acts after the hero and takes priority against other effects
	-- healing is much more useful if you get some of it off before taking damage
	self._actPriority = J.Actor.HERO_PRIO - 1

	self.partialRegen = 0
end

function Regeneration:act(): boolean
	local Dungeon = J.Dungeon
	local target = self.target
	if target:isAlive() then
		-- if other trinkets ever get buffs like this should probably make the buff attaching
		-- behaviour more like wands/rings/artifacts
		if J.ChaoticCenser.averageTurnsUntilGas() ~= -1 then
			Buff.affect(Dungeon.hero, J.ChaoticCenser.CenserGasTracker)
		end

		if Regeneration.regenOn() and target.HP < self:regencap() and not target:isStarving() then
			local chaliceCursed = false
			local chaliceLevel = -1
			local MagicImmune = J.MagicImmune
			if target:buff(MagicImmune) == nil then
				local chaliceRegen = J.ChaliceOfBlood.chaliceRegen
				local SpiritFormBuff = J.SpiritForm.SpiritFormBuff
				if Dungeon.hero:buff(chaliceRegen) ~= nil then
					chaliceCursed = Dungeon.hero:buff(chaliceRegen):isCursed()
					chaliceLevel = Dungeon.hero:buff(chaliceRegen):itemLevel()
				elseif
					Dungeon.hero:buff(SpiritFormBuff) ~= nil
					and Class.isA(Dungeon.hero:buff(SpiritFormBuff):artifact(), J.ChaliceOfBlood)
				then
					chaliceLevel = J.SpiritForm.artifactLevel()
				end
			end

			local delay = REGENERATION_DELAY
			if chaliceLevel ~= -1 and target:buff(MagicImmune) == nil then
				if chaliceCursed then
					delay = f32(delay * 1.5)
				else
					-- 15% boost at +0, scaling to a 500% boost at +10
					delay = f32(delay - f32(f32(1.33) + f32(chaliceLevel * f32(0.667))))

					-- affected by recharge speed boosts
					delay = f32(delay / J.Artifact.rechargeSpeedMultiplier(target))
				end
			end

			-- salt cube is turned off while regen is disabled.
			if target:buff(J.LockedFloor) == nil then
				delay = f32(delay / J.SaltCube.healthRegenMultiplier())
			end

			self.partialRegen = f32(self.partialRegen + f32(1 / delay))

			if self.partialRegen >= 1 then
				target.HP += Jm.toInt(self.partialRegen)
				self.partialRegen = f32(self.partialRegen - Jm.toInt(self.partialRegen))
				if target.HP >= self:regencap() then
					target.HP = self:regencap()
					target.resting = false
				end
			end
		end

		self:spend(J.Actor.TICK)
	else
		self:diactivate()
	end

	return true
end

function Regeneration:regencap(): number
	return self.target.HT
end

function Regeneration.regenOn(): boolean
	local lock = J.Dungeon.hero:buff(J.LockedFloor)
	if lock ~= nil and not lock:regenOn() then
		return false
	end
	return true
end

Regeneration.PARTIAL_REGEN = "partial_regen"

function Regeneration:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(Regeneration.PARTIAL_REGEN, self.partialRegen)
end

function Regeneration:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.partialRegen = bundle:getFloat(Regeneration.PARTIAL_REGEN)
end

return Regeneration
