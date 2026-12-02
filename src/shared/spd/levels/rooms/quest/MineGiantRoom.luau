-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/MineGiantRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: the room of the quest's boss. Checked against the full dumps of
-- tools/oracle/levelgen (the mining level) by tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local CaveRoom = J.CaveRoom
local MineGiantRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.MineGiantRoom", CaveRoom)

function MineGiantRoom:sizeCatProbs(): any
	return J.JArray.of(0, 0, 1)
end

function MineGiantRoom:fill(): number
	return f32(0.70)
end

function MineGiantRoom:mobSpawnWeight(): number
	--This room contains the boss
	-- so don't amp up regular enemy spawns too
	return 1
end

function MineGiantRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	local Blacksmith, Random, GameMath, Point = J.Blacksmith, J.Random, J.GameMath, J.Point
	local Door = J.Room.Door
	CaveRoom.paint(self, level)

	if Blacksmith.Quest.Type() == Blacksmith.Quest.CRYSTAL then
		Painter.fillEllipse(level, self, 3, Terrain.EMPTY)

		for _ = 0, (self:width() * self:height()) // 2 - 1 do
			local r = self:random(1)
			if level.map[level:pointToCell(r)] ~= Terrain.WALL then
				Painter.set(level, r, Terrain.MINE_CRYSTAL)
			end
		end

		local p = self:center()
		local m = Class.make(J.CrystalSpire)
		m.pos = level:pointToCell(p)
		level.mobs:add(m)
		Painter.set(level, p, Terrain.EMPTY)
	elseif Blacksmith.Quest.Type() == Blacksmith.Quest.GNOLL then
		Painter.fillEllipse(level, self, 3, Terrain.EMPTY)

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
				dist = GameMath.gate(1, f32(dist - f32(0.5)), f32(3.1))
				local val = Random.Float(f32(dist ^ 2))
				if val <= f32(0.75) or dist <= 1 then
					Painter.set(level, cell, Terrain.MINE_BOULDER)
				elseif val <= 5 and dist <= 3 then
					Painter.set(level, cell, Terrain.EMPTY_DECO)
				end
			end
		end

		local center = self:center()
		local centerArea = Class.make(J.Rect, center.x - 2, center.y - 2, center.x + 3, center.y + 3)
		Painter.fillEllipse(level, centerArea, 0, Terrain.MINE_BOULDER)
		Painter.fill(level, centerArea, 2, Terrain.EMPTY_DECO)

		local GnollGeomancer = J.GnollGeomancer
		local g = Class.make(GnollGeomancer)
		g.pos = level:pointToCell(center)
		J.Buff.affect(g, GnollGeomancer.RockArmor):setShield(50)
		level.mobs:add(g)
	elseif Blacksmith.Quest.Type() == Blacksmith.Quest.FUNGI then
		Painter.fillEllipse(level, self, 2, Terrain.HIGH_GRASS)

		Painter.fillEllipse(level, self, 3, Terrain.GRASS)

		Painter.fillEllipse(level, self, 4, Terrain.HIGH_GRASS)
		Painter.fillEllipse(level, self, 5, Terrain.GRASS)

		local p = self:center()
		local m = Class.make(J.FungalCore)
		m.pos = level:pointToCell(p)
		level.mobs:add(m)
	else
		Painter.fillEllipse(level, self, 3, Terrain.EMPTY)
	end
end

return MineGiantRoom
