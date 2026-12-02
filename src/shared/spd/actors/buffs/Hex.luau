-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Hex.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Hex = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Hex", FlavourBuff)

Hex.DURATION = 30

function Hex:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Hex:icon(): number
	return J.BuffIndicator.HEX
end

function Hex:iconFadePercent(): number
	return math.max(0, f32(f32(Hex.DURATION - self:visualcooldown()) / Hex.DURATION))
end

return Hex
