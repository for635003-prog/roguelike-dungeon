-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/DemonSpawnerRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. DemonSpawner is made directly since the halls are ported (#147). The nested
-- CustomFloor extends CustomTilemap (tiles): it is made by DemonSpawnerRoom.customFloor() as this
-- module loads (docs/PORTING.md section 9); making one draws nothing. Checked against the compiled
-- original by tests/spec/room_paint_special_b.spec.luau and tests/spec/tiles.spec.luau (create()).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local SpecialRoom = J.SpecialRoom
local DemonSpawnerRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.DemonSpawnerRoom", SpecialRoom)

function DemonSpawnerRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local c = self:center()
	local cx = c.x
	local cy = c.y

	local door = self:entrance()
	door:set(J.Room.Door.Type.UNLOCKED) --cannot be hidden randomly under any circumstance

	local spawner = Class.make(J.DemonSpawner)
	spawner.pos = cx + cy * level:width()
	J.Statistics.spawnersAlive += 1
	spawner.spawnRecorded = true
	level.mobs:add(spawner)

	local CustomFloor = DemonSpawnerRoom.customFloor()
	local vis = Class.make(CustomFloor)
	vis:setRect(self.left + 1, self.top + 1, self:width() - 2, self:height() - 2)
	level.customTiles:add(vis)
end

function DemonSpawnerRoom:connect(room: any): boolean
	--cannot connect to entrance, otherwise works normally
	if room:isExit() then
		return false
	else
		return SpecialRoom.connect(self, room)
	end
end

function DemonSpawnerRoom:canPlaceTrap(_p: any): boolean
	return false
end

function DemonSpawnerRoom:canPlaceWater(_p: any): boolean
	return false
end

function DemonSpawnerRoom:canPlaceGrass(_p: any): boolean
	return false
end

-- public static class CustomFloor extends CustomTilemap, made on first use
function DemonSpawnerRoom.customFloor(): any
	if rawget(DemonSpawnerRoom, "CustomFloor") ~= nil then
		return DemonSpawnerRoom.CustomFloor
	end

	local CustomTilemap = J.CustomTilemap
	local CustomFloor = Class.new(
		"com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.DemonSpawnerRoom$CustomFloor",
		CustomTilemap
	)

	function CustomFloor:init()
		CustomTilemap.init(self)
		self.texture = J.Assets.Environment.HALLS_SP
	end

	function CustomFloor:create(): any
		local Dungeon, Terrain = J.Dungeon, J.Terrain
		local v = CustomTilemap.create(self)
		local width = Dungeon.level:width()
		local cell = self.tileX + self.tileY * width
		local map = Dungeon.level.map
		local data = JArray.new(self.tileW * self.tileH, 0)
		local i = 0
		while i < data.length do
			if i % self.tileW == 0 then
				cell = self.tileX + (self.tileY + i // self.tileW) * width
			end

			if Class.isA(Dungeon.level:findMob(cell), J.DemonSpawner) then
				data[i - 1] = 5 + 4 * 8
				data[i] = 6 + 4 * 8
				data[i + 1] = 7 + 4 * 8
				i += 1
				cell += 1
			elseif map[cell] == Terrain.EMPTY_DECO then
				if J.Statistics.amuletObtained then
					data[i] = 31
				else
					data[i] = 27
				end
			else
				data[i] = 19
			end

			cell += 1
			i += 1
		end
		v:map(data, self.tileW)
		return v
	end

	DemonSpawnerRoom.CustomFloor = CustomFloor
	return CustomFloor
end

-- CustomFloor is made as the module loads, as a static nested class
-- always exists in Java, so that Class.byName revives a saved tile
DemonSpawnerRoom.customFloor()

return DemonSpawnerRoom
