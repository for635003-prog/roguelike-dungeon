-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/painters/CavesPainter.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the full dumps of tools/oracle/levelgen (floors 11 to 15) by
-- tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local RegularPainter = J.RegularPainter
local CavesPainter = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.painters.CavesPainter", RegularPainter)

function CavesPainter:decorate(level: any, rooms: any)
	local Random, Terrain = J.Random, J.Terrain
	local StandardRoom, BlacksmithRoom = J.StandardRoom, J.BlacksmithRoom

	local w = level:width()
	local l = level:length()
	local map = level.map

	for _, r in rooms do
		for _, n in r.neigbours do
			if not r.connected:containsKey(n) then
				self:mergeRooms(level, r, n, nil, if Random.Int(3) == 0 then Terrain.REGION_DECO else Terrain.CHASM)
			end
		end
	end

	local flags = Terrain.flags
	for _, room in rooms do
		if not Class.isA(room, StandardRoom) or Class.isA(room, BlacksmithRoom) then
			continue
		end

		if room:width() <= 4 or room:height() <= 4 then
			continue
		end

		local s = room:square()

		--for each corner, we have a chance to fill based on room size
		--but not if filling that corner replaces solid terrain, blocks a connection, or places a visible trap next to a wall
		if Random.Int(s) > 8 then
			local corner = (room.left + 1) + (room.top + 1) * w
			if
				bit32.band(flags[map[corner]], Terrain.SOLID) == 0
				and map[corner - 1] == Terrain.WALL
				and not room.connected:containsValue(level:cellToPoint(corner - 1))
				and map[corner - w] == Terrain.WALL
				and not room.connected:containsValue(level:cellToPoint(corner - w))
				and map[corner + 1] ~= Terrain.TRAP
				and map[corner + w] ~= Terrain.TRAP
			then
				map[corner] = Terrain.WALL
				level.traps:remove(corner)
			end
		end

		if Random.Int(s) > 8 then
			local corner = (room.right - 1) + (room.top + 1) * w
			if
				bit32.band(flags[map[corner]], Terrain.SOLID) == 0
				and map[corner + 1] == Terrain.WALL
				and not room.connected:containsValue(level:cellToPoint(corner + 1))
				and map[corner - w] == Terrain.WALL
				and not room.connected:containsValue(level:cellToPoint(corner - w))
				and map[corner - 1] ~= Terrain.TRAP
				and map[corner + w] ~= Terrain.TRAP
			then
				map[corner] = Terrain.WALL
				level.traps:remove(corner)
			end
		end

		if Random.Int(s) > 8 then
			local corner = (room.left + 1) + (room.bottom - 1) * w
			if
				bit32.band(flags[map[corner]], Terrain.SOLID) == 0
				and map[corner - 1] == Terrain.WALL
				and not room.connected:containsValue(level:cellToPoint(corner - 1))
				and map[corner + w] == Terrain.WALL
				and not room.connected:containsValue(level:cellToPoint(corner + w))
				and map[corner + 1] ~= Terrain.TRAP
				and map[corner - w] ~= Terrain.TRAP
			then
				map[corner] = Terrain.WALL
				level.traps:remove(corner)
			end
		end

		if Random.Int(s) > 8 then
			local corner = (room.right - 1) + (room.bottom - 1) * w
			if
				bit32.band(flags[map[corner]], Terrain.SOLID) == 0
				and map[corner + 1] == Terrain.WALL
				and not room.connected:containsValue(level:cellToPoint(corner + 1))
				and map[corner + w] == Terrain.WALL
				and not room.connected:containsValue(level:cellToPoint(corner + w))
				and map[corner - 1] ~= Terrain.TRAP
				and map[corner - w] ~= Terrain.TRAP
			then
				map[corner] = Terrain.WALL
				level.traps:remove(corner)
			end
		end
	end

	for i = w + 1, l - w - 1 do
		if map[i] == Terrain.EMPTY then
			local n = 0
			if map[i + 1] == Terrain.WALL then
				n += 1
			end
			if map[i - 1] == Terrain.WALL then
				n += 1
			end
			if map[i + w] == Terrain.WALL then
				n += 1
			end
			if map[i - w] == Terrain.WALL then
				n += 1
			end
			if Random.Int(6) <= n then
				map[i] = Terrain.EMPTY_DECO
			end
		end
	end

	self:generateGold(level, rooms)
end

function CavesPainter:generateGold(level: any, _rooms: any)
	local Random, Terrain = J.Random, J.Terrain
	local DungeonTileSheet = J.DungeonTileSheet
	local w = level:width()
	local l = level:length()
	local map = level.map

	for i = 0, l - w - 1 do
		if map[i] == Terrain.WALL and DungeonTileSheet.floorTile(map[i + w]) and Random.Int(4) == 0 then
			map[i] = Terrain.WALL_DECO
		end
	end
end

return CavesPainter
