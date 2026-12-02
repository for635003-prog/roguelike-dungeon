-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/AdrenalineSurge.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its field `boost` shares its name with the method `boost()`, so the field is `_boost`
-- (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local AdrenalineSurge = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.AdrenalineSurge", Buff)

AdrenalineSurge.DURATION = 200

function AdrenalineSurge:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self._boost = 0
	self.interval = 0
end

function AdrenalineSurge:reset(boost: number, interval: number)
	self._boost = boost
	self.interval = interval
	self:spend(f32(interval - self:cooldown()))
end

function AdrenalineSurge:delay(value: number)
	self:spend(value)
end

function AdrenalineSurge:boost(): number
	return self._boost
end

function AdrenalineSurge:act(): boolean
	self._boost -= 1
	if self._boost > 0 then
		self:spend(self.interval)
	else
		self:detach()
	end
	return true
end

function AdrenalineSurge:icon(): number
	return J.BuffIndicator.UPGRADE
end

function AdrenalineSurge:tintIcon(icon: any)
	icon:hardlight(1, 0.5, 0)
end

function AdrenalineSurge:iconFadePercent(): number
	return math.max(0, f32(f32(AdrenalineSurge.DURATION - self:visualcooldown()) / AdrenalineSurge.DURATION))
end

function AdrenalineSurge:iconTextDisplay(): string
	return tostring(Jm.toInt(self:visualcooldown()))
end

function AdrenalineSurge:desc(): string
	return J.Messages.get(self, "desc", self._boost, self:dispTurns(self:visualcooldown()))
end

local BOOST = "boost"
local INTERVAL = "interval"

function AdrenalineSurge:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(BOOST, self._boost)
	bundle:put(INTERVAL, self.interval)
end

function AdrenalineSurge:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self._boost = bundle:getInt(BOOST)
	self.interval = bundle:getFloat(INTERVAL)
end

return AdrenalineSurge
