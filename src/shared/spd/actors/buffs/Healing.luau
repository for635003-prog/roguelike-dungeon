-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Healing.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- setHeal(amount, percent, flat) and setHeal(amount, percent, flat, applyVialEffect) are one
-- method: applyVialEffect defaults to false.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local Healing = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Healing", Buff)

function Healing:init()
	Buff.init(self)
	self.healingLeft = 0

	self.percentHealPerTick = 0
	self.flatHealPerTick = 0

	self.bloodVialLimitingLevel = -1

	--unlike other buffs, this one acts after the hero and takes priority against other effects
	--healing is much more useful if you get some of it off before taking damage
	self._actPriority = J.Actor.HERO_PRIO - 1

	self.type = Buff.buffType.POSITIVE
end

function Healing:act(): boolean
	local target = self.target
	local Hero = J.Hero

	if target.HP < target.HT then
		target.HP = math.min(target.HT, target.HP + self:healingThisTick())

		if target.HP == target.HT and Class.isA(target, Hero) then
			target.resting = false
		end
	end

	target.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, tostring(self:healingThisTick()), J.FloatingText.HEALING)
	self.healingLeft -= self:healingThisTick()

	if self.healingLeft <= 0 then
		if Class.isA(target, Hero) then
			target.resting = false
		end
		self:detach()
	end

	self:spend(J.Actor.TICK)

	return true
end

function Healing:healingThisTick(): number
	local heal = Jm.toInt(
		J.GameMath.gate(
			1,
			Jm.round(f32(self.healingLeft * self.percentHealPerTick)) + self.flatHealPerTick,
			self.healingLeft
		)
	)
	if self.bloodVialLimitingLevel ~= -1 then
		local VialOfBlood = J.VialOfBlood
		if heal > VialOfBlood.maxHealPerTurn(self.bloodVialLimitingLevel) then
			heal = VialOfBlood.maxHealPerTurn(self.bloodVialLimitingLevel)
		end
	end
	return heal
end

function Healing:setHeal(amount: number, percentPerTick: number, flatPerTick: number, applyVialEffect: boolean?)
	if applyVialEffect and J.VialOfBlood.delayBurstHealing() then
		local VialOfBlood = J.VialOfBlood
		amount = Jm.round(f32(amount * VialOfBlood.totalHealMultiplier()))
		self.bloodVialLimitingLevel = VialOfBlood.bloodVialLevel()
	else
		self.bloodVialLimitingLevel = -1
	end
	--multiple sources of healing do not overlap, but do combine the best of their properties
	self.healingLeft = math.max(self.healingLeft, amount)
	self.percentHealPerTick = math.max(self.percentHealPerTick, percentPerTick)
	self.flatHealPerTick = math.max(self.flatHealPerTick, flatPerTick)
end

function Healing:increaseHeal(amount: number)
	self.healingLeft += amount
end

function Healing:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.HEALING)
	else
		self.target.sprite:remove(J.CharSprite.State.HEALING)
	end
end

local LEFT = "left"
local PERCENT = "percent"
local FLAT = "flat"
local VIAL_LEVEL = "vial_level"

function Healing:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.healingLeft)
	bundle:put(PERCENT, self.percentHealPerTick)
	bundle:put(FLAT, self.flatHealPerTick)
	bundle:put(VIAL_LEVEL, self.bloodVialLimitingLevel)
end

function Healing:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.healingLeft = bundle:getInt(LEFT)
	self.percentHealPerTick = bundle:getFloat(PERCENT)
	self.flatHealPerTick = bundle:getInt(FLAT)
	--pre-v4.0
	if bundle:contains(VIAL_LEVEL) then
		self.bloodVialLimitingLevel = bundle:getInt(VIAL_LEVEL)
	end
end

function Healing:icon(): number
	return J.BuffIndicator.HEALING
end

function Healing:iconTextDisplay(): string
	return tostring(self.healingLeft)
end

function Healing:desc(): string
	return J.Messages.get(self, "desc", self:healingThisTick(), self.healingLeft)
end

return Healing
