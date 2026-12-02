-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Corrosion.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Another class of the original is called Corrosion, so this one is reached as
-- J.get("spd/actors/buffs/Corrosion") (docs/PORTING.md section 3). Corrosion implements Hero.Doom
-- and Buff.DOTbuff. set(duration, damage) and set(duration, damage, source) are one method.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local Corrosion = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Corrosion", Buff)
Class.implements(Corrosion, J.Hero.Doom)
Class.implements(Corrosion, Buff.DOTbuff)

local DAMAGE = "damage"
local LEFT = "left"
local SOURCE = "source"

function Corrosion:init()
	Buff.init(self)
	self.damage = 1
	self.left = 0

	--used in specific cases where the source of the corrosion is important for death logic
	self.source = nil

	self.type = Buff.buffType.NEGATIVE
	self.announced = true
end

function Corrosion:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(DAMAGE, self.damage)
	bundle:put(LEFT, self.left)
	bundle:put(SOURCE, self.source)
end

function Corrosion:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.damage = bundle:getFloat(DAMAGE)
	self.left = bundle:getFloat(LEFT)
	self.source = bundle:getClass(SOURCE)
end

function Corrosion:set(duration: number, damage: number, source: any?)
	self.left = math.max(duration, self.left)
	if self.damage < damage then
		self.damage = damage
	end
	self.source = source
	if self.target ~= nil then
		self.target.needsIncomingDOTUpdate = true
	end
end

function Corrosion:extend(duration: number)
	self.left = f32(self.left + duration)
	if self.target ~= nil then
		self.target.needsIncomingDOTUpdate = true
	end
end

function Corrosion:icon(): number
	return J.BuffIndicator.POISON
end

function Corrosion:tintIcon(icon: any)
	icon:hardlight(1, 0.5, 0)
end

function Corrosion:iconTextDisplay(): string
	return tostring(Jm.toInt(self.damage))
end

function Corrosion:desc(): string
	return J.Messages.get(self, "desc", self:dispTurns(self.left), Jm.toInt(self.damage))
end

function Corrosion:act(): boolean
	local target = self.target
	if target:isAlive() then
		target:damage(Jm.toInt(self.damage), self)
		if self.damage < (J.Dungeon.scalingDepth() // 2) + 2 then
			self.damage = f32(self.damage + 1)
		else
			self.damage = f32(self.damage + 0.5)
		end
		self:spend(J.Actor.TICK)
		self.left = f32(self.left - J.Actor.TICK)
		if self.left <= 0 then
			self:detach()
		end
	else
		self:detach()
	end
	target.needsIncomingDOTUpdate = true
	return true
end

function Corrosion:detach()
	self.target.needsIncomingDOTUpdate = true
	Buff.detach(self)
end

function Corrosion:onDeath()
	if self.source == J.WandOfCorrosion then
		J.Badges.validateDeathFromFriendlyMagic()
	end
	J.Dungeon.fail(self)
	J.GLog.n(J.Messages.get(self, "ondeath"))
end

function Corrosion:totalIncomingDMG(): number
	local total = 0
	local curDMG = self.damage
	for _ = Jm.toInt(math.ceil(self.left)), 1, -1 do
		total += Jm.toInt(curDMG)
		if curDMG < (J.Dungeon.scalingDepth() // 2) + 2 then
			curDMG = f32(curDMG + 1)
		else
			curDMG = f32(curDMG + 0.5)
		end
	end
	return total
end

return Corrosion
