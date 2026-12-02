-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Ooze.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local Ooze = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Ooze", Buff)
Class.implements(Ooze, Buff.DOTbuff)

Ooze.DURATION = 20

local LEFT = "left"
local ACTED = "acted"

function Ooze:init()
	Buff.init(self)
	self.type = Buff.buffType.NEGATIVE
	self.announced = true

	self.left = 0
	self.acted = false -- whether the debuff has done any damage at all yet
end

function Ooze:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
	bundle:put(ACTED, self.acted)
end

function Ooze:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getFloat(LEFT)
	self.acted = bundle:getBoolean(ACTED)
end

function Ooze:icon(): number
	return J.BuffIndicator.OOZE
end

function Ooze:iconFadePercent(): number
	return math.max(0, f32(f32(Ooze.DURATION - self.left) / Ooze.DURATION))
end

function Ooze:iconTextDisplay(): string
	return tostring(Jm.toInt(self.left))
end

function Ooze:desc(): string
	return J.Messages.get(self, "desc", self:dispTurns(self.left))
end

function Ooze:set(left: number)
	self.left = left
	self.acted = false
	if self.target ~= nil then
		self.target.needsIncomingDOTUpdate = true
	end
end

function Ooze:extend(duration: number)
	self.left = f32(self.left + duration)
	if self.target ~= nil then
		self.target.needsIncomingDOTUpdate = true
	end
end

function Ooze:act(): boolean
	local Dungeon = J.Dungeon
	local target = self.target
	-- washing away happens before debuff effects if debuff has gotten to act
	-- the original's branches, two of which detach and two of which deal 1 damage
	-- selene: allow(if_same_then_else)
	if self.acted and Dungeon.level.water[target.pos] and not target.flying then
		self:detach()
	elseif target:isAlive() then
		self.acted = true
		-- selene: allow(if_same_then_else)
		if Dungeon.scalingDepth() > 5 then
			target:damage(1 + Dungeon.scalingDepth() // 5, self)
		elseif Dungeon.scalingDepth() == 5 then
			target:damage(1, self) -- 1 dmg per turn vs Goo
		elseif math.fmod(Jm.toInt(self.left), 2) == 0 then
			target:damage(1, self) -- 0.5 dmg per turn in sewers
		end

		if not target:isAlive() and target == Dungeon.hero then
			Dungeon.fail(self)
			J.GLog.n(J.Messages.get(self, "ondeath"))
		end
		self:spend(J.Actor.TICK)
		self.left = f32(self.left - J.Actor.TICK)
		if self.left <= 0 then
			self:detach()
		end
	else
		self:detach()
	end
	if Dungeon.level.water[target.pos] and not target.flying then
		self:detach()
	end
	target.needsIncomingDOTUpdate = true
	return true
end

function Ooze:detach()
	self.target.needsIncomingDOTUpdate = true
	Buff.detach(self)
end

function Ooze:totalIncomingDMG(): number
	local Dungeon = J.Dungeon
	if Dungeon.scalingDepth() > 5 then
		local dmg = 1 + Dungeon.scalingDepth() // 5
		return Jm.toInt(math.ceil(self.left) * dmg)
	elseif Dungeon.scalingDepth() == 5 then
		return Jm.toInt(math.ceil(self.left))
	else
		return Jm.toInt(math.ceil(self.left) / 2)
	end
end

return Ooze
