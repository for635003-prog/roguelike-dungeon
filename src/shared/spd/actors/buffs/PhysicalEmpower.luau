-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/PhysicalEmpower.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Buff = J.Buff
local PhysicalEmpower = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.PhysicalEmpower", Buff)

function PhysicalEmpower:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.dmgBoost = 0
	self.left = 0
end

function PhysicalEmpower:icon(): number
	return J.BuffIndicator.UPGRADE
end

function PhysicalEmpower:tintIcon(icon: any)
	icon:hardlight(1, 0.5, 0)
end

function PhysicalEmpower:iconFadePercent(): number
	local max = f32(1 + J.Dungeon.hero:pointsInTalent(J.Talent.STRENGTHENING_MEAL))
	return math.max(0, f32(f32(max - self.left) / max))
end

function PhysicalEmpower:iconTextDisplay(): string
	return tostring(self.left)
end

function PhysicalEmpower:desc(): string
	return J.Messages.get(self, "desc", self.dmgBoost, self.left)
end

function PhysicalEmpower:set(dmg: number, hits: number)
	if dmg * hits > self.dmgBoost * self.left then
		self.dmgBoost = dmg
		self.left = hits
	end
end

local BOOST = "boost"
local LEFT = "left"

function PhysicalEmpower:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(BOOST, self.dmgBoost)
	bundle:put(LEFT, self.left)
end

function PhysicalEmpower:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.dmgBoost = bundle:getInt(BOOST)
	self.left = bundle:getInt(LEFT)
end

return PhysicalEmpower
