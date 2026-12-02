-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/RatKingRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: a fixed size, no door to the boss entrance, its canPlace* rules, paint() and the
-- nested RatKingRoomDeco, RatKingStatues and StatueOverhang. Those three extend CustomTilemap
-- (tiles): RatKingRoom.ratKingRoomDeco(), ratKingStatues() and statueOverhang() make them as this
-- module loads (docs/PORTING.md section 9). Making them, or the Carpet (tiles.custom), draws
-- nothing. Checked against the compiled original by tests/spec/rooms.spec.luau (connections),
-- tests/spec/room_paint_secret_boss.spec.luau (paint) and tests/spec/tiles.spec.luau (create(),
-- image, name, desc).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local SecretRoom = J.SecretRoom
local RatKingRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.RatKingRoom", SecretRoom)

function RatKingRoom:canConnectRoom(r: any): boolean
	--never connects at the entrance
	return not Class.isA(r, J.SewerBossEntranceRoom) and SecretRoom.canConnectRoom(self, r)
end

function RatKingRoom:canPlaceWater(_p: any): boolean
	return false
end

function RatKingRoom:canPlaceGrass(_p: any): boolean
	return false
end

function RatKingRoom:canPlaceTrap(_p: any): boolean
	return false
end

--force internal size to 5x5 for consistency of layout
function RatKingRoom:minWidth(): number
	return 7
end

function RatKingRoom:maxWidth(): number
	return 7
end

function RatKingRoom:minHeight(): number
	return 7
end

function RatKingRoom:maxHeight(): number
	return 7
end

function RatKingRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	local left, top = self.left, self.top

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)
	Painter.fill(level, self, 2, Terrain.EMPTY_SP)

	local entrance = self:entrance()
	entrance:set(J.Room.Door.Type.HIDDEN)
	local door = level:pointToCell(entrance)

	local center = level:pointToCell(self:center())
	local w = level:width()

	local statuePositions = JArray.of(
		center - 2 - 2 * w,
		center - 2 * w,
		center + 2 - 2 * w,
		center + 2,
		center + 2 + 2 * w,
		center + 2 * w,
		center - 2 + 2 * w,
		center - 2
	)

	for _, cell in statuePositions do
		if level:distance(door, cell) >= 2 then
			Painter.set(level, cell, Terrain.CUSTOM_DECO)
		end
	end

	local c = Class.make(J.Carpet)
	c:setRect(left + 2, top + 2, self:width() - 4, self:height() - 4)
	level.customTiles:add(c)

	local RatKingRoomDeco = RatKingRoom.ratKingRoomDeco()
	local deco = Class.make(RatKingRoomDeco)
	deco:setRect(left + 1, top + 1, self:width() - 2, self:height() - 2)
	level.customTiles:add(deco)

	local RatKingStatues = RatKingRoom.ratKingStatues()
	local statues = Class.make(RatKingStatues)
	statues:setRect(left + 1, top, self:width() - 2, self:height())
	level.customTerrain:add(statues)

	local StatueOverhang = RatKingRoom.statueOverhang()
	local overhang = Class.make(StatueOverhang)
	overhang:setRect(left + 1, top, self:width() - 2, self:height())
	level.customWalls:add(overhang)

	local king = Class.make(J.RatKing)
	king.pos = center
	level.mobs:add(king)

	for _, p in self:getPoints() do
		local cell = level:pointToCell(p)
		if cell ~= center and (level.map[cell] == Terrain.EMPTY or level.map[cell] == Terrain.EMPTY_SP) then
			level:drop(Class.make(J.Gold, Random.IntRange(5, 20)), cell)
		end
	end
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.RatKingRoom$"

