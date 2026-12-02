-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Terror.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local FlavourBuff = J.FlavourBuff
local Terror = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Terror", FlavourBuff)

local OBJECT = "object"

Terror.DURATION = 20

function Terror:init()
	FlavourBuff.init(self)
	self.object = 0
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
	self.ignoreNextHit = false
end

function Terror:storeInBundle(bundle: any)
	FlavourBuff.storeInBundle(self, bundle)
	bundle:put(OBJECT, self.object)
end

function Terror:restoreFromBundle(bundle: any)
	FlavourBuff.restoreFromBundle(self, bundle)
	self.object = bundle:getInt(OBJECT)
end

function Terror:icon(): number
	return J.BuffIndicator.TERROR
end

function Terror:iconFadePercent(): number
	return math.max(0, f32(f32(Terror.DURATION - self:visualcooldown()) / Terror.DURATION))
end

function Terror:recover()
	if self.ignoreNextHit then
		self.ignoreNextHit = false
		return
	end
	self:spend(-5)
	if self:cooldown() <= 0 then
		self:detach()
	end
end

return Terror
