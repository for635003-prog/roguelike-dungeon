-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/SacrificeRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes, paint() and the public static prize(level), which SacrificialFire
-- also calls. The sizes are checked by tests/spec/rooms.spec.luau, the rest by
-- tests/spec/room_paint_special_b.spec.luau, against the compiled original.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local SacrificeRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.SacrificeRoom", SpecialRoom)

function SacrificeRoom:minWidth(): number
	return 7
end

function SacrificeRoom:minHeight(): number
	return 7
end

function SacrificeRoom:paint(level: any)
	local Painter, Terrain, Random, Point = J.Painter, J.Terrain, J.Random, J.Point
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.CHASM)

	local c = self:center()
	local door = self:entrance()
	if door.x == left or door.x == right then
		if door.y == c.y then
			c.y += if Random.Int(2) == 0 then -1 else 1
		end
		local p = Painter.drawInside(level, self, door, math.abs(door.x - c.x) - 2, Terrain.EMPTY_SP)
		while p.y ~= c.y do
			Painter.set(level, p, Terrain.EMPTY_SP)
			p.y += if p.y < c.y then 1 else -1
		end
	else
		if door.x == c.x then
			c.x += if Random.Int(2) == 0 then -1 else 1
		end
		local p = Painter.drawInside(level, self, door, math.abs(door.y - c.y) - 2, Terrain.EMPTY_SP)
		while p.x ~= c.x do
			Painter.set(level, p, Terrain.EMPTY_SP)
			p.x += if p.x < c.x then 1 else -1
		end
	end

	--we add four statues to give some cover from ranged enemies
	local statue = Class.make(Point, c)
	statue.x -= 2
	if statue.x > left then
		Painter.set(level, statue, Terrain.STATUE)
	end
	statue.x += 2
	statue.y -= 2
	if statue.y > top then
		Painter.set(level, statue, Terrain.STATUE)
	end
	statue.y += 2
	statue.x += 2
	if statue.x < right then
		Painter.set(level, statue, Terrain.STATUE)
	end
	statue.x -= 2
	statue.y += 2
	if statue.y < bottom then
		Painter.set(level, statue, Terrain.STATUE)
	end

	Painter.fill(level, c.x - 1, c.y - 1, 3, 3, Terrain.EMBERS)
	Painter.set(level, c, Terrain.PEDESTAL)

	J.Blob
		.seed(level:pointToCell(c), 6 + J.Dungeon.depth * 4, J.SacrificialFire, level)
		:setPrize(SacrificeRoom.prize(level))

	door:set(J.Room.Door.Type.EMPTY)
end

function SacrificeRoom.prize(_level: any): any
	local Dungeon = J.Dungeon
	local Weapon = J.Weapon

	--1 floor set higher than normal
	local prize = J.Generator.randomWeapon(Dungeon.depth // 5 + 1)

	if J.Challenges.isItemBlocked(prize) then
		return Class.make(J.Gold):random()
	end

	--always generate the curse to prevent parchment scrap from altering levelgen
	local curse = Weapon.Enchantment.randomCurse()

	--if it isn't already cursed, give it a free upgrade
	if not prize.cursed then
		prize:upgrade()
		--curse the weapon, unless it has a glyph
		if not prize:hasGoodEnchant() then
			prize:enchant(curse)
		end
	end
	prize.cursed = true
	prize.cursedKnown = true

	return prize
end

return SacrificeRoom
