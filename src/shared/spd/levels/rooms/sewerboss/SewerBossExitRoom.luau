-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/sewerboss/SewerBossExitRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, paint() and the nested SewerExit and SewerExitOverhang. Those
-- extend CustomTilemap (tiles): SewerBossExitRoom.sewerExit() and sewerExitOverhang() make them as
-- this module loads (docs/PORTING.md section 9); making one draws nothing. Their private static
-- layouts are module locals. Checked against the compiled original by tests/spec/rooms.spec.luau
-- (sizes), tests/spec/room_paint_secret_boss.spec.luau (paint) and tests/spec/tiles.spec.luau
-- (create(), image).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local ExitRoom = J.ExitRoom
local SewerBossExitRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.SewerBossExitRoom", ExitRoom)

function SewerBossExitRoom:minWidth(): number
	return math.max(ExitRoom.minWidth(self), 8)
end

function SewerBossExitRoom:minHeight(): number
	return math.max(ExitRoom.minHeight(self), 8)
end

function SewerBossExitRoom:paint(level: any)
	local Painter, Terrain, LevelTransition = J.Painter, J.Terrain, J.LevelTransition
	local Room = J.Room

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(Room.Door.Type.REGULAR)
	end

	local c = self:center()

	Painter.fill(level, c.x - 1, c.y - 1, 3, 2, Terrain.WALL)
	Painter.fill(level, c.x - 1, c.y + 1, 3, 1, Terrain.EMPTY_SP)

	local exitCell = level:pointToCell(c)
	Painter.set(level, exitCell, Terrain.LOCKED_EXIT)
	local exit = Class.make(LevelTransition, level, exitCell, LevelTransition.Type.REGULAR_EXIT)
	exit.top -= 1
	exit.left -= 1
	exit.right += 1
	level.transitions:add(exit)

	local SewerExit = SewerBossExitRoom.sewerExit()
	local vis = Class.make(SewerExit)
	vis:pos(c.x - 1, c.y)
	level.customTiles:add(vis)

	local SewerExitOverhang = SewerBossExitRoom.sewerExitOverhang()
	vis = Class.make(SewerExitOverhang)
	vis:pos(c.x - 1, c.y - 2)
	level.customWalls:add(vis)
end

local PREFIX = "com.shatteredpixel.shatteredpixeldungeon.levels.rooms.sewerboss.SewerBossExitRoom$"

-- SewerExit's private static final int[] layout
-- stylua: ignore
local SEWER_EXIT_LAYOUT = JArray.of(
	21, -1, 22,
	23, 23, 23,
	24, 24, 24
)

-- public static class SewerExit extends CustomTilemap, made on first use
function SewerBossExitRoom.sewerExit(): any
	if rawget(SewerBossExitRoom, "SewerExit") ~= nil then
		return SewerBossExitRoom.SewerExit
	end

	local CustomTilemap = J.CustomTilemap
	local SewerExit = Class.new(PREFIX .. "SewerExit", CustomTilemap)

	function SewerExit:init()
		CustomTilemap.init(self)
		self.texture = J.Assets.Environment.SEWER_BOSS

		self.tileW = 3
		self.tileH = 3
	end

	function SewerExit:create(): any
		local v = CustomTilemap.create(self)
		v:map(SEWER_EXIT_LAYOUT, 3)
		return v
	end

	function SewerExit:image(tileX: number, tileY: number): any
		if (tileX == 1 and tileY == 0) or tileY == 2 then
			return nil
		end
		return CustomTilemap.image(self, tileX, tileY)
	end

	SewerBossExitRoom.SewerExit = SewerExit
	return SewerExit
end

-- SewerExitOverhang's private static final int[] layout
-- stylua: ignore
local SEWER_EXIT_OVERHANG_LAYOUT = JArray.of(
	16, 17, 18,
	19, -1, 20
)

-- public static class SewerExitOverhang extends CustomTilemap, made on first use
function SewerBossExitRoom.sewerExitOverhang(): any
	if rawget(SewerBossExitRoom, "SewerExitOverhang") ~= nil then
		return SewerBossExitRoom.SewerExitOverhang
	end

	local CustomTilemap = J.CustomTilemap
	local SewerExitOverhang = Class.new(PREFIX .. "SewerExitOverhang", CustomTilemap)

	function SewerExitOverhang:init()
		CustomTilemap.init(self)
		self.texture = J.Assets.Environment.SEWER_BOSS

		self.tileW = 3
		self.tileH = 2
	end

	function SewerExitOverhang:create(): any
		local v = CustomTilemap.create(self)
		v:map(SEWER_EXIT_OVERHANG_LAYOUT, 3)
		return v
	end

	function SewerExitOverhang:image(_tileX: number, _tileY: number): any
		return nil
	end

	SewerBossExitRoom.SewerExitOverhang = SewerExitOverhang
	return SewerExitOverhang
end

-- the nested tilemaps are made as the module loads, as a static
-- nested class always exists in Java, so that Class.byName revives a saved tile
SewerBossExitRoom.sewerExit()
SewerBossExitRoom.sewerExitOverhang()

return SewerBossExitRoom
