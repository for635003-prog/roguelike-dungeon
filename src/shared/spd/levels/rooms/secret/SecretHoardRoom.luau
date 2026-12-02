-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretHoardRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Float arithmetic is rounded to float32 as the original's is. Checked against the
-- compiled original by tests/spec/room_paint_secret_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local f32 = Jm.f32

local SecretRoom = J.SecretRoom
local SecretHoardRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretHoardRoom", SecretRoom)

function SecretHoardRoom:paint(level: any)
	local Painter, Terrain, Random = J.Painter, J.Terrain, J.Random

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local trapClass
	if Random.Int(2) == 0 then
		trapClass = J.RockfallTrap
	elseif J.Dungeon.depth >= 10 then
		trapClass = J.DisintegrationTrap
	else
		trapClass = J.PoisonDartTrap
	end

	local goldPos
	--half of the internal space of the room
	local totalGold = ((self:width() - 2) * (self:height() - 2)) // 2

	--no matter how much gold it drops, roughly equals 8 gold stacks.
	local goldRatio = f32(8 / totalGold)
	for _ = 0, totalGold - 1 do
		repeat
			goldPos = level:pointToCell(self:random())
		until not (level.heaps:get(goldPos) ~= nil)
		local gold = Class.make(J.Gold):random()
		gold:quantity(Jm.round(f32(gold:quantity() * goldRatio)))
		level:drop(gold, goldPos)
	end

	for _, p in self:getPoints() do
		if Random.Int(2) == 0 and level.map[level:pointToCell(p)] == Terrain.EMPTY then
			level:setTrap(Class.make(trapClass):reveal(), level:pointToCell(p))
			Painter.set(level, p, Terrain.TRAP)
		end
	end

	self:entrance():set(J.Room.Door.Type.HIDDEN)
end

function SecretHoardRoom:canPlaceTrap(_p: any): boolean
	return false
end

return SecretHoardRoom
