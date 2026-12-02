-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/PillarsRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, size categories and paint(). Checked against the compiled
-- original by tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local PillarsRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.PillarsRoom", StandardRoom)

function PillarsRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 7)
end

function PillarsRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 7)
end

function PillarsRoom:sizeCatProbs(): any
	return JArray.of(9, 3, 1)
end

function PillarsRoom:paint(level: any)
	local Painter, Terrain, Random, Jm = J.Painter, J.Terrain, J.Random, J.Jm
	local f32, round = Jm.f32, Jm.round
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end

	local left, top, right, bottom = self.left, self.top, self.right, self.bottom
	local minDim = math.min(self:width(), self:height())

	--2 pillars
	if minDim == 7 or (self.sizeCat == StandardRoom.SizeCategory.NORMAL and Random.Int(2) == 0) then
		local pillarInset = if minDim >= 11 then 2 else 1
		local pillarSize = ((minDim - 3) // 2) - pillarInset

		local pillarX, pillarY
		if Random.Int(2) == 0 then
			pillarX = Random.IntRange(left + 1 + pillarInset, right - pillarSize - pillarInset)
			pillarY = top + 1 + pillarInset
		else
			pillarX = left + 1 + pillarInset
			pillarY = Random.IntRange(top + 1 + pillarInset, bottom - pillarSize - pillarInset)
		end

		--first pillar
		Painter.fill(level, pillarX, pillarY, pillarSize, pillarSize, Terrain.WALL)

		--invert for second pillar
		pillarX = right - (pillarX - left + pillarSize - 1)
		pillarY = bottom - (pillarY - top + pillarSize - 1)
		Painter.fill(level, pillarX, pillarY, pillarSize, pillarSize, Terrain.WALL)

	--4 pillars
	else
		local pillarInset = if minDim >= 12 then 2 else 1
		local pillarSize = (minDim - 6) // (pillarInset + 1)

		local xSpaces = self:width() - 2 * pillarInset - pillarSize - 2
		local ySpaces = self:height() - 2 * pillarInset - pillarSize - 2
		local minSpaces = math.min(xSpaces, ySpaces)

		local percentSkew = f32(round(f32(Random.Float() * minSpaces)) / minSpaces)

		--top-left, skews right
		Painter.fill(
			level,
			left + 1 + pillarInset + round(f32(percentSkew * xSpaces)),
			top + 1 + pillarInset,
			pillarSize,
			pillarSize,
			Terrain.WALL
		)

		--top-right, skews down
		Painter.fill(
			level,
			right - pillarSize - pillarInset,
			top + 1 + pillarInset + round(f32(percentSkew * ySpaces)),
			pillarSize,
			pillarSize,
			Terrain.WALL
		)

		--bottom-right, skews left
		Painter.fill(
			level,
			right - pillarSize - pillarInset - round(f32(percentSkew * xSpaces)),
			bottom - pillarSize - pillarInset,
			pillarSize,
			pillarSize,
			Terrain.WALL
		)

		--bottom-left, skews up
		Painter.fill(
			level,
			left + 1 + pillarInset,
			bottom - pillarSize - pillarInset - round(f32(percentSkew * ySpaces)),
			pillarSize,
			pillarSize,
			Terrain.WALL
		)
	end
end

return PillarsRoom
