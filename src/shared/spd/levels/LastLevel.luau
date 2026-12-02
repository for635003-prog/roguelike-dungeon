-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/LastLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested CustomFloor, CenterPieceVisuals and CenterPieceWalls
-- (CustomTilemaps). Their private static layouts are module locals. CustomFloor.create's `for` loop
-- moves its own counter, so it is a `while` loop (docs/PORTING.md section 9).
--
-- Checked against the full dumps of tools/oracle/levelgen (floor 26) by
-- tests/spec/levelgen.spec.luau and by tests/spec/halls_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local Level = J.Level
local CustomTilemap = J.CustomTilemap
local LastLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.LastLevel", Level)

function LastLevel:init()
	Level.init(self)
	self.color1 = 0x801500
	self.color2 = 0xa68521

	self.viewDistance = math.min(4, self.viewDistance)
end

function LastLevel:playLevelMusic()
	local Music = J.Music
	if J.Statistics.amuletObtained then
		Music.INSTANCE:end_()
	else
		Music.INSTANCE:play(J.Assets.Music.THEME_FINALE, true)
	end
end

function LastLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_HALLS
end

function LastLevel:waterTex(): string?
	return J.Assets.Environment.WATER_HALLS
end

local ROOM_TOP = 10
local WIDTH = 16
local MID = WIDTH // 2
LastLevel.AMULET_POS = 12 * WIDTH + MID

function LastLevel:buildFlagMaps()
	Level.buildFlagMaps(self)
	local height, width = self._height, self._width
	for i = 0, self:length() - 1 do
		--chasms and tiles below the entrance are always wall
		if self.pit[i] or i > (height - ROOM_TOP + 2) * width then
			self.avoid[i] = false
			self.passable[i] = false
			self.solid[i] = true
		end
	end
end

function LastLevel:cleanWalls()
	Level.cleanWalls(self)
	local height, width, length = self._height, self._width, self._length
	for i = (height - ROOM_TOP + 2) * width, length - 1 do
		--tiles in lower area are always either seen already or not discoverable
		if i % width < 4 or i % width > 12 or i >= (length - width) then
			self.discoverable[i] = false
		else
			self.visited[i] = true
		end
	end
end

function LastLevel:updateCellFlags(cell: number)
	Level.updateCellFlags(self, cell)
	local height, width, length = self._height, self._width, self._length
	--chasms and tiles below the entrance are always wall
	if self.pit[cell] or cell > (height - ROOM_TOP + 2) * width then
		self.avoid[cell] = false
		self.passable[cell] = false
		self.solid[cell] = true
	end
	--lower tiles also aren't discoverable or always visited
	if cell > (height - ROOM_TOP + 1) * width then
		if cell % width < 4 or cell % width > 12 or cell >= (length - width) then
			self.discoverable[cell] = false
		else
			self.visited[cell] = true
		end
	end
end

function LastLevel:build(): boolean
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	local LevelTransition = J.LevelTransition

	self:setSize(16, 64)
	for i = 0, self.map.length - 1 do
		self.map[i] = Terrain.CHASM
	end

	local width, height = self._width, self._height
	local MID_ = width // 2

	Painter.fill(self, 0, height - 1, width, 1, Terrain.WALL)
	Painter.fill(self, MID_ - 1, 10, 3, (height - 11), Terrain.EMPTY)
	Painter.fill(self, MID_ - 2, height - 3, 5, 1, Terrain.EMPTY)
	Painter.fill(self, MID_ - 3, height - 2, 7, 1, Terrain.EMPTY)

	local entrance = (height - ROOM_TOP) * self:width() + MID_
	Painter.fill(self, 0, height - ROOM_TOP, width, 2, Terrain.WALL)
	self.map[entrance] = Terrain.ENTRANCE
	self.map[entrance + width] = Terrain.ENTRANCE
	local entry = Class.make(LevelTransition, self, entrance, LevelTransition.Type.REGULAR_ENTRANCE)
	entry.left -= 1
	entry.right += 1
	entry.bottom += 2
	self.transitions:add(entry)
	Painter.fill(self, 0, height - ROOM_TOP + 2, width, 8, Terrain.EMPTY)
	Painter.fill(self, MID_ - 1, height - ROOM_TOP + 2, 3, 1, Terrain.ENTRANCE)

	for i = 0, self:length() - 1 do
		if self.map[i] == Terrain.EMPTY and Random.Int(5) == 0 then
			self.map[i] = Terrain.EMPTY_DECO
		end
	end

	Painter.fill(self, MID_ - 2, 9, 5, 7, Terrain.EMPTY)
	Painter.fill(self, MID_ - 3, 10, 7, 5, Terrain.EMPTY)

	self.feeling = Level.Feeling.NONE
	self.viewDistance = 4

	local vis = Class.make(LastLevel.CustomFloor)
	vis:setRect(5, 0, 7, height - ROOM_TOP)
	self.customTiles:add(vis)

	vis = Class.make(LastLevel.CenterPieceVisuals)
	vis:pos(0, height - ROOM_TOP)
	self.customTiles:add(vis)

	vis = Class.make(LastLevel.CenterPieceWalls)
	vis:pos(0, height - ROOM_TOP - 1)
	self.customWalls:add(vis)

	return true
