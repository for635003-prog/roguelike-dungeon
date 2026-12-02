-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/LaboratoryRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class: paint(), its prizes and the alchemy guide pages it drops. Checked against the
-- compiled original by tests/spec/room_paint_special_b.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class

local SpecialRoom = J.SpecialRoom
local LaboratoryRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.LaboratoryRoom", SpecialRoom)

local function prize(level: any): any
	-- selene: allow(shadowing)
	local prize = level:findPrizeItem(J.TrinketCatalyst)
	if prize == nil then
		prize = level:findPrizeItem(J.PotionOfStrength)
		if prize == nil then
			local Generator = J.Generator
			prize = Generator.random(J.Random.oneOf(Generator.Category.POTION, Generator.Category.STONE))
		end
	end
	return prize
end

function LaboratoryRoom:paint(level: any)
	local Painter, Terrain, Random, Point, Dungeon = J.Painter, J.Terrain, J.Random, J.Point, J.Dungeon
	local left, top, right, bottom = self.left, self.top, self.right, self.bottom

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY_SP)

	local entrance = self:entrance()

	local pot = nil
	if entrance.x == left then
		pot = Class.make(Point, right - 1, if Random.Int(2) == 0 then top + 1 else bottom - 1)
	elseif entrance.x == right then
		pot = Class.make(Point, left + 1, if Random.Int(2) == 0 then top + 1 else bottom - 1)
	elseif entrance.y == top then
		pot = Class.make(Point, if Random.Int(2) == 0 then left + 1 else right - 1, bottom - 1)
	elseif entrance.y == bottom then
		pot = Class.make(Point, if Random.Int(2) == 0 then left + 1 else right - 1, top + 1)
	end
	Painter.set(level, pot, Terrain.ALCHEMY)

	local chapter = 1 + Dungeon.depth // 5
	J.Blob.seed(pot.x + level:width() * pot.y, 1, J.Alchemy, level)

	local pos
	repeat
		pos = level:pointToCell(self:random())
	until not (level.map[pos] ~= Terrain.EMPTY_SP or level.heaps:get(pos) ~= nil)
	level:drop(Class.make(J.EnergyCrystal):quantity(5), pos)

	local n = Random.NormalIntRange(1, 2)
	for _ = 0, n - 1 do
		repeat
			pos = level:pointToCell(self:random())
		until not (level.map[pos] ~= Terrain.EMPTY_SP or level.heaps:get(pos) ~= nil)
		level:drop(prize(level), pos)
	end

	--guide pages
	local guide = J.Document.ALCHEMY_GUIDE
	local allPages = guide:pageNames()
	local missingPages = Class.make(J.ArrayList)
	for _, page in allPages do
		if not guide:isPageFound(page) then
			missingPages:add(page)
		end
	end

	--5 pages in sewers, 10 in prison+
	local chapterTarget
	if missingPages:size() <= 5 then
		chapterTarget = 2
	else
		chapterTarget = 1
	end

	if not missingPages:isEmpty() and chapter >= chapterTarget then
		--for each chapter ahead of the target chapter, drop 1 additional page
		local pagesToDrop = math.min(missingPages:size(), (chapter - chapterTarget) + 1)

		for _ = 0, pagesToDrop - 1 do
			local p = Class.make(J.AlchemyPage)
			p:page(missingPages:removeAt(0))
			repeat
				pos = level:pointToCell(self:random())
			until not (level.map[pos] ~= Terrain.EMPTY_SP or level.heaps:get(pos) ~= nil)
			level:drop(p, pos)
		end
	end

	entrance:set(J.Room.Door.Type.LOCKED)
	level:addItemToSpawn(Class.make(J.IronKey, Dungeon.depth))
end

return LaboratoryRoom
