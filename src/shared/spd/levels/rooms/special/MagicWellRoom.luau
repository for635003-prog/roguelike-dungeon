-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/MagicWellRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint() and the field overrideWater. The private static WATERS names two blob
-- classes, so it is the local waters(), made on first use. Checked against the compiled original by
-- tests/spec/room_paint_special_b.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local SpecialRoom = J.SpecialRoom
local MagicWellRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.MagicWellRoom", SpecialRoom)

local WATERS: any = nil
local function waters(): any
	if WATERS == nil then
		WATERS = JArray.of(J.WaterOfAwareness, J.WaterOfHealth)
	end
	return WATERS
end

function MagicWellRoom:init()
	SpecialRoom.init(self)
	self.overrideWater = nil :: any
end

function MagicWellRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local c = self:center()
	Painter.set(level, c.x, c.y, Terrain.WELL)

	local waterClass = if self.overrideWater ~= nil then self.overrideWater else J.Random.element(waters())

	J.WellWater.seed(c.x + level:width() * c.y, 1, waterClass, level)

	self:entrance():set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, J.Dungeon.depth))
end

return MagicWellRoom
