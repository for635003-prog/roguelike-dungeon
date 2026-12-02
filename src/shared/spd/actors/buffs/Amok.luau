-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Amok.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local FlavourBuff = J.FlavourBuff
local Amok = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Amok", FlavourBuff)

function Amok:init()
	FlavourBuff.init(self)
	self.type = J.Buff.buffType.NEGATIVE
	self.announced = true
end

function Amok:icon(): number
	return J.BuffIndicator.AMOK
end

function Amok:detach()
	local target = self.target
	--if our target is an enemy, reset any enemy-to-enemy aggro involving it
	if target:isAlive() then
		local Alignment = J.Char.Alignment
		if target.alignment == Alignment.ENEMY then
			local Mob = J.Mob
			for _, m in J.Dungeon.level.mobs do
				if m.alignment == Alignment.ENEMY and m:isTargeting(target) then
					m:aggro(nil)
				end
				if Class.isA(target, Mob) and target:isTargeting(m) then
					target:aggro(nil)
				end
			end
		end
	end

	FlavourBuff.detach(self)
end

return Amok
