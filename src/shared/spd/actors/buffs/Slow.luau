-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Slow.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local Slow = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Slow", FlavourBuff)

Slow.DURATION = 10

function Slow:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Slow:icon(): number
	return J.BuffIndicator.TIME
end

function Slow:tintIcon(icon: any)
	icon:hardlight(1, 0.33, 0.2)
end

function Slow:iconFadePercent(): number
	return math.max(0, f32(f32(Slow.DURATION - self:visualcooldown()) / Slow.DURATION))
end

return Slow
