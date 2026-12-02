-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretWellRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: no doors next to corners, and paint(). The private static WATERS names blob
-- classes, so it is the local waters(), made on first use (as MagicWellRoom's). Checked against
-- the compiled original by tests/spec/rooms.spec.luau (connections) and
-- tests/spec/room_paint_secret_boss.spec.luau (paint).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local SecretRoom = J.SecretRoom
local SecretWellRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretWellRoom", SecretRoom)

local WATERS: any = nil
local function waters(): any
	if WATERS == nil then
		WATERS = JArray.of(J.WaterOfAwareness, J.WaterOfHealth)
	end
	return WATERS
end

function SecretWellRoom:canConnect(p: any): boolean
	--refuses connections next to corners
	return SecretRoom.canConnect(self, p)
		and ((p.x > self.left + 1 and p.x < self.right - 1) or (p.y > self.top + 1 and p.y < self.bottom - 1))
end

function SecretWellRoom:paint(level: any)
	local Painter, Terrain, Point = J.Painter, J.Terrain, J.Point

	Painter.fill(level, self, Terrain.WALL)
	local door = self:entrance()
	local well
	if door.x == self.left then
		well = Class.make(Point, self.right - 2, door.y)
	elseif door.x == self.right then
		well = Class.make(Point, self.left + 2, door.y)
	elseif door.y == self.top then
		well = Class.make(Point, door.x, self.bottom - 2)
	else
		well = Class.make(Point, door.x, self.top + 2)
	end

	Painter.fill(level, well.x - 1, well.y - 1, 3, 3, Terrain.CHASM)
	Painter.drawLine(level, door, well, Terrain.EMPTY)

	Painter.set(level, well, Terrain.WELL)

	local waterClass = J.Random.element(waters())

	J.WellWater.seed(well.x + level:width() * well.y, 1, waterClass, level)

	self:entrance():set(J.Room.Door.Type.HIDDEN)
end

return SecretWellRoom
