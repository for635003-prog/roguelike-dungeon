-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/WellFed.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local Buff = J.Buff
local WellFed = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.WellFed", Buff)

function WellFed:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.announced = true

	self.left = 0
end

function WellFed:act(): boolean
	local target = self.target
	self.left -= 1
	if self.left < 0 then
		self:detach()
		if Class.isA(target, J.Hero) then
			target.resting = false
		end
		return true
	elseif self.left % 18 == 0 and target.HP < target.HT then
		target.HP += 1
		target.sprite:showStatusWithIcon(J.CharSprite.POSITIVE, "1", J.FloatingText.HEALING)

		if target.HP == target.HT and Class.isA(target, J.Hero) then
			target.resting = false
		end
	end

	-- salt cube does slow this buff down, but doesn't lessen the bonus health
	self:spend(f32(J.Actor.TICK / J.SaltCube.hungerGainMultiplier()))
	return true
end

function WellFed:reset()
	-- heals one HP every 18 turns for 450 turns
	-- 25 HP healed in total
	self.left = Jm.toInt(J.Hunger.STARVING)
	if J.Dungeon.isChallenged(J.Challenges.NO_FOOD) then
		-- 150 turns if on diet is enabled
		self.left = self.left // 3
	end
end

function WellFed:extend(duration: number)
	self.left = Jm.toInt(f32(self.left + duration))
end

function WellFed:icon(): number
	return J.BuffIndicator.WELL_FED
end

function WellFed:iconFadePercent(): number
	local STARVING = J.Hunger.STARVING
	return math.max(0, f32(f32(STARVING - self.left) / STARVING))
end

function WellFed:iconTextDisplay(): string
	local visualLeft = Jm.toInt(f32(self.left / J.SaltCube.hungerGainMultiplier()))
	return tostring(visualLeft + 1)
end

function WellFed:desc(): string
	local visualLeft = Jm.toInt(f32(self.left / J.SaltCube.hungerGainMultiplier()))
	return J.Messages.get(self, "desc", visualLeft + 1)
end

local LEFT = "left"

function WellFed:storeInBundle(bundle: any)
	Buff.storeInBundle(self, bundle)
	bundle:put(LEFT, self.left)
end

function WellFed:restoreFromBundle(bundle: any)
	Buff.restoreFromBundle(self, bundle)
	self.left = bundle:getInt(LEFT)
end

return WellFed
