-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Haste.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Haste = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Haste", FlavourBuff)

Haste.DURATION = 20

function Haste:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function Haste:icon(): number
	return J.BuffIndicator.HASTE
end

function Haste:tintIcon(icon: any)
	icon:hardlight(1, 0.8, 0)
end

function Haste:iconFadePercent(): number
	return math.max(0, f32(f32(Haste.DURATION - self:visualcooldown()) / Haste.DURATION))
end

return Haste
