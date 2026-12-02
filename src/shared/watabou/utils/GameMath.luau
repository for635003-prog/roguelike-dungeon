-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- SPD-classes/src/main/java/com/watabou/utils/GameMath.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local GameMath = Class.new("com.watabou.utils.GameMath")

-- speed after a frame of acceleration (noosa's Game.elapsed, read when called)
function GameMath.speed(speed: number, acc: number): number
	if acc ~= 0 then
		speed = f32(speed + f32(acc * J.Game.elapsed))
	end

	return speed
end

function GameMath.gate(min: number, value: number, max: number): number
	if value < min then
		return min
	elseif value > max then
		return max
	else
		return value
	end
end

return GameMath
