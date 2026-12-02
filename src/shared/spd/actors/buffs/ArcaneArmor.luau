-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/ArcaneArmor.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A magical version of barkskin, essentially. Its field `level` shares its name with the method
-- `level()`, so the field is `_level` (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local ArcaneArmor = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ArcaneArmor", Buff)

function ArcaneArmor:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self._level = 0
	self.interval = 1
end

function ArcaneArmor:act(): boolean
	if self.target:isAlive() then
		self:spend(self.interval)
		self._level -= 1
		if self._level <= 0 then
			self:detach()
		end
	else
		self:detach()
	end

	return true
end

function ArcaneArmor:level(): number
	return self._level
end

function ArcaneArmor:set(value: number, time: number)
	--decide whether to override, preferring high value + low interval
	if math.sqrt(self.interval) * self._level < math.sqrt(time) * value then
		self._level = value
		self.interval = time
		self:spend(f32(f32(time - self:cooldown()) - 1))
	end
end

function ArcaneArmor:delay(value: number)
	self:spend(value)
end

function ArcaneArmor:icon(): number
	return J.BuffIndicator.ARMOR
end

function ArcaneArmor:tintIcon(icon: any)
	icon:hardlight(1, 0.5, 2)
end

function ArcaneArmor:iconFadePercent(): number
	if Class.isA(self.target, J.Hero) then
		local max = self.target.lvl // 2 + 5
		return f32((max - self._level) / max)
	end
	return 0
end

function ArcaneArmor:iconTextDisplay(): string
	return tostring(self._level)
end

function ArcaneArmor:desc(): string
	return J.Messages.get(self, "desc", self._level, self:dispTurns(self:visualcooldown()))
end

local LEVEL = "level"
local INTERVAL = "interval"

function ArcaneArmor:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(INTERVAL, self.interval)
	bundle:put(LEVEL, self._level)
end

function ArcaneArmor:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.interval = bundle:getInt(INTERVAL)
	self._level = bundle:getInt(LEVEL)
end

return ArcaneArmor
