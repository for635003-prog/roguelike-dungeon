-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretSummoningRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: maximum sizes and paint(). Float arithmetic is rounded to float32 as the
-- original's is. Checked against the compiled original by tests/spec/rooms.spec.luau (sizes) and
-- tests/spec/room_paint_secret_boss.spec.luau (paint).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local SecretRoom = J.SecretRoom
local SecretSummoningRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretSummoningRoom", SecretRoom)

--minimum of 3x3 traps, max of 6x6 traps

function SecretSummoningRoom:maxWidth(): number
	return 8
end

function SecretSummoningRoom:maxHeight(): number
	return 8
end

function SecretSummoningRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.SECRET_TRAP)

	local center = self:center()
	level:drop(J.Generator.random(), level:pointToCell(center)):setHauntedIfCursed().type = J.Heap.Type.SKELETON

	local revealedChance = J.TrapMechanism.revealHiddenTrapChance()
	local revealInc = 0
	for _, p in self:getPoints() do
		local cell = level:pointToCell(p)
		if level.map[cell] == Terrain.SECRET_TRAP then
			revealInc = f32(revealInc + revealedChance)
			if revealInc >= 1 then
				level:setTrap(Class.make(J.SummoningTrap):reveal(), cell)
				Painter.set(level, cell, Terrain.TRAP)
				revealInc = f32(revealInc - 1)
			else
				level:setTrap(Class.make(J.SummoningTrap):hide(), cell)
			end
		end
	end

	self:entrance():set(J.Room.Door.Type.HIDDEN)
end

return SecretSummoningRoom
