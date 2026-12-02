-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/quest/MineSecretRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. As in the original, the gold loop picks a cell that is not gold yet and then
-- paints a fresh random point. Checked against the full dumps of tools/oracle/levelgen (the mining
-- level) by tests/spec/levelgen.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SecretRoom = J.SecretRoom
local MineSecretRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.quest.MineSecretRoom", SecretRoom)

function MineSecretRoom:maxWidth(): number
	return 7
end

function MineSecretRoom:maxHeight(): number
	return 7
end

function MineSecretRoom:paint(level: any)
	local Painter, Terrain, Blacksmith, Random = J.Painter, J.Terrain, J.Blacksmith, J.Random
	Painter.fill(level, self, Terrain.WALL)

	self:entrance():set(J.Room.Door.Type.HIDDEN)

	if Blacksmith.Quest.Type() == Blacksmith.Quest.CRYSTAL then
		Painter.fill(level, self, 1, Terrain.MINE_CRYSTAL)
	elseif Blacksmith.Quest.Type() == Blacksmith.Quest.GNOLL then
		Painter.fill(level, self, 1, Terrain.EMPTY_SP)
		level:drop(Class.make(J.DarkGold):quantity(Random.NormalIntRange(4, 5)), level:pointToCell(self:center())).type =
			J.Heap.Type.CHEST
		return
	elseif Blacksmith.Quest.Type() == Blacksmith.Quest.FUNGI then
		Painter.fill(level, self, 1, Terrain.HIGH_GRASS)

		--random plant?
	else
		Painter.fill(level, self, 1, Terrain.EMPTY)
	end

	local goldAmount = Random.NormalIntRange(4, 5)

	for _ = 0, goldAmount - 1 do
		local cell
		repeat
			cell = level:pointToCell(self:random(1))
		until level.map[cell] ~= Terrain.WALL_DECO
		Painter.set(level, self:random(1), Terrain.WALL_DECO)
	end
end

return MineSecretRoom
