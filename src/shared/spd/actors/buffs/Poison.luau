-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Poison.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Poison implements Hero.Doom, and Buff.DOTbuff.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local Poison = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Poison", Buff)
Class.implements(Poison, J.Hero.Doom)
Class.implements(Poison, Buff.DOTbuff)

local LEFT = "left"

function Poison:init()
	Buff.init(self)
	self.left = 0

	self.type = Buff.buffType.NEGATIVE
	self.announced = true
end

function Poison:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function Poison:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getFloat(LEFT)
end

function Poison:set(duration: number)
	self.left = math.max(duration, self.left)
	if self.target ~= nil then
		self.target.needsIncomingDOTUpdate = true
	end
end

function Poison:extend(duration: number)
	self.left = f32(self.left + duration)
	if self.target ~= nil then
		self.target.needsIncomingDOTUpdate = true
	end
end

function Poison:delay(turns: number)
	self:spend(turns)
end

function Poison:icon(): number
	return J.BuffIndicator.POISON
end

function Poison:tintIcon(icon: any)
	icon:hardlight(0.6, 0.2, 0.6)
end

function Poison:iconTextDisplay(): string
	return tostring(Jm.toInt(self.left))
end

function Poison:desc(): string
	return J.Messages.get(self, "desc", self:dispTurns(self.left))
end

function Poison:attachTo(target: any): boolean
	if Buff.attachTo(self, target) and target.sprite ~= nil then
		J.CellEmitter.center(target.pos):burst(J.PoisonParticle.SPLASH, 5)
		return true
	else
		return false
	end
end

function Poison:detach()
	self.target.needsIncomingDOTUpdate = true
	Buff.detach(self)
end

function Poison:act(): boolean
	if self.target:isAlive() then
		-- effectively reduces dmg by 1 for every 3 duration
		-- 1, 1, 2, 2, 2, 3, 3, 3, 4
		-- 1, 1, 1, 2, 2, 2, 3, 3, 3
		self.target:damage(Jm.toInt(f32(f32(self.left - 1) / 3)) + 1, self)
		self:spend(J.Actor.TICK)

		self.left = f32(self.left - J.Actor.TICK)
		if self.left <= 0 then
			self:detach()
		end
		self.target.needsIncomingDOTUpdate = true
	else
		self:detach()
	end

	return true
end

function Poison:totalIncomingDMG(): number
	local total = 0
	for i = Jm.toInt(math.ceil(self.left)), 1, -1 do
		total += i // 3 + 1
	end
	return total
end

function Poison:onDeath()
	J.Badges.validateDeathFromPoison()

	J.Dungeon.fail(self)
	J.GLog.n(J.Messages.get(self, "ondeath"))
end

return Poison
