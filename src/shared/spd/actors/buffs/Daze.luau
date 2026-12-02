-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Daze.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Daze = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Daze", FlavourBuff)

Daze.DURATION = 5

function Daze:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Daze:icon(): number
	return J.BuffIndicator.DAZE
end

function Daze:iconFadePercent(): number
	return math.max(0, f32(f32(Daze.DURATION - self:visualcooldown()) / Daze.DURATION))
end

return Daze
