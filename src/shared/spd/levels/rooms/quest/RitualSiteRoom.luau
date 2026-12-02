-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/RitualSiteRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The Wandmaker's elemental embers quest room, with its nested RitualMarker and Table
-- (CustomTilemaps; their final field TEX_WIDTH is a module constant). Checked against the levelgen
-- fixtures and tests/spec/prison_rooms.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local RitualSiteRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.RitualSiteRoom", StandardRoom)

function RitualSiteRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 10)
end

function RitualSiteRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 10)
end

function RitualSiteRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random
	local Door = J.Room.Door
	local left, top, right = self.left, self.top, self.right

	for _, door in self.connected:values() do
		door:set(Door.Type.REGULAR)
	end

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local validTopRowCells = JArray.new(10, true)
	--set wall tiles to false
	validTopRowCells[0] = false
	validTopRowCells[3] = false
	validTopRowCells[6] = false
	validTopRowCells[9] = false
	for _, d in self.connected:values() do
		if d.y == top then
			validTopRowCells[d.x - left] = false
		elseif d.y <= top + 2 then
			if d.x == left then
				validTopRowCells[1] = false
			else
				validTopRowCells[8] = false
			end
		end
	end

	local topRow = Class.make(J.Point, left, top)
	local cageRow = Random.Int(2)

	for i = left, right - 1, 3 do
		topRow.x = i
		Painter.drawInside(level, self, topRow, 2, Terrain.WALL)

		--rare case of two doors (one side one top), just continue
		if not validTopRowCells[topRow.x + 1 - left] and not validTopRowCells[topRow.x + 2 - left] then
			continue
		end

		if not validTopRowCells[topRow.x + 2 - left] then
			topRow.x += 1
		elseif not validTopRowCells[topRow.x + 1 - left] then
			topRow.x += 2
		else
			topRow.x += Random.IntRange(1, 2)
		end

		validTopRowCells[topRow.x - left] = false
		if cageRow == 0 then
			Painter.drawInside(level, self, topRow, 2, Terrain.REGION_DECO)
		else
			local tbl = Class.make(RitualSiteRoom.Table)
			Painter.drawInside(level, self, topRow, 2, Terrain.CUSTOM_DECO)
			tbl:pos(topRow.x, topRow.y + 1)
			level.customTerrain:add(tbl)
		end
		cageRow -= 1
	end

	--if there are any spare valid top row cells, stick a cage in one of them
	local tries = 100
	repeat
		local i = Random.IntRange(1, 9)
		if validTopRowCells[i] then
			topRow.x = left + i
			Painter.drawInside(level, self, topRow, 1, Terrain.REGION_DECO)
			tries = 0
		end
		local more = tries > 0
		tries -= 1
	until not more

	local vis = Class.make(RitualSiteRoom.RitualMarker)
	local c = self:center()
	c.y += 1
	vis:pos(c.x - 2, c.y - 2)

	level.customTiles:add(vis)

	Painter.fill(level, c.x - 1, c.y - 1, 3, 3, Terrain.CUSTOM_DECO_EMPTY)

	local CeremonialCandle = J.CeremonialCandle
	level:addItemToSpawn(Class.make(CeremonialCandle))
	level:addItemToSpawn(Class.make(CeremonialCandle))
	level:addItemToSpawn(Class.make(CeremonialCandle))
	level:addItemToSpawn(Class.make(CeremonialCandle))

	CeremonialCandle.ritualPos = c.x + (level:width() * c.y)
end

function RitualSiteRoom:canPlaceItem(p: any, l: any): boolean
	return StandardRoom.canPlaceItem(self, p, l) and l:distance(J.CeremonialCandle.ritualPos, l:pointToCell(p)) >= 2
end

function RitualSiteRoom:canPlaceCharacter(p: any, l: any): boolean
	return StandardRoom.canPlaceCharacter(self, p, l)
		and l:distance(J.CeremonialCandle.ritualPos, l:pointToCell(p)) >= 2
end

function RitualSiteRoom:canConnect(p: any): boolean
	--wall is placed here
	if p.y == self.top and (p.x == self.left + 3 or p.x == self.left + 6) then
		return false
	end
	return StandardRoom.canConnect(self, p)
end

local CustomTilemap = J.CustomTilemap
local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.RitualSiteRoom$"

local TEX_WIDTH = 256

-- ---------- RitualSiteRoom.RitualMarker (public static) ----------

local RitualMarker = Class.new(PREFIX .. "RitualMarker", CustomTilemap)
RitualSiteRoom.RitualMarker = RitualMarker

function RitualMarker:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.PRISON_QUEST

	self.tileW = 5
	self.tileH = 5
end

function RitualMarker:create(): any
	local v = CustomTilemap.create(self)
	v:map(self:mapSimpleImage(0, 2, TEX_WIDTH), 5)
	return v
end

function RitualMarker:image(tileX: number, tileY: number): any
	if tileX == 0 or tileY == 0 or tileX == self.tileW - 1 or tileY == self.tileH - 1 then
		return nil
	end
	return CustomTilemap.image(self, tileX, tileY)
end

function RitualMarker:name(_tileX: number, _tileY: number): string?
	return J.Messages.get(self, "name")
end

function RitualMarker:desc(_tileX: number, _tileY: number): string?
	return J.Messages.get(self, "desc")
end

function RitualMarker:restoreFromBundle(bundle: any)
	CustomTilemap.restoreFromBundle(self, bundle)

	if self.tileW == 3 then
		self.tileW = 5
		self.tileH = 5
		self.tileX -= 1
		self.tileY -= 1
	end
end

-- ---------- RitualSiteRoom.Table (public static) ----------

local Table = Class.new(PREFIX .. "Table", CustomTilemap)
RitualSiteRoom.Table = Table

function Table:init()
	CustomTilemap.init(self)
	self.texture = J.Assets.Environment.PRISON_QUEST

	self.tileW = 1
	self.tileH = 2
end

function Table:create(): any
	local v = CustomTilemap.create(self)
	v:map(self:mapSimpleImage(0, 0, TEX_WIDTH), 1)
	return v
end

function Table:name(_tileX: number, _tileY: number): string?
	return J.Messages.get(self, "name")
end

function Table:desc(_tileX: number, _tileY: number): string?
	return J.Messages.get(self, "desc")
end

return RitualSiteRoom
