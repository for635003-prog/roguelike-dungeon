-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/MagicalSight.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local MagicalSight = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MagicalSight", FlavourBuff)

MagicalSight.DURATION = 50

MagicalSight.DISTANCE = 12

function MagicalSight:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self._immunities:add(J.Blindness)
end

function MagicalSight:icon(): number
	return J.BuffIndicator.MIND_VISION
end

function MagicalSight:tintIcon(icon: any)
	icon:hardlight(1, 1.67, 1)
end

function MagicalSight:iconFadePercent(): number
	return math.max(0, f32(f32(MagicalSight.DURATION - self:visualcooldown()) / MagicalSight.DURATION))
end

function MagicalSight:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		J.Buff.detach(target, J.Blindness)
		return true
	end
	return false
end

function MagicalSight:detach()
	FlavourBuff.detach(self)
	J.Dungeon.observe()
	J.GameScene.updateFog()
end

return MagicalSight
