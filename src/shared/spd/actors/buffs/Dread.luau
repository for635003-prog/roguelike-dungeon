-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Dread.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local Dread = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Dread", Buff)

Dread.DURATION = 20

function Dread:init()
	Buff.init(self)
	self.left = Jm.toInt(Dread.DURATION)
	self.object = 0

	self.type = Buff.buffType.NEGATIVE
	self.announced = true

	self._immunities:add(J.Terror)
end

--dread overrides terror
function Dread:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		Buff.detach(target, J.Terror)
		return true
	else
		return false
	end
end

function Dread:act(): boolean
	local target = self.target
	local Dungeon = J.Dungeon
	if not Dungeon.level.heroFOV[target.pos] and Dungeon.level:distance(target.pos, Dungeon.hero.pos) >= 6 then
		if Class.isA(target, J.Mob) then
			target.EXP = Jm.idiv(target.EXP, 2)
		end
		target:destroy()
		target.sprite:killAndErase()
		Dungeon.level.mobs:remove(target)
	else
		self.left -= 1
		if self.left <= 0 then
			self:detach()
		end
	end

	self:spend(J.Actor.TICK)
	return true
end

function Dread:extend(duration: number)
	-- int += float: the sum as a float, cast back to int
	self.left = Jm.toInt(f32(self.left + duration))
end

local LEFT = "left"
local OBJECT = "object"

function Dread:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
	bundle:put(OBJECT, self.object)
end

function Dread:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.object = bundle:getInt(OBJECT)
	self.left = bundle:getInt(LEFT)
end

function Dread:icon(): number
	return J.BuffIndicator.TERROR
end

function Dread:iconFadePercent(): number
	return math.max(0, f32((Dread.DURATION - self.left) / Dread.DURATION))
end

function Dread:iconTextDisplay(): string
	return tostring(self.left)
end

function Dread:tintIcon(icon: any)
	icon:hardlight(1, 0, 0)
end

function Dread:desc(): string
	return J.Messages.get(self, "desc", self.left)
end

function Dread:recover()
	self.left -= 5
	if self.left <= 0 then
		self:detach()
	end
end

return Dread
