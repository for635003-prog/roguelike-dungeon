-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/ShieldBuff.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Abstract in Java. Its field `shielding` shares its name with the method `shielding()`, so the
-- field is `_shielding` (docs/PORTING.md section 3). incShield() and incShield(amt), decShield()
-- and decShield(amt) are one method each: no amount is 1.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Buff = J.Buff
local ShieldBuff = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ShieldBuff", Buff)

function ShieldBuff:init()
	Buff.init(self)
	self._shielding = 0

	--higher priority shielding buffs are consumed first if multiple exist
	--currently we have the following:
	-- 2: relatively weak and short term shields like blocking buff
	-- 1: larger but still short-term shields from Cleric's ascended form
	-- 0: everything else, mostly the various sources of generic barrier
	self.shieldUsePriority = 0

	self.detachesAtZero = true
end

function ShieldBuff:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		target.needsShieldUpdate = true
		return true
	else
		return false
	end
end

function ShieldBuff:detach()
	self.target.needsShieldUpdate = true
	Buff.detach(self)
end

function ShieldBuff:shielding(): number
	return self._shielding
end

function ShieldBuff:setShield(shield: number)
	if self._shielding <= shield then
		self._shielding = shield
	end
	if self.target ~= nil then
		self.target.needsShieldUpdate = true
	end
end

function ShieldBuff:incShield(amt: number?)
	self._shielding += if amt == nil then 1 else amt
	if self.target ~= nil then
		self.target.needsShieldUpdate = true
	end
end

--doesn't add shield, but postpones it deteriorating
function ShieldBuff:delay(value: number)
	self:spend(value)
end

function ShieldBuff:decShield(amt: number?)
	self._shielding -= if amt == nil then 1 else amt
	if self.target ~= nil then
		self.target.needsShieldUpdate = true
	end
end

--returns the amount of damage leftover
function ShieldBuff:absorbDamage(dmg: number): number
	if self._shielding >= dmg then
		self._shielding -= dmg
		dmg = 0
	else
		dmg -= self._shielding
		self._shielding = 0
	end
	if self._shielding <= 0 and self.detachesAtZero then
		self:detach()
	end
	if self.target ~= nil then
		self.target.needsShieldUpdate = true
	end
	return dmg
end

function ShieldBuff.processDamage(target: any, damage: number, src: any): number
	--hunger damage is not affected by shielding
	if Class.isA(src, J.Hunger) then
		return damage
	end

	local buffs = Class.make(J.ArrayList, target:buffs(ShieldBuff))
	if not buffs:isEmpty() then
		--sort in descending order based on shield use priority
		J.Collections.sort(buffs, function(a: any, b: any): number
			return b.shieldUsePriority - a.shieldUsePriority
		end)
		for _, buff in buffs do
			if buff:shielding() <= 0 then
				continue
			end
			damage = buff:absorbDamage(damage)
			if buff:shielding() <= 0 then
				local Talent = J.Talent
				if Class.isA(target, J.Hero) and target:hasTalent(Talent.PROVOKED_ANGER) then
					Buff.affect(target, J.Talent.ProvokedAngerTracker, 5)
				end
			end
			if damage == 0 then
				break
			end
		end
	end

	return damage
end

local SHIELDING = "shielding"

function ShieldBuff:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(SHIELDING, self._shielding)
end

function ShieldBuff:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self._shielding = bundle:getInt(SHIELDING)
end

return ShieldBuff
