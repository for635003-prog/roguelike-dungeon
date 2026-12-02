-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/TimeStasis.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- this is largely a copy-paste from timekeeper's hourglass with the artifact-specific code removed

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local FlavourBuff = J.FlavourBuff
local TimeStasis = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.TimeStasis", FlavourBuff)

function TimeStasis:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.POSITIVE
	self._actPriority = J.Actor.BUFF_PRIO - 3 -- acts after all other buffs, so they are prevented
end

function TimeStasis:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		target.invisible += 1
		target.paralysed += 1
		target:next()

		if J.Dungeon.hero ~= nil then
			J.Dungeon.observe()
		end

		return true
	else
		return false
	end
end

function TimeStasis:spend(time: number)
	FlavourBuff.spend(self, time)

	-- don't punish the player for going into stasis frequently
	local hunger = J.Buff.affect(self.target, J.Hunger)
	if hunger ~= nil and not hunger:isStarving() then
		hunger:affectHunger(self:cooldown(), true)
	end
end

function TimeStasis:detach()
	if self.target.invisible > 0 then
		self.target.invisible -= 1
	end
	if self.target.paralysed > 0 then
		self.target.paralysed -= 1
	end
	FlavourBuff.detach(self)
	J.Dungeon.observe()
end

function TimeStasis:fx(on: boolean)
	local State = J.CharSprite.State
	if on then
		self.target.sprite:add(State.PARALYSED)
	else
		if self.target.paralysed == 0 then
			self.target.sprite:remove(State.PARALYSED)
		end
		if self.target.invisible == 0 then
			self.target.sprite:remove(State.INVISIBLE)
		end
	end
end

return TimeStasis
