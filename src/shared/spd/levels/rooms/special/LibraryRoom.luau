-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/LibraryRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint() and its prize. Checked against the compiled original by
-- tests/spec/room_paint_special_b.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local LibraryRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.LibraryRoom", SpecialRoom)

local function prize(level: any): any
	-- selene: allow(shadowing)
	local prize = level:findPrizeItem(J.TrinketCatalyst)
	if prize == nil then
		prize = level:findPrizeItem(J.Scroll)
		if prize == nil then
			prize = J.Generator.random(J.Generator.Category.SCROLL)
		end
	end

	return prize
end

function LibraryRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY_SP)

	local entrance = self:entrance()

	Painter.fill(level, self.left + 1, self.top + 1, self:width() - 2, 1, Terrain.BOOKSHELF)
	Painter.drawInside(level, self, entrance, 1, Terrain.EMPTY_SP)

	local n = Random.NormalIntRange(1, 3)
	for i = 0, n - 1 do
		local pos
		repeat
			pos = level:pointToCell(self:random())
		until not (level.map[pos] ~= Terrain.EMPTY_SP or level.heaps:get(pos) ~= nil)
		local item
		if i == 0 then
			item = if Random.Int(2) == 0 then Class.make(J.ScrollOfIdentify) else Class.make(J.ScrollOfRemoveCurse)
		else
			item = prize(level)
		end
		level:drop(item, pos)
	end

	entrance:set(J.Room.Door.Type.LOCKED)

	level:addItemToSpawn(Class.make(J.IronKey, J.Dungeon.depth))
end

return LibraryRoom
