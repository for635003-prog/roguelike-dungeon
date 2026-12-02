-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/standard/PlatformRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The rules the builders use: minimum sizes and size categories; paint() and its merge rule.
-- Checked against the compiled original by tests/spec/rooms.spec.luau and
-- tests/spec/room_paint.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray

local StandardRoom = J.StandardRoom
local PlatformRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.standard.PlatformRoom", StandardRoom)

function PlatformRoom:minWidth(): number
	return math.max(StandardRoom.minWidth(self), 6)
end

function PlatformRoom:minHeight(): number
	return math.max(StandardRoom.minHeight(self), 6)
end

function PlatformRoom:sizeCatProbs(): any
	return JArray.of(6, 3, 1)
end

function PlatformRoom:merge(l: any, other: any, merge: any, mergeTerrain: number)
	local Terrain = J.Terrain
	if
		mergeTerrain ~= Terrain.CHASM
		and self.connected:containsKey(other)
		and (Class.isA(other, PlatformRoom) or Class.isA(other, J.ChasmRoom))
	then
		StandardRoom.merge(self, l, other, merge, Terrain.CHASM)
		J.Painter.set(l, self.connected:get(other), Terrain.EMPTY_SP)
	else
		StandardRoom.merge(self, l, other, merge, mergeTerrain)
	end
end

local function splitPlatforms(curPlatform: any, allPlatforms: any)
	local Random, Rect = J.Random, J.Rect
	local curArea = (curPlatform:width() + 1) * (curPlatform:height() + 1)

	--chance to split scales between 0% and 100% between areas of 25 and 36
	if Random.Float() < J.Jm.f32((curArea - 25) / J.Jm.f32(11)) then
		if
			curPlatform:width() > curPlatform:height()
			or (curPlatform:width() == curPlatform:height() and Random.Int(2) == 0)
		then
			--split the platform
			local splitX = Random.IntRange(curPlatform.left + 2, curPlatform.right - 2)
			splitPlatforms(
				Class.make(Rect, curPlatform.left, curPlatform.top, splitX - 1, curPlatform.bottom),
				allPlatforms
			)
			splitPlatforms(
				Class.make(Rect, splitX + 1, curPlatform.top, curPlatform.right, curPlatform.bottom),
				allPlatforms
			)

			--add a bridge between
			local bridgeY = Random.NormalIntRange(curPlatform.top, curPlatform.bottom)
			allPlatforms:add(Class.make(Rect, splitX - 1, bridgeY, splitX + 1, bridgeY))
		else
			--split the platform
			local splitY = Random.IntRange(curPlatform.top + 2, curPlatform.bottom - 2)
			splitPlatforms(
				Class.make(Rect, curPlatform.left, curPlatform.top, curPlatform.right, splitY - 1),
				allPlatforms
			)
			splitPlatforms(
				Class.make(Rect, curPlatform.left, splitY + 1, curPlatform.right, curPlatform.bottom),
				allPlatforms
			)

			--add a bridge between
			local bridgeX = Random.NormalIntRange(curPlatform.left, curPlatform.right)
			allPlatforms:add(Class.make(Rect, bridgeX, splitY - 1, bridgeX, splitY + 1))
		end
	else
		allPlatforms:add(curPlatform)
	end
end

function PlatformRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain
	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.CHASM)

	local platforms = Class.make(J.ArrayList)
	splitPlatforms(Class.make(J.Rect, self.left + 2, self.top + 2, self.right - 2, self.bottom - 2), platforms)

	for _, platform in platforms do
		Painter.fill(level, platform.left, platform.top, platform:width() + 1, platform:height() + 1, Terrain.EMPTY_SP)
	end

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
		Painter.drawInside(level, self, door, 2, Terrain.EMPTY_SP)
	end
end

return PlatformRoom
