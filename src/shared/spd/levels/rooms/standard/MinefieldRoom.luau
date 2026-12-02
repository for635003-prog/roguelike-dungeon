-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/MinefieldRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: size categories; paint() and its merge rule. Checked against the
-- compiled original by tests/spec/rooms.spec.luau and tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local MinefieldRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.MinefieldRoom", StandardRoom)

function MinefieldRoom:sizeCatProbs(): any
	return JArray.of(4, 1, 0)
end

function MinefieldRoom:canMerge(l: any, _other: any, p: any, _mergeTerrain: number): boolean
	local cell = l:pointToCell(self:pointInside(p, 1))
	return l.map[cell] == J.Terrain.EMPTY
end

function MinefieldRoom:paint(level: any)
	local Painter, Terrain, Random, f32 = J.Painter, J.Terrain, J.Random, J.Jm.f32
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	local mines = J.Jm.round(math.sqrt(self:square()))

	local SizeCategory = StandardRoom.SizeCategory
	if self.sizeCat == SizeCategory.NORMAL then
		mines -= 3
	elseif self.sizeCat == SizeCategory.LARGE then
		mines += 3
	elseif self.sizeCat == SizeCategory.GIANT then
		mines += 9
	end

	local revealedChance = J.TrapMechanism.revealHiddenTrapChance()
	local revealInc = 0
	local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8

	for _ = 0, mines - 1 do
		local pos
		repeat
			pos = level:pointToCell(self:random(1))
		until level.traps:get(pos) == nil

		--randomly places some embers around the mines
		for _ = 0, 7 do
			local c = NEIGHBOURS8[Random.Int(8)]
			if level.traps:get(pos + c) == nil and level.map[pos + c] == Terrain.EMPTY then
				Painter.set(level, pos + c, Terrain.EMBERS)
			end
		end

		revealInc = f32(revealInc + revealedChance)
		if revealInc >= 1 then
			Painter.set(level, pos, Terrain.TRAP)
			level:setTrap(Class.make(J.ExplosiveTrap):reveal(), pos)
			revealInc = f32(revealInc - 1)
		else
			Painter.set(level, pos, Terrain.SECRET_TRAP)
			level:setTrap(Class.make(J.ExplosiveTrap):hide(), pos)
		end
	end
end

return MinefieldRoom