end

function LastLevel:createMob(): any
	return nil
end

function LastLevel:createMobs() end

function LastLevel:addRespawner(): any
	return nil
end

function LastLevel:createItems()
	self:drop(Class.make(J.Amulet), LastLevel.AMULET_POS)
end

function LastLevel:randomRespawnCell(ch: any): number
	local Actor, Char = J.Actor, J.Char
	local candidates = Class.make(J.ArrayList)
	for _, i in J.PathFinder.NEIGHBOURS8 do
		local cell = self:entrance() + i
		if
			self.passable[cell]
			and Actor.findChar(cell) == nil
			and (not Char.hasProp(ch, Char.Property.LARGE) or self.openSpace[cell])
		then
			candidates:add(cell)
		end
	end

	if candidates:isEmpty() then
		return -1
	else
		return J.Random.element(candidates)
	end
end

function LastLevel:tileName(tile: number): string
	local Terrain, Messages, HallsLevel = J.Terrain, J.Messages, J.HallsLevel
	if tile == Terrain.WATER then
		return Messages.get(HallsLevel, "water_name")
	elseif tile == Terrain.GRASS then
		return Messages.get(HallsLevel, "grass_name")
	elseif tile == Terrain.HIGH_GRASS then
		return Messages.get(HallsLevel, "high_grass_name")
	elseif tile == Terrain.STATUE or tile == Terrain.STATUE_SP then
		return Messages.get(HallsLevel, "statue_name")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(HallsLevel, "region_deco_name")
	else
		return Level.tileName(self, tile)
	end
end

function LastLevel:tileDesc(tile: number): string
	local Terrain, Messages, HallsLevel = J.Terrain, J.Messages, J.HallsLevel
	if tile == Terrain.WATER then
		return Messages.get(HallsLevel, "water_desc")
	elseif tile == Terrain.STATUE or tile == Terrain.STATUE_SP then
		return Messages.get(HallsLevel, "statue_desc")
	elseif tile == Terrain.BOOKSHELF then
		return Messages.get(HallsLevel, "bookshelf_desc")
	elseif tile == Terrain.REGION_DECO or tile == Terrain.REGION_DECO_ALT then
		return Messages.get(HallsLevel, "region_deco_desc")
	else
		return Level.tileDesc(self, tile)
	end
end

function LastLevel:addVisuals(): any
	Level.addVisuals(self)
	J.HallsLevel.addHallsVisuals(self, self.visuals)
	return self.visuals
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.LastLevel$"

-- ---------- LastLevel.CustomFloor (public static, a CustomTilemap) ----------

local CustomFloor = Class.new(PREFIX .. "CustomFloor", CustomTilemap)
LastLevel.CustomFloor = CustomFloor

function CustomFloor:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.HALLS_SP
end

-- stylua: ignore
local CANDLES = JArray.of(
	-1, 42, 46, 46, 46, 43, -1,
	42, 46, 46, 46, 46, 46, 43,
	46, 46, 45, 19, 44, 46, 46,
	46, 46, 19, 19, 19, 46, 46,
	46, 46, 43, 19, 42, 46, 46,
	44, 46, 46, 19, 46, 46, 45,
	-1, 44, 45, 19, 44, 45, -1
)

