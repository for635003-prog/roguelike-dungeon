-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/painters/CityPainter.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked on whole floors against the full dumps of tools/oracle/levelgen by
-- tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RegularPainter = J.RegularPainter
local CityPainter = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.painters.CityPainter", RegularPainter)

function CityPainter:decorate(level: any, _rooms: any)
	local Random, Terrain = J.Random, J.Terrain
	local DungeonTileSheet = J.DungeonTileSheet

	local map = level.map
	local w = level:width()
	local l = level:length()

	for i = 0, l - w - 1 do
		if map[i] == Terrain.EMPTY and Random.Int(10) == 0 then
			map[i] = Terrain.EMPTY_DECO
		elseif
			map[i] == Terrain.WALL
			and not DungeonTileSheet.wallStitcheable(map[i + w])
			and Random.Int(21 - J.Dungeon.depth) == 0
		then
			map[i] = Terrain.WALL_DECO
		end
	end
end

return CityPainter
