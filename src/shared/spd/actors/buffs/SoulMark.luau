-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/SoulMark.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local SoulMark = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.SoulMark", FlavourBuff)

SoulMark.DURATION = 10

function SoulMark:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function SoulMark:icon(): number
	return J.BuffIndicator.INVERT_MARK
end

function SoulMark:tintIcon(icon: any)
	icon:hardlight(0.5, 0.2, 1)
end

function SoulMark:iconFadePercent(): number
	return math.max(0, f32(f32(SoulMark.DURATION - self:visualcooldown()) / SoulMark.DURATION))
end

function SoulMark:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.MARKED)
	else
		self.target.sprite:remove(J.CharSprite.State.MARKED)
	end
end

return SoulMark
