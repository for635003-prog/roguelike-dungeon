-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Barkskin.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Its field `level` shares its name with the method `level()`, so the field is `_level`
-- (docs/PORTING.md section 3).

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local Barkskin = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Barkskin", Buff)

function Barkskin:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self._level = 0
	self.interval = 1
end

function Barkskin:act(): boolean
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

function Barkskin:level(): number
	return self._level
end

function Barkskin:set(value: number, time: number)
	if self._level <= value then
		self._level = value
		self.interval = time
		self:spend(f32(f32(time - self:cooldown()) - 1))
	end
end

function Barkskin:delay(value: number)
	self:spend(value)
end

function Barkskin:icon(): number
	return J.BuffIndicator.BARKSKIN
end

function Barkskin:iconFadePercent(): number
	local target = self.target
	if Class.isA(target, J.Hero) then
		local max = Jm.idiv(target.lvl * target:pointsInTalent(J.Talent.BARKSKIN), 2)
		max = math.max(max, 2 + target.lvl // 3)
		return math.max(0, f32((max - self._level) / max))
	end
	return 0
end

function Barkskin:iconTextDisplay(): string
	return tostring(self._level)
end

function Barkskin:desc(): string
	return J.Messages.get(self, "desc", self._level, self:dispTurns(self:visualcooldown()))
end

local LEVEL = "level"
local INTERVAL = "interval"

function Barkskin:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(INTERVAL, self.interval)
	bundle:put(LEVEL, self._level)
end

function Barkskin:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.interval = bundle:getInt(INTERVAL)
	self._level = bundle:getInt(LEVEL)
end

--These two methods allow for multiple instances of barkskin to stack in terms of duration
-- but only the stronger bonus is applied

function Barkskin.currentLevel(ch: any): number
	local level = 0
	for _, b in ch:buffs(Barkskin) do
		level = math.max(level, b._level)
	end
	return level
end

--reset if a matching buff exists, otherwise append
function Barkskin.conditionallyAppend(ch: any, level: number, interval: number)
	for _, b in ch:buffs(Barkskin) do
		if b.interval == interval then
			b:set(level, interval)
			return
		end
	end
	Buff.append(ch, Barkskin):set(level, interval)
end

return Barkskin
