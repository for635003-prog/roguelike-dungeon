-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/secret/SecretHoneypotRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class; the private placeItem is a local. Checked against the compiled original by
-- tests/spec/room_paint_secret_boss.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SecretRoom = J.SecretRoom
local SecretHoneypotRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.secret.SecretHoneypotRoom", SecretRoom)

-- private void placeItem(Item item, Level level)
local function placeItem(self: any, item: any, level: any)
	local itemPos
	repeat
		itemPos = level:pointToCell(self:random())
	until not (level.heaps:get(itemPos) ~= nil)

	level:drop(item, itemPos)
end

function SecretHoneypotRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY)

	local brokenPotPos = self:center()

	brokenPotPos.x = (brokenPotPos.x + self:entrance().x) // 2
	brokenPotPos.y = (brokenPotPos.y + self:entrance().y) // 2

	local pot = Class.make(J.Honeypot.ShatteredPot)
	level:drop(pot, level:pointToCell(brokenPotPos))

	local bee = Class.make(J.Bee)
	bee:spawn(J.Dungeon.depth)
	bee.HP = bee.HT
	bee.pos = level:pointToCell(brokenPotPos)
	level.mobs:add(bee)

	bee:setPotInfo(level:pointToCell(brokenPotPos), nil)

	placeItem(self, Class.make(J.Honeypot), level)

	placeItem(self, Class.make(J.Bomb):random(), level)

	self:entrance():set(J.Room.Door.Type.HIDDEN)
end

return SecretHoneypotRoom
