-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Levitation.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local Levitation = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Levitation", FlavourBuff)

Levitation.DURATION = 20

function Levitation:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function Levitation:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		target.flying = true
		J.Buff.detach(target, J.Roots)
		return true
	else
		return false
	end
end

function Levitation:detach()
	self.target.flying = false
	FlavourBuff.detach(self)
	-- only press tiles if we're current in the game screen
	if Class.isA(J.ShatteredPixelDungeon.scene(), J.GameScene) then
		J.Dungeon.level:occupyCell(self.target)
	end
end

-- used to determine if levitation is about to end
function Levitation:detachesWithinDelay(delay: number): boolean
	if self.target:buff(J.Swiftthistle.TimeBubble) ~= nil then
		return false
	end

	if self.target:buff(J.TimekeepersHourglass.timeFreeze) ~= nil then
		return false
	end

	return self:cooldown() < delay
end

function Levitation:icon(): number
	return J.BuffIndicator.LEVITATION
end

function Levitation:tintIcon(icon: any)
	icon:hardlight(1, 2.1, 2.5)
end

function Levitation:iconFadePercent(): number
	return math.max(0, f32(f32(Levitation.DURATION - self:visualcooldown()) / Levitation.DURATION))
end

function Levitation:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.LEVITATING)
	else
		self.target.sprite:remove(J.CharSprite.State.LEVITATING)
	end
end

return Levitation
