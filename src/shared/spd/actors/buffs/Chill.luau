-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Chill.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Chill = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Chill", FlavourBuff)

Chill.DURATION = 10

function Chill:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Chill:attachTo(target: any): boolean
	J.Buff.detach(target, J.Burning)

	return FlavourBuff.attachTo(self, target)
end

--reduces speed by 10% for every turn remaining, capping at 50%
function Chill:speedFactor(): number
	return math.max(f32(0.5), f32(1 - f32(self:cooldown() * f32(0.1))))
end

function Chill:icon(): number
	return J.BuffIndicator.FROST
end

function Chill:iconFadePercent(): number
	return math.max(0, f32(f32(Chill.DURATION - self:visualcooldown()) / Chill.DURATION))
end

function Chill:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.CHILLED)
	else
		self.target.sprite:remove(J.CharSprite.State.CHILLED)
	end
end

function Chill:desc(): string
	return J.Messages.get(
		self,
		"desc",
		self:dispTurns(),
		J.Messages.decimalFormat("#.##", f32(f32(1 - self:speedFactor()) * 100))
	)
end

return Chill
