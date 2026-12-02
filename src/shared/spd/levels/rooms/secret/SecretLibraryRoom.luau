-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretLibraryRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes and paint(). The private static scrollChances names scroll
-- classes, so it is the local scrollChances(), made on first use in the original's put order
-- (docs/PORTING.md section 9). Java walks that Class-keyed HashMap in identity-hash order, which no
-- run repeats: the draws match the original's, which class each draw names cannot (section 8).
-- Checked against the compiled original by tests/spec/rooms.spec.luau (sizes)
-- and tests/spec/room_paint_secret_boss.spec.luau (paint).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SecretRoom = J.SecretRoom
local SecretLibraryRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretLibraryRoom", SecretRoom)

function SecretLibraryRoom:minWidth(): number
	return math.max(7, SecretRoom.minWidth(self))
end

function SecretLibraryRoom:minHeight(): number
	return math.max(7, SecretRoom.minHeight(self))
end

local SCROLL_CHANCES: any = nil
local function scrollChances(): any
	if SCROLL_CHANCES == nil then
		local map = Class.make(J.HashMap)
		map:put(J.ScrollOfIdentify, 1)
		map:put(J.ScrollOfRemoveCurse, 2)
		map:put(J.ScrollOfMirrorImage, 3)
		map:put(J.ScrollOfRecharging, 3)
		map:put(J.ScrollOfTeleportation, 3)
		map:put(J.ScrollOfLullaby, 4)
		map:put(J.ScrollOfMagicMapping, 4)
		map:put(J.ScrollOfRage, 4)
		map:put(J.ScrollOfRetribution, 4)
		map:put(J.ScrollOfTerror, 4)
		map:put(J.ScrollOfTransmutation, 6)
		SCROLL_CHANCES = map
	end
	return SCROLL_CHANCES
end

function SecretLibraryRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.BOOKSHELF)

	Painter.fillEllipse(level, self, 2, Terrain.EMPTY_SP)

	local entrance = self:entrance()
	if entrance.x == self.left or entrance.x == self.right then
		Painter.drawInside(level, self, entrance, (self:width() - 3) // 2, Terrain.EMPTY_SP)
	else
		Painter.drawInside(level, self, entrance, (self:height() - 3) // 2, Terrain.EMPTY_SP)
	end
	entrance:set(J.Room.Door.Type.HIDDEN)

	local n = Random.IntRange(2, 3)
	local chances = Class.make(J.HashMap, scrollChances())
	for _ = 0, n - 1 do
		local pos
		repeat
			pos = level:pointToCell(self:random())
		until not (level.map[pos] ~= Terrain.EMPTY_SP or level.heaps:get(pos) ~= nil)

		local scrollCls = Random.chancesMap(chances)
		chances:put(scrollCls, 0)

		local exo = J.ExoticScroll.regToExo
		if exo:containsKey(scrollCls) then
			if Random.Float() < J.ExoticCrystals.consumableExoticChance() then
				scrollCls = exo:get(scrollCls)
			end
		end

		level:drop(J.Item.newInstance(scrollCls), pos)
	end
end

return SecretLibraryRoom
