-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/painters/PrisonPainter.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.

local J = require(script.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local f32 = J.Jm.f32

local RegularPainter = J.RegularPainter
local PrisonPainter =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.painters.PrisonPainter", RegularPainter)

function PrisonPainter:decorate(level: any, rooms: any)
	local Random, Terrain = J.Random, J.Terrain
	local w = level:width()
	local l = level:length()
	local map = level.map

	for i = w + 1, l - w - 2 do
		if map[i] == Terrain.EMPTY then
			local c = f32(0.05)
			if map[i + 1] == Terrain.WALL and map[i + w] == Terrain.WALL then
				c = f32(c + f32(0.2))
			end
			if map[i - 1] == Terrain.WALL and map[i + w] == Terrain.WALL then
				c = f32(c + f32(0.2))
			end
			if map[i + 1] == Terrain.WALL and map[i - w] == Terrain.WALL then
				c = f32(c + f32(0.2))
			end
			if map[i - 1] == Terrain.WALL and map[i - w] == Terrain.WALL then
				c = f32(c + f32(0.2))
			end

			if Random.Float() < c then
				map[i] = Terrain.EMPTY_DECO
			end
		end
	end

	local SpecialRoom, FissureRoom, ChasmBridgeRoom = J.SpecialRoom, J.FissureRoom, J.ChasmBridgeRoom
	for _, r in rooms do
		if Class.isA(r, SpecialRoom) then
			continue
		end
		local chance = 15 --1/15 by default, some rooms can be more common though
		if Class.isA(r, FissureRoom) then
			chance = 3
		elseif Class.isA(r, ChasmBridgeRoom) then
			chance = 5
		end

		local cell
		for y = r.bottom - 1, r.top + 1, -1 do
			cell = r.left + 1 + level:width() * y
			for _ = r.left + 1, r.right - 1 do
				if level.map[cell] == Terrain.CHASM and level.map[cell - level:width()] == Terrain.CHASM then
					if Random.Int(chance) == 0 then
						level.map[cell] = Terrain.REGION_DECO_ALT
					end
				end
				cell += 1
			end
		end
	end

	for i = 0, w - 1 do
		if
			map[i] == Terrain.WALL
			and (map[i + w] == Terrain.EMPTY or map[i + w] == Terrain.EMPTY_SP)
			and Random.Int(6) == 0
		then
			map[i] = Terrain.WALL_DECO
		end
	end

	for i = w, l - w - 1 do
		if
			map[i] == Terrain.WALL
			and map[i - w] == Terrain.WALL
			and (map[i + w] == Terrain.EMPTY or map[i + w] == Terrain.EMPTY_SP)
			and Random.Int(3) == 0
		then
			map[i] = Terrain.WALL_DECO
		end
	end
end

return PrisonPainter
