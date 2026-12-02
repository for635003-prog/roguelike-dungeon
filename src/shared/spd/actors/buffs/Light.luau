-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Light.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local Light = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Light", FlavourBuff)

Light.DURATION = 250
Light.DISTANCE = 6

function Light:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
end

function Light:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		local Dungeon = J.Dungeon
		if Dungeon.level ~= nil then
			target.viewDistance = math.max(Dungeon.level.viewDistance, Light.DISTANCE)
			Dungeon.observe()
		end
		return true
	else
		return false
	end
end

function Light:detach()
	local Dungeon = J.Dungeon
	self.target.viewDistance = Dungeon.level.viewDistance
	Dungeon.observe()
	FlavourBuff.detach(self)
end

function Light:weaken(amount: number)
	self:spend(-amount)
end

function Light:icon(): number
	return J.BuffIndicator.LIGHT
end

function Light:iconFadePercent(): number
	return math.max(0, f32(f32(Light.DURATION - self:visualcooldown()) / Light.DURATION))
end

function Light:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.ILLUMINATED)
	else
		self.target.sprite:remove(J.CharSprite.State.ILLUMINATED)
	end
end

return Light
