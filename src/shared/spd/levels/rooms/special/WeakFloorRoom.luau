-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/WeakFloorRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint() and the nested WellID (a Blob) and HiddenWell. HiddenWell extends
-- CustomTilemap (tiles): WeakFloorRoom.hiddenWell() makes it as this module loads (docs/PORTING.md
-- section 9); making one draws nothing. Checked against the compiled original by
-- tests/spec/room_paint_special_b.spec.luau and tests/spec/tiles.spec.luau (create(), name, desc).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local SpecialRoom = J.SpecialRoom
local WeakFloorRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.WeakFloorRoom", SpecialRoom)

function WeakFloorRoom:paint(level: any)
	local Painter, Terrain, Random, Point = J.Painter, J.Terrain, J.Random, J.Point
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.CHASM)

	local door = self:entrance()
	door:set(J.Room.Door.Type.REGULAR)

	local well = nil

	if door.x == left then
		for i = top + 1, bottom - 1 do
			Painter.drawInside(
				level,
				self,
				Class.make(Point, left, i),
				Random.IntRange(1, self:width() - 4),
				Terrain.EMPTY_SP
			)
		end
		well = Class.make(Point, right - 1, if Random.Int(2) == 0 then top + 2 else bottom - 1)
	elseif door.x == right then
		for i = top + 1, bottom - 1 do
			Painter.drawInside(
				level,
				self,
				Class.make(Point, right, i),
				Random.IntRange(1, self:width() - 4),
				Terrain.EMPTY_SP
			)
		end
		well = Class.make(Point, left + 1, if Random.Int(2) == 0 then top + 2 else bottom - 1)
	elseif door.y == top then
		for i = left + 1, right - 1 do
			Painter.drawInside(
				level,
				self,
				Class.make(Point, i, top),
				Random.IntRange(1, self:height() - 4),
				Terrain.EMPTY_SP
			)
		end
		well = Class.make(Point, if Random.Int(2) == 0 then left + 1 else right - 1, bottom - 1)
	elseif door.y == bottom then
		for i = left + 1, right - 1 do
			Painter.drawInside(
				level,
				self,
				Class.make(Point, i, bottom),
				Random.IntRange(1, self:height() - 4),
				Terrain.EMPTY_SP
			)
		end
		well = Class.make(Point, if Random.Int(2) == 0 then left + 1 else right - 1, top + 2)
	end

	Painter.set(level, well, Terrain.CHASM)
	local HiddenWell = WeakFloorRoom.hiddenWell()
	local vis = Class.make(HiddenWell)
	vis:pos(well.x, well.y)
	level.customTiles:add(vis)
	J.Blob.seed(well.x + level:width() * well.y, 1, WeakFloorRoom.WellID, level)
end

-- public static class HiddenWell extends CustomTilemap, made on first use
function WeakFloorRoom.hiddenWell(): any
	if rawget(WeakFloorRoom, "HiddenWell") ~= nil then
		return WeakFloorRoom.HiddenWell
	end

	local CustomTilemap = J.CustomTilemap
	local HiddenWell = Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.WeakFloorRoom$HiddenWell",
		CustomTilemap
	)

	function HiddenWell:init()
		CustomTilemap.init(self)
		self.texture = J.Assets.Environment.WEAK_FLOOR
		self.tileW = 1
		self.tileH = 1
	end

	function HiddenWell:create(): any
		local v = CustomTilemap.create(self)
		v:map(JArray.of(J.Dungeon.depth // 5), 1)
		return v
	end

	function HiddenWell:name(_tileX: number, _tileY: number): string
		return J.Messages.get(self, "name")
	end

	function HiddenWell:desc(_tileX: number, _tileY: number): string
		return J.Messages.get(self, "desc")
	end

	WeakFloorRoom.HiddenWell = HiddenWell
	return HiddenWell
end

-- ---------- WeakFloorRoom.WellID ----------

--we use a blob to track visibility of the well, yes this sucks
local Blob = J.Blob
local WellID = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.WeakFloorRoom$WellID", Blob)
WeakFloorRoom.WellID = WellID

function WellID:landmark(): any
	return J.Notes.Landmark.DISTANT_WELL
end

function WellID:evolve()
	local cell
	local level = J.Dungeon.level
	local width = level:width()
	local area = self.area
	local cur, off = self.cur, self.off
	local i = area.top - 1
	while i <= area.bottom do
		local j = area.left - 1
		while j <= area.right do
			cell = j + i * width
			if level:insideMap(cell) then
				off[cell] = cur[cell]
				self.volume += off[cell]
			end
			j += 1
		end
		i += 1
	end
end

-- HiddenWell is made as the module loads, as a static nested class
-- always exists in Java, so that Class.byName revives a saved tile and Notes finds it
WeakFloorRoom.hiddenWell()

return WeakFloorRoom
