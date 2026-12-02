-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/MineSmallRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the full dumps of tools/oracle/levelgen (the mining level) by
-- tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local CaveRoom = J.CaveRoom
local MineSmallRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.MineSmallRoom", CaveRoom)

function MineSmallRoom:minWidth(): number
	return math.max(6, CaveRoom.minWidth(self))
end

function MineSmallRoom:minHeight(): number
	return math.max(6, CaveRoom.minHeight(self))
end

function MineSmallRoom:sizeCatProbs(): any
	return J.JArray.of(1, 0, 0)
end

function MineSmallRoom:fill(): number
	return f32(0.40)
end

function MineSmallRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	local Blacksmith, Random, GameMath, Point = J.Blacksmith, J.Random, J.GameMath, J.Point
	local Door = J.Room.Door
	CaveRoom.paint(self, level)

	if Blacksmith.Quest.Type() == Blacksmith.Quest.CRYSTAL then
		for _ = 0, (self:width() * self:height()) // 3 - 1 do
			local r = self:random(1)
			if level.map[level:pointToCell(r)] ~= Terrain.WALL then
				Painter.set(level, r, Terrain.MINE_CRYSTAL)
			end
		end
	elseif Blacksmith.Quest.Type() == Blacksmith.Quest.GNOLL then
		--connections to non-secret rooms have a 9/10 chance to become empty, otherwise wall
		for _, n in self.connected:keySet() do
			if not Class.isA(n, J.SecretRoom) and self.connected:get(n).type == Door.Type.REGULAR then
				if Random.Int(10) == 0 then
					self.connected:get(n):set(Door.Type.EMPTY)
				else
					self.connected:get(n):set(Door.Type.WALL)
				end
				self.connected:get(n):lockTypeChanges(true)
			end
		end

		local doors = Class.make(J.ArrayList)
		for _, d in self.connected:values() do
			if d.type == Door.Type.WALL then
				doors:add(d)
			end
		end

		for _, p in self:getPoints() do
			local cell = level:pointToCell(p)
			if level.map[cell] == Terrain.EMPTY then
				local dist = 1000
				for _, d in doors do
					dist = math.min(dist, Point.distance(p, d))
				end
				dist = GameMath.gate(1, dist, 5)
				local val = Random.Float(f32(dist ^ 2))
				if val <= f32(0.75) or dist <= 1 then
					Painter.set(level, cell, Terrain.MINE_BOULDER)
				elseif val <= 5 and dist <= 2 then
					Painter.set(level, cell, Terrain.EMPTY_DECO)
				end
			end
		end
	end
end

return MineSmallRoom
