-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Stamina.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local Stamina = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Stamina", FlavourBuff)

Stamina.DURATION = 100

function Stamina:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function Stamina:icon(): number
	return J.BuffIndicator.HASTE
end

function Stamina:tintIcon(icon: any)
	icon:hardlight(0.5, 1, 0.5)
end

function Stamina:iconFadePercent(): number
	return math.max(0, f32(f32(Stamina.DURATION - self:visualcooldown()) / Stamina.DURATION))
end

return Stamina
