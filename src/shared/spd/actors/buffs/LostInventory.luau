-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/LostInventory.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Buff = J.Buff
local LostInventory = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.LostInventory", Buff)

function LostInventory:init()
	Buff.init(self)
	self.type = Buff.buffType.NEGATIVE
end

function LostInventory:attachTo(target: any): boolean
	if Buff.attachTo(self, target) then
		if Class.isA(target, J.Hero) and target.belongings ~= nil then
			target.belongings:lostInventory(true)
		end
		return true
	else
		return false
	end
end

function LostInventory:detach()
	Buff.detach(self)
	if Class.isA(self.target, J.Hero) and self.target.belongings ~= nil then
		self.target.belongings:lostInventory(false)
	end
end

function LostInventory:icon(): number
	return J.BuffIndicator.NOINV
end

return LostInventory
