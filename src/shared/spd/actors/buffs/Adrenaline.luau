-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Adrenaline.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Adrenaline = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Adrenaline", FlavourBuff)

function Adrenaline:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE

	self.announced = true
end

Adrenaline.DURATION = 10

function Adrenaline:icon(): number
	return J.BuffIndicator.UPGRADE
end

function Adrenaline:tintIcon(icon: any)
	icon:hardlight(1, 0, 0)
end

function Adrenaline:iconFadePercent(): number
	return math.max(0, f32(f32(Adrenaline.DURATION - self:visualcooldown()) / Adrenaline.DURATION))
end

return Adrenaline
