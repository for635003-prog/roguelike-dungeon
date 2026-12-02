-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Degrade.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local FlavourBuff = J.FlavourBuff
local Degrade = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Degrade", FlavourBuff)

Degrade.DURATION = 30

function Degrade:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Degrade:attachTo(target: any): boolean
	if FlavourBuff.attachTo(self, target) then
		J.Item.updateQuickslot()
		if target == J.Dungeon.hero then
			target:updateHT(false)
		end
		return true
	end
	return false
end

function Degrade:detach()
	FlavourBuff.detach(self)
	if self.target == J.Dungeon.hero then
		self.target:updateHT(false)
	end
	J.Item.updateQuickslot()
end

--called in Item.buffedLevel()
function Degrade.reduceLevel(level: number): number
	if level <= 0 then
		--zero or negative levels are unaffected
		return level
	else
		--Otherwise returns the rounded result of sqrt(2*(lvl-1)) + 1
		-- This means that levels 1/2/3/4/5/6/7/8/9/10/11/12/...
		-- Are now instead:       1/2/3/3/4/4/4/5/5/ 5/ 5/ 6/...
		-- Basically every level starting with 3 sticks around for 1 level longer than the last
		return Jm.round(math.sqrt(2 * (level - 1)) + 1)
	end
end

function Degrade:icon(): number
	return J.BuffIndicator.DEGRADE
end

function Degrade:iconFadePercent(): number
	return f32(f32(Degrade.DURATION - self:visualcooldown()) / Degrade.DURATION)
end

return Degrade
