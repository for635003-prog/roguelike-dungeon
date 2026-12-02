-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/painters/HallsPainter.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the full dumps of tools/oracle/levelgen (floors 21 to 24) by
-- tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RegularPainter = J.RegularPainter
local HallsPainter = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.painters.HallsPainter", RegularPainter)

function HallsPainter:decorate(level: any, rooms: any)
	local Random, Terrain, PathFinder = J.Random, J.Terrain, J.PathFinder

	local map = level.map
	local w = level:width()
	local l = level:length()
	local flags = Terrain.flags
	local NEIGHBOURS8 = PathFinder.NEIGHBOURS8

	for i = w + 1, l - w - 2 do
		if map[i] == Terrain.EMPTY then
			local count = 0
			for j = 0, NEIGHBOURS8.length - 1 do
				if bit32.band(flags[map[i + NEIGHBOURS8[j]]], Terrain.PASSABLE) > 0 then
					count += 1
				end
			end

			if Random.Int(80) < count then
				map[i] = Terrain.EMPTY_DECO
			end
		elseif
			map[i] == Terrain.WALL
			and map[i - 1] ~= Terrain.WALL_DECO
			and map[i - w] ~= Terrain.WALL_DECO
			and Random.Int(20) == 0
		then
			map[i] = Terrain.WALL_DECO
		elseif map[i] == Terrain.REGION_DECO and Random.Int(2) == 0 then
			map[i] = Terrain.REGION_DECO_ALT
		end
	end

	for _, r in rooms do
		for _, n in r.neigbours do
			if not r.connected:containsKey(n) then
				self:mergeRooms(level, r, n, nil, if Random.Int(3) == 0 then Terrain.REGION_DECO else Terrain.CHASM)
			end
		end
	end
end

return HallsPainter
