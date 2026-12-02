-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/GreaterHaste.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local Buff = J.Buff
local GreaterHaste = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.GreaterHaste", Buff)

function GreaterHaste:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE

	self.left = 0
end

function GreaterHaste:act(): boolean
	self:spendMove()
	self:spend(J.Actor.TICK)
	return true
end

function GreaterHaste:spendMove()
	self.left -= 1
	if self.left <= 0 then
		self:detach()
	end
end

function GreaterHaste:set(time: number)
	self.left = time
end

function GreaterHaste:extend(duration: number)
	-- int += float: the sum as a float, cast back to int
	self.left = Jm.toInt(f32(self.left + duration))
end

function GreaterHaste:icon(): number
	return J.BuffIndicator.HASTE
end

function GreaterHaste:tintIcon(icon: any)
	icon:hardlight(1, 0.3, 0)
end

function GreaterHaste:iconFadePercent(): number
	--currently tied to the lethal haste talent, as that's the only source
	local duration = 1 + 2 * J.Dungeon.hero:pointsInTalent(J.Talent.LETHAL_HASTE)
	return math.max(0, f32((duration - self.left) / duration))
end

function GreaterHaste:iconTextDisplay(): string
	return tostring(self.left)
end

function GreaterHaste:desc(): string
	return J.Messages.get(self, "desc", self.left)
end

local LEFT = "left"

function GreaterHaste:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function GreaterHaste:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getInt(LEFT)
end

return GreaterHaste
