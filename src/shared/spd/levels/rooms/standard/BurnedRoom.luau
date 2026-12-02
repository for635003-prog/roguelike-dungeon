-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/BurnedRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: size categories; paint() and the merge and placement rules over its
-- patch. Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local PatchRoom = J.PatchRoom
local BurnedRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.BurnedRoom", PatchRoom)

function BurnedRoom:sizeCatProbs(): any
	return JArray.of(4, 1, 0)
end

function BurnedRoom:canMerge(l: any, _other: any, p: any, _mergeTerrain: number): boolean
	local cell = l:pointToCell(self:pointInside(p, 1))
	return l.map[cell] == J.Terrain.EMPTY
end

function BurnedRoom:fill(): number
	local f32 = J.Jm.f32
	--past 8x8 each point of width/height decreases fill by 3%
	-- e.g. a 14x14 burned room has a fill of 54%
	return math.min(1, f32(f32(1.48) - f32((self:width() + self:height()) * f32(0.03))))
end

function BurnedRoom:clustering(): number
	return 2
end

function BurnedRoom:ensurePath(): boolean
	return false
end

function BurnedRoom:cleanEdges(): boolean
	return false
end

function BurnedRoom:paint(level: any)
	local Painter, Terrain, Random, f32 = J.Painter, J.Terrain, J.Random, J.Jm.f32
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)
	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	self:setupPatch(level)

	local revealedChance = J.TrapMechanism.revealHiddenTrapChance()
	local revealInc = 0

	for i = self.top + 1, self.bottom - 1 do
		for j = self.left + 1, self.right - 1 do
			if not self.patch[self:xyToPatchCoords(j, i)] then
				continue
			end
			local cell = i * level:width() + j
			local t
			local roll = Random.Int(5)
			if roll == 1 then
				t = Terrain.EMBERS
			elseif roll == 2 then
				t = Terrain.TRAP
				local trap = Class.make(J.BurningTrap)
				if trap then
					level:setTrap(trap:reveal(), cell)
				end
			elseif roll == 3 then
				revealInc = f32(revealInc + revealedChance)
				if revealInc >= 1 then
					t = Terrain.TRAP
					local trap = Class.make(J.BurningTrap)
					if trap then
						level:setTrap(trap:reveal(), cell)
					end
					revealInc = f32(revealInc - 1)
				else
					t = Terrain.SECRET_TRAP
					local trap = Class.make(J.BurningTrap)
					if trap then
						level:setTrap(trap:hide(), cell)
					end
				end
			elseif roll == 4 then
				t = Terrain.INACTIVE_TRAP
				local trap = Class.make(J.BurningTrap)
				if trap then
					trap:reveal().active = false
					level:setTrap(trap, cell)
				end
			else
				t = Terrain.EMPTY
			end
			level.map[cell] = t
		end
	end
end

function BurnedRoom:canPlaceWater(p: any): boolean
	return not self:inside(p) or not self.patch[self:xyToPatchCoords(p.x, p.y)]
end

function BurnedRoom:canPlaceGrass(p: any): boolean
	return not self:inside(p) or not self.patch[self:xyToPatchCoords(p.x, p.y)]
end

function BurnedRoom:canPlaceTrap(p: any): boolean
	return not self:inside(p) or not self.patch[self:xyToPatchCoords(p.x, p.y)]
end

return BurnedRoom
