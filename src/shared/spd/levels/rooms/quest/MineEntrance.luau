-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/MineEntrance.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested QuestExit (a CustomTilemap). Checked against the full dumps of
-- tools/oracle/levelgen (the mining level) by tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm
local f32 = Jm.f32

local CaveRoom = J.CaveRoom
local CustomTilemap = J.CustomTilemap
local MineEntrance = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.MineEntrance", CaveRoom)

function MineEntrance:sizeCatProbs(): any
	return J.JArray.of(1, 0, 0)
end

function MineEntrance:minWidth(): number
	return math.max(CaveRoom.minWidth(self), 7)
end

function MineEntrance:minHeight(): number
	return math.max(CaveRoom.minHeight(self), 7)
end

function MineEntrance:isEntrance(): boolean
	return true
end

function MineEntrance:paint(level: any)
	local Painter, Terrain, PathFinder = J.Painter, J.Terrain, J.PathFinder
	local Blacksmith, Random, GameMath, Point = J.Blacksmith, J.Random, J.GameMath, J.Point
	local Door = J.Room.Door
	CaveRoom.paint(self, level)

	local entrance
	local valid
	repeat
		valid = false
		entrance = level:pointToCell(self:random(3))
		for _, i in PathFinder.NEIGHBOURS9 do
			if level.map[entrance + i] ~= Terrain.WALL then
				valid = true
			end
		end
		if self:height() == 7 and self:width() == 7 then
			valid = true
		end
	until not (level:findMob(entrance) ~= nil or not valid)
	Painter.set(level, entrance, Terrain.ENTRANCE_SP)

	for _, i in PathFinder.NEIGHBOURS8 do
		Painter.set(level, entrance + i, Terrain.EMPTY_SP)
	end

	local vis = Class.make(MineEntrance.QuestExit)
	local e = level:cellToPoint(entrance)
	vis:pos(e.x - 1, e.y - 1)
	level.customTiles:add(vis)

	local LevelTransition = J.LevelTransition
	level.transitions:add(
		Class.make(
			LevelTransition,
			level,
			entrance,
			LevelTransition.Type.BRANCH_ENTRANCE,
			J.Dungeon.depth,
			0,
			LevelTransition.Type.BRANCH_EXIT
		)
	)

	if Blacksmith.Quest.Type() == Blacksmith.Quest.CRYSTAL then
		for _ = 0, (self:width() * self:height()) // 2 - 1 do
			local r = self:random(1)
			if
				level:distance(level:pointToCell(r), entrance) > 1
				and level.map[level:pointToCell(r)] ~= Terrain.WALL
			then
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
			if level:distance(cell, entrance) > 1 and level.map[cell] == Terrain.EMPTY then
				local dist = 1000
				for _, d in doors do
					dist = math.min(dist, Point.distance(p, d))
				end
				dist = GameMath.gate(1, f32(dist - f32(0.5)), 5)
				local val = Random.Float(f32(dist ^ 2))
				if val <= f32(0.75) or dist <= 1 then
					Painter.set(level, cell, Terrain.MINE_BOULDER)
				elseif val <= 5 and dist <= 3 then
					Painter.set(level, cell, Terrain.EMPTY_DECO)
				end
			end
		end
	end
end

-- ---------- MineEntrance.QuestExit (public static, a CustomTilemap) ----------

local QuestExit =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.MineEntrance$QuestExit", CustomTilemap)
MineEntrance.QuestExit = QuestExit

function QuestExit:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CAVES_QUEST

	self.tileW = 3
	self.tileH = 3

	self.TEX_WIDTH = 64
end

function QuestExit:create(): any
	local v = CustomTilemap.create(self)
	v:map(self:mapSimpleImage(0, 1, self.TEX_WIDTH), 3)
	return v
end

function QuestExit:name(tileX: number, tileY: number): string?
	if tileX == 1 and tileY == 1 then
		return J.Messages.get(self, "name")
	end
	return CustomTilemap.name(self, tileX, tileY)
end

function QuestExit:desc(tileX: number, tileY: number): string?
	if tileX == 1 and tileY == 1 then
		return J.Messages.get(self, "desc")
	end
	return CustomTilemap.desc(self, tileX, tileY)
end

function QuestExit:image(tileX: number, tileY: number): any
	if tileX == 1 and tileY == 1 then
		return CustomTilemap.image(self, tileX, tileY)
	end
	return nil
end

return MineEntrance
