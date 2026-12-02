-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Corruption.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- restoreFromBundle reads partial_damage with getInt, as the original does.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local AllyBuff = J.AllyBuff
local Corruption = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Corruption", AllyBuff)
Class.implements(Corruption, Buff.DOTbuff)

function Corruption:init()
	AllyBuff.init(self)
	self.type = Buff.buffType.NEGATIVE
	self.announced = true

	self.partialDamage = 0
end

--corrupted enemies are usually fully healed and cleansed of most debuffs
function Corruption.corruptionHeal(target: any)
	target.HP = target.HT
	target.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(target.HT), J.FloatingText.HEALING)
	for _, buff in target:buffs() do
		if buff.type == Buff.buffType.NEGATIVE and not Class.isA(buff, J.SoulMark) then
			buff:detach()
		end
	end
end

function Corruption:attachTo(target: any): boolean
	if AllyBuff.attachTo(self, target) then
		target.needsIncomingDOTUpdate = true
		return true
	end
	return false
end

function Corruption:act(): boolean
	self.partialDamage = f32(self.partialDamage + f32(self.target.HT / 100))
	local damage = Jm.toInt(self.partialDamage)
	self.partialDamage = f32(self.partialDamage - damage)

	if damage > 0 then
		self.target:damage(damage, self)
	end

	self:spend(J.Actor.TICK)
	return true
end

function Corruption:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.DARKENED)
	elseif self.target.invisible == 0 then
		self.target.sprite:remove(J.CharSprite.State.DARKENED)
	end
end

function Corruption:icon(): number
	return J.BuffIndicator.CORRUPT
end

function Corruption:totalIncomingDMG(): number
	return self.target.HT
end

Corruption.PARTIAL_DAMAGE = "partial_damage"

function Corruption:storeInBundle(bundle: any)
	AllyBuff.storeInBundle(self, bundle)
	bundle:put(Corruption.PARTIAL_DAMAGE, self.partialDamage)
end

function Corruption:restoreFromBundle(bundle: any)
	AllyBuff.restoreFromBundle(self, bundle)
	self.partialDamage = bundle:getInt(Corruption.PARTIAL_DAMAGE)
end

return Corruption
