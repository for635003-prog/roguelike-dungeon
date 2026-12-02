-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/ScrollEmpower.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Buff = J.Buff
local ScrollEmpower = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.ScrollEmpower", Buff)

function ScrollEmpower:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.left = 0
end

function ScrollEmpower:reset(left: number)
	self.left = math.max(self.left, left)
	J.Item.updateQuickslot()
end

function ScrollEmpower:use()
	self.left -= 1
	if self.left <= 0 then
		self:detach()
	end
end

function ScrollEmpower:detach()
	Buff.detach(self)
	J.Item.updateQuickslot()
end

function ScrollEmpower:icon(): number
	return J.BuffIndicator.WAND
end

function ScrollEmpower:tintIcon(icon: any)
	icon:hardlight(0.84, 0.79, 0.65) -- scroll colors
end

function ScrollEmpower:iconFadePercent(): number
	return math.max(0, f32((3 - self.left) / 3))
end

function ScrollEmpower:iconTextDisplay(): string
	return tostring(self.left)
end

function ScrollEmpower:desc(): string
	return J.Messages.get(self, "desc", 2, self.left)
end

local LEFT = "left"

function ScrollEmpower:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function ScrollEmpower:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getInt(LEFT)
end

return ScrollEmpower
