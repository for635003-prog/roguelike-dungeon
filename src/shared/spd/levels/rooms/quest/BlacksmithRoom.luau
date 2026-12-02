-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/BlacksmithRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested QuestEntrance, SmithyVisuals and FurnaceOverhang
-- (CustomTilemaps). The canConnect overloads follow Room's names (docs/PORTING.md section 9):
-- canConnect(Room) is canConnectRoom, canConnect(Point) keeps the name.
--
-- Checked against the full dumps of tools/oracle/levelgen (floors 12 to 14 of the seeds whose
-- blacksmith comes) by tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local StandardRoom = J.StandardRoom
local CustomTilemap = J.CustomTilemap
local BlacksmithRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.BlacksmithRoom", StandardRoom)

function BlacksmithRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 8)
end

function BlacksmithRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 8)
end

function BlacksmithRoom:paint(level: any)
	local Painter, Terrain, Room = J.Painter, J.Terrain, J.Room
	local Dungeon, Random, Generator = J.Dungeon, J.Random, J.Generator
	local LevelTransition = J.LevelTransition

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)
	Painter.fill(level, self, 2, Terrain.EMPTY_SP)
	Painter.fill(level, self.left + 2, self.top + 1, self:width() - 4, 1, Terrain.REGION_DECO_ALT)

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
		Painter.drawInside(level, self, door, 1, Terrain.EMPTY)
	end

	Painter.fill(level, self, 2, Terrain.EMPTY_SP)

	local npc = Class.make(J.Blacksmith)
	npc.pos = self.left + 3 + (level:width() * (self.top + 3))
	level.mobs:add(npc)

	Painter.set(level, npc.pos + 1, Terrain.CUSTOM_DECO_WTR)
	Painter.set(level, npc.pos + 1 - level:width(), Terrain.CUSTOM_DECO)
	Painter.set(level, npc.pos - level:width(), Terrain.CUSTOM_DECO)
	Painter.set(level, npc.pos - 1 - level:width(), Terrain.CUSTOM_DECO)

	local equipPos = self.right - 3 + (self.bottom - 3) * level:width()
	if self:height() == 8 then
		equipPos += level:width()
	end
	local Category = Generator.Category
	for _ = 0, 1 do
		level:drop(Generator.random(Random.oneOf(Category.ARMOR, Category.WEAPON, Category.MISSILE)), equipPos)
		Painter.set(level, equipPos, Terrain.PEDESTAL)
		equipPos -= 1
	end

	local entranceOnLeft = Random.Int(2) == 0
	for _, d in self.connected:values() do
		if d.y <= self.top + 2 then
			if d.x <= self.left + 1 then
				entranceOnLeft = false
			elseif d.x >= self.right - 1 then
				entranceOnLeft = true
			end
		end
	end

	local entrancePos = (self.top + 1) * level:width() + (if entranceOnLeft then self.left + 1 else self.right - 1)
	level.transitions:add(
		Class.make(
			LevelTransition,
			level,
			entrancePos,
			LevelTransition.Type.BRANCH_EXIT,
			Dungeon.depth,
			Dungeon.branch + 1,
			LevelTransition.Type.BRANCH_ENTRANCE
		)
	)
	Painter.set(level, entrancePos, Terrain.EXIT)

	local vis = Class.make(BlacksmithRoom.QuestEntrance)
	vis:pos(entrancePos, level)
	level.customTiles:add(vis)

	vis = Class.make(BlacksmithRoom.SmithyVisuals)
	vis:setRect(self.left + 2, self.top + 2, self:width() - 4, self:height() - 4)
	level.customTiles:add(vis)

	local furnace = Class.make(BlacksmithRoom.FurnaceOverhang)
	local p = level:cellToPoint(npc.pos)
	furnace:setRect(p.x - 1, p.y - 2, 1, 1)
	level.customWalls:add(furnace)
end

-- canConnect(Room r)
function BlacksmithRoom:canConnectRoom(r: any): boolean
	if r:isExit() then
		--prevents confusion where smith exit and floor exit are very close to each other.
		return false
	end
	return StandardRoom.canConnectRoom(self, r)
end

function BlacksmithRoom:maxConnections(direction: number): number
	if direction == J.Room.TOP then
		return 1
	else
		return StandardRoom.maxConnections(self, direction)
	end
end

--single top connection can only be at corners, no left/right connection at corner
-- canConnect(Point p)
function BlacksmithRoom:canConnect(p: any): boolean
	if p.y == self.top and p.x ~= self.left + 1 and p.x ~= self.right - 1 then
		return false
	elseif p.y == self.top + 1 then
		return false
	end
	return StandardRoom.canConnect(self, p)
