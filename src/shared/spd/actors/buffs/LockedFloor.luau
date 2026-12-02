-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/LockedFloor.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local Buff = J.Buff
local LockedFloor = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.LockedFloor", Buff)

local LEFT = "left"

function LockedFloor:init()
	Buff.init(self)
	-- the amount of turns remaining before beneficial passive effects turn off
	-- starts at 50 turns normally, 20 with badder bosses
	self.left = if J.Dungeon.isChallenged(J.Challenges.STRONGER_BOSSES) then 20 else 50
end

function LockedFloor:act(): boolean
	self:spend(J.Actor.TICK)

	if not J.Dungeon.level.locked then
		self:detach()
	end

	if self.left >= 1 then
		self.left = f32(self.left - 1)
	end

	return true
end

function LockedFloor:addTime(time: number)
	self.left = f32(self.left + time)
	self.left = math.min(self.left, 50) -- cannot build to more than 50
end

function LockedFloor:removeTime(time: number)
	self.left = f32(self.left - time) -- can go negative!
end

function LockedFloor:regenOn(): boolean
	return self.left >= 1
end

function LockedFloor:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function LockedFloor:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getFloat(LEFT)
end

function LockedFloor:icon(): number
	return J.BuffIndicator.LOCKED_FLOOR
end

return LockedFloor
