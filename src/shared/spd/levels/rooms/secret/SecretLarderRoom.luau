-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretLarderRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: minimum sizes and paint(). Checked against the compiled original by
-- tests/spec/rooms.spec.luau (sizes) and tests/spec/room_paint_secret_boss.spec.luau (paint).

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local SecretRoom = J.SecretRoom
local SecretLarderRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretLarderRoom", SecretRoom)

function SecretLarderRoom:minHeight(): number
	return 6
end

function SecretLarderRoom:minWidth(): number
	return 6
end

function SecretLarderRoom:paint(level: any)
	local Painter, Terrain, Hunger = J.Painter, J.Terrain, J.Hunger

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY_SP)

	local c = self:center()

	Painter.fill(level, c.x - 1, c.y - 1, 3, 3, Terrain.WATER)
	Painter.set(level, c, Terrain.GRASS)

	level:plant(Class.make(J.BlandfruitBush.Seed), level:pointToCell(c))

	local extraFood = Jm.toInt(Hunger.STARVING - Hunger.HUNGRY) * (1 + J.Dungeon.depth // 5)

	while extraFood > 0 do
		local food
		if extraFood >= Hunger.STARVING then
			food = Class.make(J.Pasty)
			extraFood -= Hunger.STARVING
		else
			food = Class.make(J.ChargrilledMeat)
			extraFood -= (Hunger.STARVING - Hunger.HUNGRY)
		end
		local foodPos
		repeat
			foodPos = level:pointToCell(self:random())
		until not (level.map[foodPos] ~= Terrain.EMPTY_SP or level.heaps:get(foodPos) ~= nil)
		level:drop(food, foodPos)
	end

	self:entrance():set(J.Room.Door.Type.HIDDEN)
end

return SecretLarderRoom
