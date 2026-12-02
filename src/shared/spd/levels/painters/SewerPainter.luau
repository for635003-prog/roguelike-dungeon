-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/painters/SewerPainter.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RegularPainter = J.RegularPainter
local SewerPainter = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.painters.SewerPainter", RegularPainter)

function SewerPainter:decorate(level: any, _rooms: any)
	local Random, Terrain = J.Random, J.Terrain
	local map = level.map
	local w = level:width()
	local l = level:length()

	for i = 0, w - 1 do
		if map[i] == Terrain.WALL and map[i + w] == Terrain.WATER and Random.Int(4) == 0 then
			map[i] = Terrain.WALL_DECO
		end
	end

	for i = w, l - w - 1 do
		if
			map[i] == Terrain.WALL
			and map[i - w] == Terrain.WALL
			and map[i + w] == Terrain.WATER
			and Random.Int(2) == 0
		then
			map[i] = Terrain.WALL_DECO
		end
	end

	for i = w + 1, l - w - 2 do
		if map[i] == Terrain.EMPTY then
			local count = (if map[i + 1] == Terrain.WALL then 1 else 0)
				+ (if map[i - 1] == Terrain.WALL then 1 else 0)
				+ (if map[i + w] == Terrain.WALL then 1 else 0)
				+ (if map[i - w] == Terrain.WALL then 1 else 0)

			if Random.Int(16) < count * count then
				map[i] = Terrain.EMPTY_DECO
			end
		end
	end
end

return SewerPainter
