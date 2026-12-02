-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/CounterBuff.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A buff whose only purposes is to keep track of a count of some form. Its private field `count`
-- shares its name with the method `count()`, so the field is `_count` (docs/PORTING.md section 3).
-- count() also stands for Buff's static count(target, class, count), which CounterBuff inherits:
-- given a class it is the static one, as Shadows.prolong is (section 9).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local CounterBuff = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.CounterBuff", Buff)

function CounterBuff:init()
	Buff.init(self)
	self._count = 0
end

function CounterBuff:countUp(inc: number)
	self._count = f32(self._count + inc)
end

function CounterBuff:countDown(inc: number)
	self._count = f32(self._count - inc)
end

function CounterBuff.count(self: any, buffclass: any?, count: number?): any
	if buffclass ~= nil then
		return Buff.count(self, buffclass, count :: number)
	end
	return self._count
end

local COUNT = "count"

function CounterBuff:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(COUNT, self._count)
end

function CounterBuff:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self._count = bundle:getFloat(COUNT)
end

return CounterBuff
