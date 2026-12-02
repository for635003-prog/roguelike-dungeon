-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/PatchRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The abstract fill(), clustering(), ensurePath() and cleanEdges() are left to subclasses, as in
-- the original. Checked against the compiled original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local Jm = J.Jm

local StandardRoom = J.StandardRoom
local PatchRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.PatchRoom", StandardRoom)

--This room type uses the patch system to fill itself in in some manner
--it's still up to the specific room to implement paint, but utility methods are provided

function PatchRoom:init()
	StandardRoom.init(self)
	self.patch = nil :: any
end

-- protected abstract float fill(); int clustering(); boolean ensurePath(); boolean cleanEdges();

function PatchRoom:setupPatch(level: any)
	local PathFinder, Patch = J.PathFinder, J.Patch
	local attempts = 0
	if self:ensurePath() then
		local fill = self:fill()
		PathFinder.setMapSize(self:width() - 2, self:height() - 2)
		local valid
		repeat
			self.patch = Patch.generate(self:width() - 2, self:height() - 2, fill, self:clustering(), true)
			local patch = self.patch
			local startPoint = level:pointToCell(self:center())
			for _, door in self.connected:values() do
				if door.x == self.left then
					startPoint = self:xyToPatchCoords(door.x + 1, door.y)
					patch[self:xyToPatchCoords(door.x + 1, door.y)] = false
					patch[self:xyToPatchCoords(door.x + 2, door.y)] = false
				elseif door.x == self.right then
					startPoint = self:xyToPatchCoords(door.x - 1, door.y)
					patch[self:xyToPatchCoords(door.x - 1, door.y)] = false
					patch[self:xyToPatchCoords(door.x - 2, door.y)] = false
				elseif door.y == self.top then
					startPoint = self:xyToPatchCoords(door.x, door.y + 1)
					patch[self:xyToPatchCoords(door.x, door.y + 1)] = false
					patch[self:xyToPatchCoords(door.x, door.y + 2)] = false
				elseif door.y == self.bottom then
					startPoint = self:xyToPatchCoords(door.x, door.y - 1)
					patch[self:xyToPatchCoords(door.x, door.y - 1)] = false
					patch[self:xyToPatchCoords(door.x, door.y - 2)] = false
				end
			end
			PathFinder.buildDistanceMap(startPoint, J.BArray.not_(patch, nil))
			valid = true
			local distance = PathFinder.distance
			for i = 0, patch.length - 1 do
				if not patch[i] and distance[i] == Jm.INT_MAX then
					valid = false
					break
				end
			end
			attempts += 1
			if attempts > 100 then
				fill = Jm.f32(fill - Jm.f32(0.01))
				attempts = 0
			end
		until valid
		PathFinder.setMapSize(level:width(), level:height())
	else
		self.patch = Patch.generate(self:width() - 2, self:height() - 2, self:fill(), self:clustering(), true)
	end

	if self:cleanEdges() then
		self:cleanDiagonalEdges()
	end
end

--convenience method for the common case of just setting all terrain in the patch to a value
function PatchRoom:fillPatch(level: any, terrain: number)
	for i = self.top + 1, self.bottom - 1 do
		for j = self.left + 1, self.right - 1 do
			if self.patch[self:xyToPatchCoords(j, i)] then
				local cell = i * level:width() + j
				level.map[cell] = terrain
			end
		end
	end
end

--removes all diagonal-only adjacent filled patch areas, handy for making things look cleaner
--note that this will reduce the fill rate very slightly
function PatchRoom:cleanDiagonalEdges()
	local patch = self.patch
	if patch == nil then
		return
	end

	local pWidth = self:width() - 2

	for i = 0, patch.length - pWidth - 1 do
		if not patch[i] then
			continue
		end

		--we don't need to check above because we are either at the top
		-- or have already dealt with those tiles

		--down-left
		if i % pWidth ~= 0 then
			if patch[i - 1 + pWidth] and not (patch[i - 1] or patch[i + pWidth]) then
				patch[i - 1 + pWidth] = false
			end
		end

		--down-right
		if (i + 1) % pWidth ~= 0 then
			if patch[i + 1 + pWidth] and not (patch[i + 1] or patch[i + pWidth]) then
				patch[i + 1 + pWidth] = false
			end
		end
	end
end

function PatchRoom:xyToPatchCoords(x: number, y: number): number
	return (x - self.left - 1) + ((y - self.top - 1) * (self:width() - 2))
end

return PatchRoom
