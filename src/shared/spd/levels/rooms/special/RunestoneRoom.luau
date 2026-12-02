-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/RunestoneRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, paint() and its prize. The sizes are checked by
-- tests/spec/rooms.spec.luau, paint() by tests/spec/room_paint_special_b.spec.luau, against the
-- compiled original.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local RunestoneRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.RunestoneRoom", SpecialRoom)

function RunestoneRoom:minWidth(): number
	return 6
end

function RunestoneRoom:minHeight(): number
	return 6
end

local function prize(level: any): any
	-- selene: allow(shadowing)
	local prize = level:findPrizeItem(J.TrinketCatalyst)
	if prize == nil then
		prize = level:findPrizeItem(J.Runestone)
		if prize == nil then
			prize = J.Generator.random(J.Generator.Category.STONE)
		end
	end

	return prize
end

function RunestoneRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.CHASM)

	Painter.drawInside(level, self, self:entrance(), 2, Terrain.EMPTY_SP)
	Painter.fill(level, self, 2, Terrain.EMPTY)

	local n = Random.NormalIntRange(2, 3)
	local dropPos
	for _ = 0, n - 1 do
		repeat
			dropPos = level:pointToCell(self:random())
		until not (level.map[dropPos] ~= Terrain.EMPTY or level.heaps:get(dropPos) ~= nil)
		level:drop(prize(level), dropPos)
	end

	self:entrance():set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, J.Dungeon.depth))
end

return RunestoneRoom
