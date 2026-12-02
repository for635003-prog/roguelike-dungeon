-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/DeadEndLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. Checked against the compiled original by tests/spec/builders.spec.luau
-- (tools/oracle/BuildersOracle.java builds one on the main branch and one on a side branch).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class

local Level = J.Level
local DeadEndLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.DeadEndLevel", Level)

local SIZE = 5

function DeadEndLevel:init()
	Level.init(self)
	self.color1 = 0x534f3e
	self.color2 = 0xb9d661
end

function DeadEndLevel:tilesTex(): string?
	return J.Assets.Environment.TILES_CAVES
end

function DeadEndLevel:waterTex(): string?
	return J.Assets.Environment.WATER_HALLS
end

function DeadEndLevel:build(): boolean
	local Terrain = J.Terrain
	local LevelTransition = J.LevelTransition
	local Dungeon = J.Dungeon

	self:setSize(7, 7)

	for i = 2, SIZE - 1 do
		for j = 2, SIZE - 1 do
			self.map[i * self:width() + j] = Terrain.EMPTY
		end
	end

	for i = 1, SIZE do
		self.map[self:width() + i] = Terrain.WATER
		self.map[self:width() * SIZE + i] = Terrain.WATER
		self.map[self:width() * i + 1] = Terrain.WATER
		self.map[self:width() * i + SIZE] = Terrain.WATER
	end

	local entrance = SIZE * self:width() + SIZE // 2 + 1

	--different exit behaviour depending on main branch or side one
	if Dungeon.branch == 0 then
		self.transitions:add(Class.make(LevelTransition, self, entrance, LevelTransition.Type.REGULAR_ENTRANCE))
	else
		self.transitions:add(
			Class.make(
				LevelTransition,
				self,
				entrance,
				LevelTransition.Type.BRANCH_ENTRANCE,
				Dungeon.depth,
				0,
				LevelTransition.Type.BRANCH_EXIT
			)
		)
	end
	self.map[entrance] = Terrain.ENTRANCE

	return true
end

function DeadEndLevel:createMob(): any
	return nil
end

function DeadEndLevel:createMobs() end

function DeadEndLevel:addRespawner(): any
	return nil
end

function DeadEndLevel:createItems()
	local Random = J.Random
	Random.pushGenerator(Random.Long())
	local bonesItems = J.Bones.get()
	if bonesItems ~= nil then
		for _, i in bonesItems do
			self:drop(i, self:entrance() - self:width()):setHauntedIfCursed().type = J.Heap.Type.REMAINS
		end
	end
	Random.popGenerator()
end

function DeadEndLevel:randomRespawnCell(_ch: any): number
	return self:entrance() - self:width()
end

return DeadEndLevel
