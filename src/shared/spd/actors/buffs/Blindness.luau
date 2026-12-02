-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Blindness.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Blindness = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Blindness", FlavourBuff)

Blindness.DURATION = 10

function Blindness:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Blindness:detach()
	FlavourBuff.detach(self)
	J.Dungeon.observe()
end

function Blindness:icon(): number
	return J.BuffIndicator.BLINDNESS
end

function Blindness:iconFadePercent(): number
	return math.max(0, f32(f32(Blindness.DURATION - self:visualcooldown()) / Blindness.DURATION))
end

return Blindness
