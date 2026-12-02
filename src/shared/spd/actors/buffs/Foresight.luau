-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Foresight.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Foresight = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Foresight", FlavourBuff)

Foresight.DURATION = 400

Foresight.DISTANCE = 8

function Foresight:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function Foresight:icon(): number
	return J.BuffIndicator.FORESIGHT
end

function Foresight:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		--this way we get a nice VFX sweep on initial activation
		local Dungeon = J.Dungeon
		if target == Dungeon.hero then
			Dungeon.level.mapped[target.pos] = false
			Dungeon.hero:search(false)
		end
		return true
	else
		return false
	end
end

function Foresight:iconFadePercent(): number
	return math.max(0, f32(f32(Foresight.DURATION - self:visualcooldown()) / Foresight.DURATION))
end

return Foresight
