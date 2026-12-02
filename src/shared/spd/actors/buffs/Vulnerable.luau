-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Vulnerable.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local Vulnerable = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Vulnerable", FlavourBuff)

Vulnerable.DURATION = 20

function Vulnerable:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Vulnerable:icon(): number
	return J.BuffIndicator.VULNERABLE
end

function Vulnerable:iconFadePercent(): number
	return math.max(0, f32(f32(Vulnerable.DURATION - self:visualcooldown()) / Vulnerable.DURATION))
end

return Vulnerable
