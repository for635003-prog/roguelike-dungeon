-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/MineLargeRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. The barricade loop's `i--` retry is a while loop. Checked against the full
-- dumps of tools/oracle/levelgen (the mining level) by tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local CaveRoom = J.CaveRoom
local MineLargeRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.MineLargeRoom", CaveRoom)

function MineLargeRoom:sizeCatProbs(): any
	return J.JArray.of(0, 1, 0)
end

function MineLargeRoom:minHeight(): number
	return 11
end

function MineLargeRoom:minWidth(): number
	return 11
end

function MineLargeRoom:fill(): number
	return f32(0.55)
end

function MineLargeRoom:mobSpawnWeight(): number
	--These rooms always spawn their own enemies
	-- so don't amp up regular enemy spawns too
	return 1
end

-- private void findInternalCells(Level level, int cell, ArrayList<Integer> internalCells)
local function findInternalCells(level: any, cell: number, internalCells: any)
	local Terrain = J.Terrain
	for _, i in J.PathFinder.NEIGHBOURS4 do
		if not internalCells:contains(cell + i) and level.map[cell + i] ~= Terrain.MINE_CRYSTAL then
			internalCells:add(cell + i)
			findInternalCells(level, cell + i, internalCells)
		end
	end
end

function MineLargeRoom:paint(level: any)
	local Painter, Terrain, PathFinder = J.Painter, J.Terrain, J.PathFinder
	local Blacksmith, Random, GameMath, Point = J.Blacksmith, J.Random, J.GameMath, J.Point
	local Door = J.Room.Door
	CaveRoom.paint(self, level)

	if Blacksmith.Quest.Type() == Blacksmith.Quest.CRYSTAL then
		Painter.fillEllipse(level, self, 3, Terrain.MINE_CRYSTAL)
		Painter.fillEllipse(level, self, 4, Terrain.EMPTY)

		local p = self:random(5)
		local internalcells = Class.make(J.ArrayList)
		findInternalCells(level, level:pointToCell(p), internalcells)

		--we want to ensure that every internal cell has no way out, even diagonally
		for _, i in internalcells do
			for _, j in PathFinder.CIRCLE8 do
				if not internalcells:contains(i + j) and level.map[i + j] ~= Terrain.MINE_CRYSTAL then
					level.map[i] = Terrain.MINE_CRYSTAL
					break
				end
			end
		end

		for _ = 0, (self:width() * self:height()) // 4 - 1 do
			local r = self:random(1)
			if level.map[level:pointToCell(r)] ~= Terrain.WALL then
				Painter.set(level, r, Terrain.MINE_CRYSTAL)
			end
		end

		local m = Class.make(J.CrystalGuardian)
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

		local sapperPos = level:pointToCell(self:random(5))
		local s = Class.make(J.GnollSapper)
		s.pos = sapperPos
		s.spawnPos = s.pos
		level.mobs:add(s)

		local guardPos
		repeat
			guardPos = sapperPos + PathFinder.NEIGHBOURS8[Random.Int(8)]
		until level.map[guardPos] == Terrain.EMPTY
		local g = Class.make(J.GnollGuard)
		g.pos = guardPos
		level.mobs:add(g)
		s:linkPartner(g)

		local barricades = if Random.Int(2) == 0 then 2 else 1
		local i = 0
		while i < barricades do
			local barricadePos = sapperPos + PathFinder.NEIGHBOURS8[Random.Int(8)]
			if level.map[barricadePos] == Terrain.EMPTY and barricadePos ~= guardPos then
				Painter.set(level, barricadePos, Terrain.BARRICADE)
			else
				i -= 1
			end
			i += 1
		end

		local traps = if self:square() > 150 then 3 else 2
		for _ = 0, traps - 1 do
			local r
			repeat
				r = self:random(2)
			until not (
					level.map[level:pointToCell(r)] ~= Terrain.EMPTY
					or level:pointToCell(r) == sapperPos
					or level:pointToCell(r) == guardPos
				)
			Painter.set(level, r, Terrain.TRAP)
			level:setTrap(Class.make(J.GnollRockfallTrap):reveal(), level:pointToCell(r))
		end

		for _, p in self:getPoints() do
			local cell = level:pointToCell(p)
			if level.map[cell] == Terrain.EMPTY and cell ~= sapperPos and cell ~= guardPos then
				local dist = 1000
				for _, d in doors do
					dist = math.min(dist, Point.distance(p, d))
				end
				dist = GameMath.gate(1, f32(dist - f32(0.5)), 4)
				local val = Random.Float(f32(dist ^ 2))
				if val <= f32(0.75) or dist <= 1 then
					Painter.set(level, cell, Terrain.MINE_BOULDER)
				elseif val <= 5 and dist <= 3 then
					Painter.set(level, cell, Terrain.EMPTY_DECO)
				end
			end
		end
	elseif Blacksmith.Quest.Type() == Blacksmith.Quest.FUNGI then
		for _, p in self:getPoints() do
			local cell = level:pointToCell(p)
			if level.map[cell] == Terrain.EMPTY then
				level.map[cell] = Terrain.HIGH_GRASS
			end
		end

		Painter.fillEllipse(level, self, 3, Terrain.GRASS)

		for _ = 0, (self:width() * self:height()) // 6 - 1 do
			local r = self:random(1)
			if level.map[level:pointToCell(r)] ~= Terrain.WALL then
				Painter.set(level, r, Terrain.HIGH_GRASS)
			end
		end

		local p = self:center()
		local m = Class.make(J.FungalSentry)
		m.pos = level:pointToCell(p)
		level.mobs:add(m)
		Painter.set(level, p, Terrain.GRASS)

		--no high grass directly above the sentry
		p.y -= 1
		Painter.set(level, p, Terrain.GRASS)
	else
		Painter.fillEllipse(level, self, 3, Terrain.EMPTY)
	end
end

return MineLargeRoom