function CustomFloor:create(): any
	local Dungeon, Terrain, Statistics = J.Dungeon, J.Terrain, J.Statistics
	local tileVariance = J.DungeonTileSheet.tileVariance
	local v = CustomTilemap.create(self)

	local level = Dungeon.level
	local candlesStart = LastLevel.AMULET_POS - 3 - 3 * level:width()

	local tileX, tileY, tileW = self.tileX, self.tileY, self.tileW
	local cell = tileX + tileY * level:width()
	local map = level.map
	local data = JArray.new(tileW * self.tileH, 0)
	local i = 0
	while i < data.length do
		if i % tileW == 0 then
			cell = tileX + (tileY + i // tileW) * level:width()
		end
		if cell == candlesStart then
			for _, candle in CANDLES do
				if data[i] == 0 then
					data[i] = candle
				end

				if data[i] == 46 and tileVariance[cell] >= 50 then
					data[i] += 1
				end

				if Statistics.amuletObtained and data[i] > 40 then
					data[i] += 8
				end

				if map[cell] ~= Terrain.CHASM and map[cell + level._width] == Terrain.CHASM then
					data[i + tileW] = 6
				end

				i += 1
				cell += 1
				if i % tileW == 0 then
					cell = tileX + (tileY + i // tileW) * level:width()
				end
			end
		end
		if map[cell] == Terrain.EMPTY_DECO then
			if Statistics.amuletObtained then
				data[i] = 31
			else
				data[i] = 27
			end
		elseif map[cell] == Terrain.EMPTY then
			data[i] = 19
		elseif data[i] == 0 then
			data[i] = -1
		end
		cell += 1
		i += 1
	end
	v:map(data, tileW)
	return v
end

-- ---------- LastLevel.CenterPieceVisuals (public static, a CustomTilemap) ----------

local CenterPieceVisuals = Class.new(PREFIX .. "CenterPieceVisuals", CustomTilemap)
LastLevel.CenterPieceVisuals = CenterPieceVisuals

function CenterPieceVisuals:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.HALLS_SP

	self.tileW = 16
	self.tileH = 10
end

-- stylua: ignore
local visualsMap = JArray.of(
	-1, -1, -1, -1, -1, -1, -1, -1, 19, -1, -1, -1, -1, -1, -1, -1,
	 0,  0,  0,  0,  8,  9, 10, 11, 19, 11, 12, 13, 14,  0,  0,  0,
	 0,  0,  0,  0, 16, 17, 18, 31, 19, 31, 20, 21, 22,  0,  0,  0,
	 0,  0,  0,  0, 24, 25, 26, 19, 19, 19, 28, 29, 30,  0,  0,  0,
	 0,  0,  0,  0, 24, 25, 26, 19, 19, 19, 28, 29, 30,  0,  0,  0,
	 0,  0,  0,  0, 24, 25, 26, 19, 19, 19, 28, 29, 30,  0,  0,  0,
	 0,  0,  0,  0, 24, 25, 34, 35, 35, 35, 34, 29, 30,  0,  0,  0,
	 0,  0,  0,  0, 40, 41, 36, 36, 36, 36, 36, 40, 41,  0,  0,  0,
	 0,  0,  0,  0, 48, 49, 36, 36, 36, 36, 36, 48, 49,  0,  0,  0,
	 0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0,  0
)

function CenterPieceVisuals:create(): any
	local v = CustomTilemap.create(self)
	v:map(visualsMap, self.tileW)
	return v
end

-- ---------- LastLevel.CenterPieceWalls (public static, a CustomTilemap) ----------

local CenterPieceWalls = Class.new(PREFIX .. "CenterPieceWalls", CustomTilemap)
LastLevel.CenterPieceWalls = CenterPieceWalls

function CenterPieceWalls:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.HALLS_SP

	self.tileW = 16
	self.tileH = 9
end

-- stylua: ignore
local wallsMap = JArray.of(
	 4,  4,  4,  4,  4,  4,  4,  5,  7,  3,  4,  4,  4,  4,  4,  4,
	 0,  0,  0,  0,  0,  0,  0,  1, 15,  2,  0,  0,  0,  0,  0,  0,
	-1, -1, -1, -1, -1, -1, -1, -1, 23, -1, -1, -1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
	-1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
	-1, -1, -1, -1, 32, 33, -1, -1, -1, -1, -1, 32, 33, -1, -1, -1,
	-1, -1, -1, -1, 40, 41, -1, -1, -1, -1, -1, 40, 41, -1, -1, -1
)

function CenterPieceWalls:create(): any
	local v = CustomTilemap.create(self)
	v:map(wallsMap, self.tileW)
	return v
end

return LastLevel
