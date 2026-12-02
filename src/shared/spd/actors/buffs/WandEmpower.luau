-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/WandEmpower.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Buff = J.Buff
local WandEmpower = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.WandEmpower", Buff)

function WandEmpower:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.dmgBoost = 0
	self.left = 0
end

function WandEmpower:icon(): number
	return J.BuffIndicator.WAND
end

function WandEmpower:tintIcon(icon: any)
	icon:hardlight(1, 1, 0)
end

function WandEmpower:iconFadePercent(): number
	return math.max(0, f32((3 - self.left) / 3))
end

function WandEmpower:iconTextDisplay(): string
	return tostring(self.left)
end

function WandEmpower:desc(): string
	return J.Messages.get(self, "desc", self.dmgBoost, self.left)
end

function WandEmpower:set(dmg: number, shots: number)
	self.dmgBoost = dmg
	self.left = math.max(self.left, shots)
end

local BOOST = "boost"
local LEFT = "left"

function WandEmpower:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(BOOST, self.dmgBoost)
	bundle:put(LEFT, self.left)
end

function WandEmpower:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.dmgBoost = bundle:getInt(BOOST)
	self.left = bundle:getInt(LEFT)
end

return WandEmpower
