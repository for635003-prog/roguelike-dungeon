-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Fury.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local Buff = J.Buff
local Fury = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Fury", Buff)

Fury.LEVEL = Jm.f32(0.5)

function Fury:init()
	Buff.init(self)
	self.type = Buff.buffType.POSITIVE
	self.announced = true
end

function Fury:act(): boolean
	if self.target.HP > Jm.f32(self.target.HT * Fury.LEVEL) then
		self:detach()
	end

	self:spend(J.Actor.TICK)

	return true
end

function Fury:icon(): number
	return J.BuffIndicator.FURY
end

return Fury
