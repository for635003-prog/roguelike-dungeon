-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Roots.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local Roots = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Roots", FlavourBuff)

Roots.DURATION = 5

function Roots:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Roots:attachTo(target: any): boolean
	if not target.flying and FlavourBuff.attachTo(self, target) then
		target.rooted = true
		return true
	else
		return false
	end
end

function Roots:detach()
	self.target.rooted = false
	FlavourBuff.detach(self)
end

function Roots:icon(): number
	return J.BuffIndicator.ROOTS
end

function Roots:iconFadePercent(): number
	return math.max(0, f32(f32(Roots.DURATION - self:visualcooldown()) / Roots.DURATION))
end

return Roots
