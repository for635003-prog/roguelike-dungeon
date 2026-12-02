-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/Terrain.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The terrain ids and the flags each one carries. Checked against the compiled original by
-- tests/spec/level_core.spec.luau (tools/oracle/LevelCoreOracle.java).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local Terrain = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.Terrain")

Terrain.CHASM = 0
Terrain.EMPTY = 1
Terrain.GRASS = 2
Terrain.EMPTY_WELL = 3
Terrain.WALL = 4
Terrain.DOOR = 5
Terrain.OPEN_DOOR = 6
Terrain.ENTRANCE = 7
Terrain.ENTRANCE_SP = 37
Terrain.EXIT = 8
Terrain.EMBERS = 9
Terrain.LOCKED_DOOR = 10
Terrain.HERO_LKD_DR = 38 --a door that was locked by the skeleton key
Terrain.CRYSTAL_DOOR = 31
Terrain.PEDESTAL = 11
Terrain.WALL_DECO = 12
Terrain.BARRICADE = 13
Terrain.EMPTY_SP = 14
Terrain.HIGH_GRASS = 15
Terrain.FURROWED_GRASS = 30

Terrain.SECRET_DOOR = 16
Terrain.SECRET_TRAP = 17
Terrain.TRAP = 18
Terrain.INACTIVE_TRAP = 19

Terrain.EMPTY_DECO = 20
Terrain.LOCKED_EXIT = 21
Terrain.UNLOCKED_EXIT = 22
Terrain.WELL = 24
Terrain.BOOKSHELF = 27
Terrain.ALCHEMY = 28

Terrain.CUSTOM_DECO_EMPTY = 32 --regular empty tile that can't be overridden, used for custom visuals mainly
--solid environment decorations
Terrain.CUSTOM_DECO = 23 --invisible decoration that will also be a custom visual, re-uses the old terrain ID for signs
Terrain.CUSTOM_DECO_WTR = 39 --invisible decoration that needs water-passthrough, not floor
Terrain.STATUE = 25
Terrain.STATUE_SP = 26
--These decorations are environment-specific
Terrain.REGION_DECO = 33
Terrain.REGION_DECO_ALT = 34 --alt visual for region deco, sometimes SP, sometimes other
Terrain.MINE_CRYSTAL = 35
Terrain.MINE_BOULDER = 36

Terrain.WATER = 29

Terrain.PASSABLE = 0x01
Terrain.LOS_BLOCKING = 0x02
Terrain.FLAMABLE = 0x04
Terrain.SECRET = 0x08
Terrain.SOLID = 0x10
Terrain.AVOID = 0x20
Terrain.LIQUID = 0x40
Terrain.PIT = 0x80

Terrain.flags = JArray.new(256, 0)
do
	local T = Terrain
	local flags = Terrain.flags
	local PASSABLE, LOS_BLOCKING, FLAMABLE, SECRET = T.PASSABLE, T.LOS_BLOCKING, T.FLAMABLE, T.SECRET
	local SOLID, AVOID, LIQUID, PIT = T.SOLID, T.AVOID, T.LIQUID, T.PIT
	local bor = bit32.bor

	flags[T.CHASM] = bor(AVOID, PIT)
	flags[T.EMPTY] = PASSABLE
	flags[T.GRASS] = bor(PASSABLE, FLAMABLE)
	flags[T.EMPTY_WELL] = PASSABLE
	flags[T.WATER] = bor(PASSABLE, LIQUID)
	flags[T.WALL] = bor(LOS_BLOCKING, SOLID)
	flags[T.DOOR] = bor(PASSABLE, LOS_BLOCKING, FLAMABLE, SOLID)
	flags[T.OPEN_DOOR] = bor(PASSABLE, FLAMABLE)
	flags[T.ENTRANCE] = PASSABLE
	flags[T.ENTRANCE_SP] = flags[T.ENTRANCE]
	flags[T.EXIT] = PASSABLE
	flags[T.EMBERS] = PASSABLE
	flags[T.LOCKED_DOOR] = bor(LOS_BLOCKING, SOLID)
	flags[T.HERO_LKD_DR] = flags[T.LOCKED_DOOR]
	flags[T.CRYSTAL_DOOR] = SOLID
	flags[T.PEDESTAL] = PASSABLE
	flags[T.WALL_DECO] = flags[T.WALL]
	flags[T.BARRICADE] = bor(FLAMABLE, SOLID, LOS_BLOCKING)
	flags[T.EMPTY_SP] = flags[T.EMPTY]
	flags[T.HIGH_GRASS] = bor(PASSABLE, LOS_BLOCKING, FLAMABLE)
	flags[T.FURROWED_GRASS] = flags[T.HIGH_GRASS]

	flags[T.SECRET_DOOR] = bor(flags[T.WALL], SECRET)
	flags[T.SECRET_TRAP] = bor(flags[T.EMPTY], SECRET)
	flags[T.TRAP] = AVOID
	flags[T.INACTIVE_TRAP] = flags[T.EMPTY]

	flags[T.EMPTY_DECO] = flags[T.EMPTY]
	flags[T.LOCKED_EXIT] = SOLID
	flags[T.UNLOCKED_EXIT] = PASSABLE
	flags[T.WELL] = AVOID
	flags[T.BOOKSHELF] = flags[T.BARRICADE]
	flags[T.ALCHEMY] = SOLID

	flags[T.CUSTOM_DECO_EMPTY] = flags[T.EMPTY]
	flags[T.CUSTOM_DECO] = SOLID
	flags[T.CUSTOM_DECO_WTR] = SOLID
	flags[T.STATUE] = SOLID
	flags[T.STATUE_SP] = flags[T.STATUE]

	flags[T.REGION_DECO] = flags[T.STATUE]
	flags[T.REGION_DECO_ALT] = flags[T.STATUE_SP]
	flags[T.MINE_CRYSTAL] = SOLID
	flags[T.MINE_BOULDER] = SOLID
end

function Terrain.discover(terr: number): number
	if terr == Terrain.SECRET_DOOR then
		return Terrain.DOOR
	elseif terr == Terrain.SECRET_TRAP then
		return Terrain.TRAP
	else
		return terr
	end
end

return Terrain
