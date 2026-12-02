-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/FrostImbue.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local FrostImbue = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.FrostImbue", FlavourBuff)

FrostImbue.DURATION = 50

function FrostImbue:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self.announced = true

	self._immunities:add(J.Frost)
	self._immunities:add(J.Chill)
end

function FrostImbue:proc(enemy: any)
	J.Buff.affect(enemy, J.Chill, 3)
	enemy.sprite:emitter():burst(J.SnowParticle.FACTORY, 3)
end

function FrostImbue:icon(): number
	return J.BuffIndicator.IMBUE
end

function FrostImbue:tintIcon(icon: any)
	icon:hardlight(0, 2, 3)
end

function FrostImbue:iconFadePercent(): number
	return math.max(0, f32(f32(FrostImbue.DURATION - self:visualcooldown()) / FrostImbue.DURATION))
end

function FrostImbue:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		J.Buff.detach(target, J.Frost)
		J.Buff.detach(target, J.Chill)
		return true
	else
		return false
	end
end

return FrostImbue
