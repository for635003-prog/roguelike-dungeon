-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Drowsy.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Drowsy = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Drowsy", FlavourBuff)

Drowsy.DURATION = 5

function Drowsy:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEUTRAL
	self.announced = true
end

function Drowsy:icon(): number
	return J.BuffIndicator.DROWSY
end

function Drowsy:iconFadePercent(): number
	return math.max(0, f32(f32(Drowsy.DURATION - self:visualcooldown()) / Drowsy.DURATION))
end

function Drowsy:attachTo(target: any): boolean
	if not target:isImmune(J.Sleep) and FlavourBuff.attachTo(self, target) then
		return true
	end
	return false
end

function Drowsy:act(): boolean
	J.Buff.affect(self.target, J.MagicalSleep)

	return FlavourBuff.act(self)
end

return Drowsy
