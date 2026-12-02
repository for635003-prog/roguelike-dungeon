-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/MagicalSleep.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- A Mob's AI states are its fields SLEEPING and WANDERING, as in the original.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Buff = J.Buff
local MagicalSleep = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.MagicalSleep", Buff)

local STEP = 1

function MagicalSleep:attachTo(target: any): boolean
	if not target:isImmune(J.Sleep) and Buff.attachTo(self, target) then
		target.paralysed += 1

		local Hero = J.Hero
		if target.alignment == J.Char.Alignment.ALLY then
			if target.HP == target.HT then
				if Class.isA(target, Hero) then
					J.GLog.i(J.Messages.get(self, "toohealthy"))
				end
				self:detach()
				return true
			else
				if Class.isA(target, Hero) then
					J.GLog.i(J.Messages.get(self, "fallasleep"))
				end
			end
		end

		if Class.isA(target, J.Mob) then
			target.state = target.SLEEPING
		end

		return true
	else
		return false
	end
end

function MagicalSleep:act(): boolean
	local target = self.target
	if Class.isA(target, J.Mob) and target.state ~= target.SLEEPING then
		self:detach()
		return true
	end
	if target.alignment == J.Char.Alignment.ALLY then
		target.HP = math.min(target.HP + 1, target.HT)
		local Hero = J.Hero
		if Class.isA(target, Hero) then
			target.resting = true
		end
		if target.HP == target.HT then
			if Class.isA(target, Hero) then
				J.GLog.p(J.Messages.get(self, "wakeup"))
			end
			self:detach()
		end
	end
	self:spend(STEP)
	return true
end

function MagicalSleep:detach()
	local target = self.target
	if target.paralysed > 0 then
		target.paralysed -= 1
	end
	if Class.isA(target, J.Hero) then
		target.resting = false
	elseif
		Class.isA(target, J.Mob)
		and target.alignment == J.Char.Alignment.ALLY
		and target.state == target.SLEEPING
	then
		target.state = target.WANDERING
	end
	Buff.detach(self)
end

function MagicalSleep:icon(): number
	return J.BuffIndicator.MAGIC_SLEEP
end

function MagicalSleep:fx(on: boolean)
	if not on and self.target.paralysed <= 1 then
		-- in case the character has visual paralysis from another source
		self.target.sprite:remove(J.CharSprite.State.PARALYSED)
	end
end

return MagicalSleep
