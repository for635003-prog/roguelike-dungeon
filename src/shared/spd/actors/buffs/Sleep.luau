-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/actors/buffs/Sleep.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local FlavourBuff = J.FlavourBuff
local Sleep = Class.new("com.shatteredpixel.shatteredpixeldungeon.actors.buffs.Sleep", FlavourBuff)

function Sleep:fx(on: boolean)
	if on then
		self.target.sprite:idle()
	end
end

Sleep.SWS = J.Jm.f32(1.5)

return Sleep
