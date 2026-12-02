-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Doom.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Buff = J.Buff
local Doom = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Doom", Buff)

function Doom:init()
	Buff.init(self)
	self.type = Buff.buffType.NEGATIVE
	self.announced = true
end

function Doom:fx(on: boolean)
	if on then
		self.target.sprite:add(J.CharSprite.State.DARKENED)
	elseif self.target.invisible == 0 then
		self.target.sprite:remove(J.CharSprite.State.DARKENED)
	end
end

function Doom:icon(): number
	return J.BuffIndicator.CORRUPT
end

return Doom
