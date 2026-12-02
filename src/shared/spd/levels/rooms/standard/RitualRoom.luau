-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/RitualRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, size categories, its patch settings, paint() and the loot
-- subclasses replace. Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local PatchRoom = J.PatchRoom
local RitualRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.RitualRoom", PatchRoom)

function RitualRoom:minWidth(): number
	return math.max(PatchRoom.minWidth(self), 9)
end

function RitualRoom:minHeight(): number
	return math.max(PatchRoom.minHeight(self), 9)
end

function RitualRoom:sizeCatProbs(): any
	return JArray.of(6, 3, 1)
end

function RitualRoom:fill(): number
	--fill scales from ~30% at 4x4, to ~60% at 18x18
	-- normal   ~30% to ~40%
	-- large    ~40% to ~50%
	-- giant    ~50% to ~60%
	-- however,  the inner 7x7 is overridden, so overall fill is much lower
	local scale = math.min(self:width() * self:height(), 18 * 18)
	local f32 = J.Jm.f32
	return f32(f32(0.30) + f32(scale / f32(1024)))
end

function RitualRoom:clustering(): number
	return 0
end

function RitualRoom:ensurePath(): boolean
	return self.connected:size() > 0
end

function RitualRoom:cleanEdges(): boolean
	return true
end

function RitualRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local c = self:center()

	self:setupPatch(level)
	self:fillPatch(level, Terrain.REGION_DECO)

	Painter.fill(level, c.x - 3, c.y - 3, 7, 7, Terrain.EMPTY)

	Painter.set(level, c.x - 2, c.y - 1, Terrain.STATUE)
	Painter.set(level, c.x - 1, c.y - 2, Terrain.STATUE)
	Painter.set(level, c.x + 2, c.y - 1, Terrain.STATUE)
	Painter.set(level, c.x + 1, c.y - 2, Terrain.STATUE)
	Painter.set(level, c.x - 2, c.y + 1, Terrain.STATUE)
	Painter.set(level, c.x - 1, c.y + 2, Terrain.STATUE)
	Painter.set(level, c.x + 2, c.y + 1, Terrain.STATUE)
	Painter.set(level, c.x + 1, c.y + 2, Terrain.STATUE)

	Painter.fill(level, c.x - 1, c.y - 1, 3, 3, Terrain.EMBERS)
	Painter.set(level, c, Terrain.PEDESTAL)

	self:placeloot(level, c)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end
end

function RitualRoom:placeloot(level: any, p: any)
	local Random, Generator = J.Random, J.Generator
	local prize = if Random.Int(2) == 0 then level:findPrizeItem() else nil

	if prize == nil then
		prize = Generator.random(Random.oneOf(Generator.Category.POTION, Generator.Category.SCROLL))
	end

	level:drop(prize, level:pointToCell(p))
end

return RitualRoom
