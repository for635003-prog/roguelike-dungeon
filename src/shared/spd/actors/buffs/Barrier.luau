-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Barrier.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local ShieldBuff = J.ShieldBuff
local Barrier = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Barrier", ShieldBuff)

function Barrier:init()
	ShieldBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE

	self.partialLostShield = 0
end

function Barrier:incShield(amt: number?)
	ShieldBuff.incShield(self, amt)
	self.partialLostShield = 0
end

function Barrier:setShield(shield: number)
	ShieldBuff.setShield(self, shield)
	if self:shielding() == shield then
		self.partialLostShield = 0
	end
end

function Barrier:act(): boolean
	self.partialLostShield = f32(
		self.partialLostShield + f32(math.min(1, f32(self:shielding() / 20)) * J.HoldFast.buffDecayFactor(self.target))
	)

	if self.partialLostShield >= 1 then
		self:absorbDamage(1)
		self.partialLostShield = 0
	end

	if self:shielding() <= 0 then
		self:detach()
	end

	self:spend(J.Actor.TICK)

	return true
end

function Barrier:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.SHIELDED)
	elseif self.target:buff(J.Blocking.BlockBuff) == nil then
		self.target.sprite:remove(J.CharSprite.State.SHIELDED)
	end
end

function Barrier:icon(): number
	return J.BuffIndicator.ARMOR
end

function Barrier:tintIcon(icon: any)
	icon:hardlight(0.5, 1, 2)
end

function Barrier:iconTextDisplay(): string
	return tostring(self:shielding())
end

function Barrier:desc(): string
	return J.Messages.get(self, "desc", self:shielding())
end

local PARTIAL_LOST_SHIELD = "partial_lost_shield"

function Barrier:storeInBundle(bundle: any)
	ShieldBuff.storeInBundle(self, bundle)
	bundle:put(PARTIAL_LOST_SHIELD, self.partialLostShield)
end

function Barrier:restoreFromBundle(bundle: any)
	ShieldBuff.restoreFromBundle(self, bundle)
	self.partialLostShield = bundle:getFloat(PARTIAL_LOST_SHIELD)
end

return Barrier
