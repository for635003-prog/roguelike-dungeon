-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Bleeding.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its field `level` shares its name with the method `level()`, so the field is `_level`
-- (docs/PORTING.md section 3). set(level) and set(level, source) are one method.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local Bleeding = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bleeding", Buff)
Class.implements(Bleeding, Buff.DOTbuff)

function Bleeding:init()
	Buff.init(self)
	self.type = Buff.buffType.NEGATIVE
	self.announced = true

	self._level = 0

	--used in specific cases where the source of the bleed is important for death logic
	self.source = nil
end

function Bleeding:level(): number
	return self._level
end

local LEVEL = "level"
local SOURCE = "source"

function Bleeding:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEVEL, self._level)
	bundle:put(SOURCE, self.source)
end

function Bleeding:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self._level = bundle:getFloat(LEVEL)
	self.source = bundle:getClass(SOURCE)
end

function Bleeding:set(level: number, source: any?)
	--previously bleed would reduce them dmg, now it dmgs then reduces.
	--this is essentially pre-calculating the first loss of bleed dmg.
	--this helps the total incoming DOT calculation be more consistent
	--avg. total damage is 3x the initial level, and becomes 4x the level with this pre-calc
	level = J.Random.NormalFloat(f32(level / 2), level)
	if self._level < level then
		self._level = math.max(self._level, level)
		self.source = source
	end
	if self.target ~= nil then
		self.target.needsIncomingDOTUpdate = true
	end
end

function Bleeding:extend(amount: number)
	self._level = f32(self._level + amount)
end

function Bleeding:icon(): number
	return J.BuffIndicator.BLEEDING
end

function Bleeding:iconTextDisplay(): string
	return tostring(Jm.round(self._level))
end

function Bleeding:act(): boolean
	local target = self.target
	if target:isAlive() then
		local dmg = Jm.round(self._level)
		if dmg > 0 then
			target:damage(dmg, self)
			if target.sprite.visible then
				local PointF = J.PointF
				J.Splash.at(
					target.sprite:center(),
					f32(-PointF.PI / 2),
					f32(PointF.PI / 6),
					target.sprite:blood(),
					math.min(10 * dmg // target.HT, 10)
				)
			end

			local Dungeon = J.Dungeon
			if target == Dungeon.hero and not target:isAlive() then
				if self.source == J.Chasm then
					J.Badges.validateDeathFromFalling()
				elseif self.source == J.Sacrificial then
					J.Badges.validateDeathFromFriendlyMagic()
				end
				Dungeon.fail(self)
				J.GLog.n(J.Messages.get(self, "ondeath"))
			end

			if self.source == J.Sickle.HarvestBleedTracker and not target:isAlive() then
				J.MeleeWeapon.onAbilityKill(Dungeon.hero, target)
			end

			self:spend(J.Actor.TICK)
		end

		self._level = J.Random.NormalFloat(f32(self._level / 2), self._level)
		if Jm.round(self._level) <= 0 then
			self:detach()
		end

		target.needsIncomingDOTUpdate = true
	else
		self:detach()
	end

	return true
end

function Bleeding:detach()
	self.target.needsIncomingDOTUpdate = true
	Buff.detach(self)
end

function Bleeding:desc(): string
	return J.Messages.get(self, "desc", Jm.round(self._level))
end

function Bleeding:totalIncomingDMG(): number
	--we reduce level after applying damage, otherwise this would be level*3
	--note that we also reduce level when applying bleed initially, to simulate old behaviour
	return Jm.round(f32(self._level * 4)) --average damage
end

return Bleeding
