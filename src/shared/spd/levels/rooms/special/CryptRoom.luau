-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/CryptRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint() and its prize. Checked against the compiled original by
-- tests/spec/room_paint_special_b.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local CryptRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.CryptRoom", SpecialRoom)

local function prize(_level: any): any
	local Dungeon = J.Dungeon

	--1 floor set higher than normal
	-- selene: allow(shadowing)
	local prize = J.Generator.randomArmor(Dungeon.depth // 5 + 1)

	if J.Challenges.isItemBlocked(prize) then
		return Class.make(J.Gold):random()
	end

	--always generate the curse to prevent parchment scrap from altering levelgen
	local curse = J.Armor.Glyph.randomCurse()

	--if it isn't already cursed, give it a free upgrade
	if not prize.cursed then
		prize:upgrade()
		--curse the armor, unless it has a glyph
		if not prize:hasGoodGlyph() then
			prize:inscribe(curse)
		end
	end
	prize.cursed = true
	prize.cursedKnown = true

	return prize
end

function CryptRoom:paint(level: any)
	local Painter, Terrain, Point = J.Painter, J.Terrain, J.Point
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local c = self:center()
	local cx = c.x
	local cy = c.y

	local entrance = self:entrance()

	entrance:set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, J.Dungeon.depth))

	if entrance.x == left then
		Painter.set(level, Class.make(Point, right - 1, top + 1), Terrain.STATUE)
		Painter.set(level, Class.make(Point, right - 1, bottom - 1), Terrain.STATUE)
		cx = right - 2
	elseif entrance.x == right then
		Painter.set(level, Class.make(Point, left + 1, top + 1), Terrain.STATUE)
		Painter.set(level, Class.make(Point, left + 1, bottom - 1), Terrain.STATUE)
		cx = left + 2
	elseif entrance.y == top then
		Painter.set(level, Class.make(Point, left + 1, bottom - 1), Terrain.STATUE)
		Painter.set(level, Class.make(Point, right - 1, bottom - 1), Terrain.STATUE)
		cy = bottom - 2
	elseif entrance.y == bottom then
		Painter.set(level, Class.make(Point, left + 1, top + 1), Terrain.STATUE)
		Painter.set(level, Class.make(Point, right - 1, top + 1), Terrain.STATUE)
		cy = top + 2
	end

	level:drop(prize(level), cx + cy * level:width()).type = J.Heap.Type.TOMB
end

return CryptRoom
