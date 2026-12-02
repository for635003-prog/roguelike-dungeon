-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Cripple.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Cripple = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Cripple", FlavourBuff)

Cripple.DURATION = 10

function Cripple:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Cripple:icon(): number
	return J.BuffIndicator.CRIPPLE
end

function Cripple:iconFadePercent(): number
	return math.max(0, f32(f32(Cripple.DURATION - self:visualcooldown()) / Cripple.DURATION))
end

return Cripple