-- public static class RatKingRoomDeco extends CustomTilemap, made on first use
function RatKingRoom.ratKingRoomDeco(): any
	if rawget(RatKingRoom, "RatKingRoomDeco") ~= nil then
		return RatKingRoom.RatKingRoomDeco
	end

	local CustomTilemap = J.CustomTilemap
	local RatKingRoomDeco = Class.new(PREFIX .. "RatKingRoomDeco", CustomTilemap)

	function RatKingRoomDeco:init()
		CustomTilemap.init(self)
		self.texture = J.Assets.Environment.RAT_KING_ROOM
	end

	function RatKingRoomDeco:create(): any
		local Dungeon, Terrain = J.Dungeon, J.Terrain
		local v = CustomTilemap.create(self)
		local tileW, tileH = self.tileW, self.tileH
		local data = JArray.new(tileW * tileH, 0)
		local i = 0
		for y = 0, tileH - 1 do
			local cell = self.tileX + (self.tileY + y) * Dungeon.level:width()
			for x = 0, tileW - 1 do
				if x == 2 and y == 2 then
					--center, pillow
					data[i] = 3
				elseif Dungeon.level.map[cell] == Terrain.CUSTOM_DECO then
					--statue
					data[i] = 0
				else
					data[i] = -1
				end
				cell += 1
				i += 1
			end
		end
		v:map(data, tileW)
		return v
	end

	function RatKingRoomDeco:image(tileX: number, tileY: number): any
		local Dungeon = J.Dungeon
		local cell = self.tileX + tileX + (self.tileY + tileY) * Dungeon.level:width()
		if Dungeon.level.map[cell] == J.Terrain.CUSTOM_DECO then
			--custom visual for rat king statue examine
			--TODO should make a method for this if we have to do it with any frequency
			local img = Class.make(J.Image, self.texture)
			img:frame(64, 0, 16, 16)
			return img
		else
			return CustomTilemap.image(self, tileX, tileY)
		end
	end

	function RatKingRoomDeco:name(tileX: number, tileY: number): string
		local Dungeon = J.Dungeon
		local cell = self.tileX + tileX + (self.tileY + tileY) * Dungeon.level:width()
		if Dungeon.level.map[cell] == J.Terrain.CUSTOM_DECO then
			return J.Messages.get(self, "statue_name")
		elseif tileX == 2 and tileY == 2 then
			return J.Messages.get(self, "pillow_name")
		else
			return CustomTilemap.name(self, tileX, tileY)
		end
	end

	function RatKingRoomDeco:desc(tileX: number, tileY: number): string
		local Dungeon = J.Dungeon
		local cell = self.tileX + tileX + (self.tileY + tileY) * Dungeon.level:width()
		if Dungeon.level.map[cell] == J.Terrain.CUSTOM_DECO then
			return J.Messages.get(self, "statue_desc")
		elseif tileX == 2 and tileY == 2 then
			return J.Messages.get(self, "pillow_desc")
		else
			return CustomTilemap.desc(self, tileX, tileY)
		end
	end

	RatKingRoom.RatKingRoomDeco = RatKingRoomDeco
	return RatKingRoomDeco
end

-- public static class RatKingStatues extends CustomTilemap, made on first use
function RatKingRoom.ratKingStatues(): any
	if rawget(RatKingRoom, "RatKingStatues") ~= nil then
		return RatKingRoom.RatKingStatues
	end

	local CustomTilemap = J.CustomTilemap
	local RatKingStatues = Class.new(PREFIX .. "RatKingStatues", CustomTilemap)

	function RatKingStatues:init()
		CustomTilemap.init(self)
		self.texture = J.Assets.Environment.RAT_KING_ROOM
	end

	function RatKingStatues:create(): any
		local Dungeon, Terrain = J.Dungeon, J.Terrain
		local v = CustomTilemap.create(self)
		local tileW, tileH = self.tileW, self.tileH
		local data = JArray.new(tileW * tileH, 0)
		local i = 0
		for y = 0, tileH - 1 do
			local cell = self.tileX + (self.tileY + y) * Dungeon.level:width()
			for _ = 0, tileW - 1 do
				if Dungeon.level.map[cell] == Terrain.CUSTOM_DECO then
					--statue
					data[i] = 1
				else
					data[i] = -1
				end
				cell += 1
				i += 1
			end
		end
		v:map(data, tileW)
		return v
	end

	RatKingRoom.RatKingStatues = RatKingStatues
	return RatKingStatues
end

-- public static class StatueOverhang extends CustomTilemap, made on first use
function RatKingRoom.statueOverhang(): any
	if rawget(RatKingRoom, "StatueOverhang") ~= nil then
		return RatKingRoom.StatueOverhang
	end

	local CustomTilemap = J.CustomTilemap
	local StatueOverhang = Class.new(PREFIX .. "StatueOverhang", CustomTilemap)

	function StatueOverhang:init()
		CustomTilemap.init(self)
		self.texture = J.Assets.Environment.RAT_KING_ROOM
	end

	function StatueOverhang:create(): any
		local Dungeon, Terrain = J.Dungeon, J.Terrain
		local v = CustomTilemap.create(self)
		local tileW, tileH = self.tileW, self.tileH
		local data = JArray.new(tileW * tileH, 0)
		local i = 0
		for y = 0, tileH - 1 do
			local cell = self.tileX + (self.tileY + y) * Dungeon.level:width()
			for _ = 0, tileW - 1 do
				if Dungeon.level.map[cell + Dungeon.level:width()] == Terrain.CUSTOM_DECO then
					--statue overhang
					data[i] = 2
				else
					data[i] = -1
				end
				cell += 1
				i += 1
			end
		end
		v:map(data, tileW)
		return v
	end

	RatKingRoom.StatueOverhang = StatueOverhang
	return StatueOverhang
end

-- the nested tilemaps are made as the module loads, as a static
-- nested class always exists in Java, so that Class.byName revives a saved tile
RatKingRoom.ratKingRoomDeco()
RatKingRoom.ratKingStatues()
RatKingRoom.statueOverhang()

return RatKingRoom