end

function BlacksmithRoom:canPlaceCharacter(_p: any, _l: any): boolean
	return false
end

function BlacksmithRoom:canPlaceItem(p: any, l: any): boolean
	return l.map[l:pointToCell(p)] == J.Terrain.EMPTY
end

function BlacksmithRoom:canPlaceGrass(_p: any): boolean
	return false
end

function BlacksmithRoom:canPlaceTrap(_p: any): boolean
	return false
end

function BlacksmithRoom:canPlaceWater(_p: any): boolean
	return false
end

function BlacksmithRoom:canMerge(_l: any, _other: any, _p: any, _mergeTerrain: number): boolean
	return false
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.BlacksmithRoom$"

-- ---------- BlacksmithRoom.QuestEntrance (public static, a CustomTilemap) ----------

local QuestEntrance = Class.new(PREFIX .. "QuestEntrance", CustomTilemap)
BlacksmithRoom.QuestEntrance = QuestEntrance

function QuestEntrance:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CAVES_QUEST

	self.tileW = 1
	self.tileH = 1
end

function QuestEntrance:create(): any
	local v = CustomTilemap.create(self)
	v:map(J.JArray.of(0), 1)
	return v
end

function QuestEntrance:name(_tileX: number, _tileY: number): string
	return J.Messages.get(self, "name")
end

function QuestEntrance:desc(_tileX: number, _tileY: number): string
	return J.Messages.get(self, "desc")
end

-- ---------- BlacksmithRoom.SmithyVisuals (public static, a CustomTilemap) ----------

local SmithyVisuals = Class.new(PREFIX .. "SmithyVisuals", CustomTilemap)
BlacksmithRoom.SmithyVisuals = SmithyVisuals

function SmithyVisuals:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CAVES_QUEST
end

function SmithyVisuals:create(): any
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local v = CustomTilemap.create(self)
	local tileW = self.tileW
	local data = J.JArray.new(tileW * self.tileH, 0)
	for i = 0, data.length - 1 do
		--smithy
		if i == 0 then
			data[i] = 7
		elseif i == 1 then
			data[i] = 16
		elseif i == 2 then
			data[i] = 17
		elseif i // tileW == 1 and i % tileW == 2 then
			data[i] = 18
		--floor and pedestal tiles
		else
			local cell = self.tileX + i % tileW
			cell += (self.tileY + i // tileW) * Dungeon.level:width()
			if Dungeon.level.map[cell] == Terrain.EMPTY_SP then
				if i >= data.length - tileW then
					if i % tileW == 0 then
						data[i] = 12
					elseif i % tileW == tileW - 1 then
						data[i] = 14
					else
						data[i] = 13
					end
				else
					if i % tileW == 0 then
						data[i] = 8
					elseif i % tileW == tileW - 1 then
						data[i] = 10
					else
						data[i] = -1
					end
				end
			elseif Dungeon.level.map[cell] == Terrain.PEDESTAL then
				if i >= data.length - tileW then
					data[i] = 20
				else
					data[i] = 21
				end
			else
				data[i] = -1
			end
		end
	end
	v:map(data, tileW)
	return v
end

function SmithyVisuals:name(tileX: number, tileY: number): string?
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local cell = (self.tileX + tileX) + (self.tileY + tileY) * Dungeon.level:width()
	if Dungeon.level.map[cell] == Terrain.CUSTOM_DECO or Dungeon.level.map[cell] == Terrain.CUSTOM_DECO_WTR then
		return J.Messages.get(self, "name")
	end
	return CustomTilemap.name(self, tileX, tileY)
end

function SmithyVisuals:desc(tileX: number, tileY: number): string?
	local Dungeon, Terrain = J.Dungeon, J.Terrain
	local cell = (self.tileX + tileX) + (self.tileY + tileY) * Dungeon.level:width()
	if Dungeon.level.map[cell] == Terrain.CUSTOM_DECO or Dungeon.level.map[cell] == Terrain.CUSTOM_DECO_WTR then
		return J.Messages.get(self, "desc")
	end
	return CustomTilemap.desc(self, tileX, tileY)
end

-- ---------- BlacksmithRoom.FurnaceOverhang (public static, a CustomTilemap) ----------

local FurnaceOverhang = Class.new(PREFIX .. "FurnaceOverhang", CustomTilemap)
BlacksmithRoom.FurnaceOverhang = FurnaceOverhang

function FurnaceOverhang:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.CAVES_QUEST
end

function FurnaceOverhang:create(): any
	local v = CustomTilemap.create(self)
	local data = J.JArray.new(self.tileW * self.tileH, 3)
	v:map(data, self.tileW)
	return v
end

return BlacksmithRoom
