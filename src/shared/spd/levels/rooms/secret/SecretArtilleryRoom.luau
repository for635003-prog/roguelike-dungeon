-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretArtilleryRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/room_paint_secret_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SecretRoom = J.SecretRoom
local SecretArtilleryRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretArtilleryRoom", SecretRoom)

function SecretArtilleryRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY_SP)

	Painter.set(level, self:center(), Terrain.STATUE_SP)

	for i = 0, 2 do
		local itemPos
		repeat
			itemPos = level:pointToCell(self:random())
		until not (level.map[itemPos] ~= Terrain.EMPTY_SP or level.heaps:get(itemPos) ~= nil)

		if i == 0 then
			level:drop(Class.make(J.Bomb.DoubleBomb), itemPos)
		else
			level:drop(J.Generator.randomMissile(true), itemPos)
		end
	end

	self:entrance():set(J.Room.Door.Type.HIDDEN)
end

return SecretArtilleryRoom
