-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Bless.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Bless = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Bless", FlavourBuff)

Bless.DURATION = 30

function Bless:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.announced = true
end

function Bless:icon(): number
	return J.BuffIndicator.BLESS
end

function Bless:iconFadePercent(): number
	return math.max(0, f32(f32(Bless.DURATION - self:visualcooldown()) / Bless.DURATION))
end

return Bless
