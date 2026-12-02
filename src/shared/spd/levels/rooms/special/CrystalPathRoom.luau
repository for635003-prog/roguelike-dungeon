-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/CrystalPathRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The two anonymous Comparators are local functions. Checked against the compiled original by
-- tests/spec/rooms.spec.luau and tests/spec/special_rooms_a.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local f32 = J.Jm.f32

local SpecialRoom = J.SpecialRoom
local CrystalPathRoom =
	Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.CrystalPathRoom", SpecialRoom)

function CrystalPathRoom:minWidth(): number
	return 7
end

function CrystalPathRoom:minHeight(): number
	return 7
end

function CrystalPathRoom:canConnect(p: any): boolean
	if not SpecialRoom.canConnect(self, p) then
		return false
	end
	--only place doors in the center
	if math.abs(f32(p.x - f32(self.right - f32((self:width() - 1) / 2)))) < 1 then
		return true
	end
	if math.abs(f32(p.y - f32(self.bottom - f32((self:height() - 1) / 2)))) < 1 then
		return true
	end
	return false
end

function CrystalPathRoom:canPlaceGrass(_p: any): boolean
	return false
end

function CrystalPathRoom:canPlaceWater(_p: any): boolean
	return false
end

function CrystalPathRoom:canPlaceTrap(_p: any): boolean
	return false
end

-- an item's class, de-exotified as the original compares them
local function regularClass(i: any): any
	local cls = Class.of(i)
	local ExoticPotion, ExoticScroll = J.ExoticPotion, J.ExoticScroll
	if Class.isA(i, ExoticPotion) then
		cls = ExoticPotion.exoToReg:get(cls)
	elseif Class.isA(i, ExoticScroll) then
		cls = ExoticScroll.exoToReg:get(cls)
	end
	return cls
end

--this prevents duplicates
function CrystalPathRoom:addRewardItem(cat: any, items: any, dupes: any)
	while true do
		local reward = J.Generator.random(cat)

		--we have to de-exotify for comparison here to weed out duplicates
		local rewardClass = regularClass(reward)

		local dupe = false
		for _, i in items do
			local iClass = regularClass(i)
			if iClass == rewardClass then
				dupes:add(reward)
				dupe = true
				break
			end
		end

		if not dupe then
			items:add(reward)
			return
		end
	end
end

-- the anonymous Comparator<Item> of paint(): rarer items (lower default chance) later
local function byRarity(cat: any, exotic: any): (any, any) -> number
	return function(a: any, b: any): number
		local aVal, bVal = 0, 0
		local aCls, bCls = Class.of(a), Class.of(b)
		if Class.isA(a, exotic) then
			aCls = exotic.exoToReg:get(aCls)
		end
		if Class.isA(b, exotic) then
			bCls = exotic.exoToReg:get(bCls)
		end
		for i = 0, cat.classes.length - 1 do
			if aCls == cat.classes[i] then
				aVal = J.Jm.toInt(cat.defaultProbsTotal[i])
			end
			if bCls == cat.classes[i] then
				bVal = J.Jm.toInt(cat.defaultProbsTotal[i])
			end
		end
		return bVal - aVal
	end
end

function CrystalPathRoom:paint(level: any)
	local Painter, Terrain, Random, Point = J.Painter, J.Terrain, J.Random, J.Point
	local CRYSTAL_DOOR = Terrain.CRYSTAL_DOOR

	Painter.fill(level, self, Terrain.WALL)

	--rooms are ordered from closest to furthest from the entrance
	local rooms = J.JArray.new(6, nil)
	for i = 0, rooms.length - 1 do
		rooms[i] = Class.make(J.EmptyRoom)
	end

	local entry = Class.make(Point, self:entrance())

	local prize1, prize2 = 0, 0
	if entry.x == self.left or entry.x == self.right then
		Painter.drawInside(level, self, entry, if self:width() > 8 then 5 else 3, Terrain.EMPTY)

		local roomW1 = if self:width() >= 9 then 2 else 1
		local roomW2 = if self:width() % 2 == 0 then 2 else 1
		local roomH = if self:height() >= 9 then 2 else 1

		if entry.x == self.left then
			rooms[0]:setPos(self.left + 1, entry.y - roomH - 1):resize(roomW1 - 1, roomH - 1)
			Painter.set(level, rooms[0].left, rooms[0].bottom + 1, CRYSTAL_DOOR)
			rooms[1]:setPos(self.left + 1, entry.y + 2):resize(roomW1 - 1, roomH - 1)
			Painter.set(level, rooms[1].left, rooms[1].top - 1, CRYSTAL_DOOR)

			rooms[2]:setPos(rooms[1].right + 2, entry.y - roomH - 1):resize(roomW1 - 1, roomH - 1)
			Painter.set(level, rooms[2].left, rooms[2].bottom + 1, CRYSTAL_DOOR)
			rooms[3]:setPos(rooms[1].right + 2, entry.y + 2):resize(roomW1 - 1, roomH - 1)
			Painter.set(level, rooms[3].left, rooms[3].top - 1, CRYSTAL_DOOR)

			rooms[4]:setPos(rooms[3].right + 2, entry.y - roomH - 1):resize(roomW2 - 1, roomH)
			Painter.set(level, rooms[4].left - 1, rooms[4].bottom - 1, CRYSTAL_DOOR)
			rooms[5]:setPos(rooms[3].right + 2, entry.y + 1):resize(roomW2 - 1, roomH)
			Painter.set(level, rooms[5].left - 1, rooms[5].top + 1, CRYSTAL_DOOR)

			prize1 = level:pointToCell(Class.make(Point, rooms[4].left, rooms[4].bottom))
			prize2 = level:pointToCell(Class.make(Point, rooms[5].left, rooms[5].top))
		else
			rooms[0]:setPos(self.right - roomW1, entry.y - roomH - 1):resize(roomW1 - 1, roomH - 1)
			Painter.set(level, rooms[0].right, rooms[0].bottom + 1, CRYSTAL_DOOR)
			rooms[1]:setPos(self.right - roomW1, entry.y + 2):resize(roomW1 - 1, roomH - 1)
			Painter.set(level, rooms[1].right, rooms[1].top - 1, CRYSTAL_DOOR)

			rooms[2]:setPos(rooms[1].left - roomW1 - 1, entry.y - roomH - 1):resize(roomW1 - 1, roomH - 1)
			Painter.set(level, rooms[2].right, rooms[2].bottom + 1, CRYSTAL_DOOR)
			rooms[3]:setPos(rooms[1].left - roomW1 - 1, entry.y + 2):resize(roomW1 - 1, roomH - 1)
			Painter.set(level, rooms[3].right, rooms[3].top - 1, CRYSTAL_DOOR)

			rooms[4]:setPos(rooms[3].left - roomW2 - 1, entry.y - roomH - 1):resize(roomW2 - 1, roomH)
			Painter.set(level, rooms[4].right + 1, rooms[4].bottom - 1, CRYSTAL_DOOR)
			rooms[5]:setPos(rooms[3].left - roomW2 - 1, entry.y + 1):resize(roomW2 - 1, roomH)
			Painter.set(level, rooms[5].right + 1, rooms[5].top + 1, CRYSTAL_DOOR)

			prize1 = level:pointToCell(Class.make(Point, rooms[4].right, rooms[4].bottom))
			prize2 = level:pointToCell(Class.make(Point, rooms[5].right, rooms[5].top))
		end
	else
		Painter.drawInside(level, self, entry, if self:height() > 8 then 5 else 3, Terrain.EMPTY)

		local roomW = if self:width() >= 9 then 2 else 1
		local roomH1 = if self:height() >= 9 then 2 else 1
		local roomH2 = if self:height() % 2 == 0 then 2 else 1

		if entry.y == self.top then
			rooms[0]:setPos(entry.x - roomW - 1, self.top + 1):resize(roomW - 1, roomH1 - 1)
			Painter.set(level, rooms[0].right + 1, rooms[0].top, CRYSTAL_DOOR)
			rooms[1]:setPos(entry.x + 2, self.top + 1):resize(roomW - 1, roomH1 - 1)
			Painter.set(level, rooms[1].left - 1, rooms[1].top, CRYSTAL_DOOR)

			rooms[2]:setPos(entry.x - roomW - 1, rooms[1].bottom + 2):resize(roomW - 1, roomH1 - 1)
			Painter.set(level, rooms[2].right + 1, rooms[2].top, CRYSTAL_DOOR)
			rooms[3]:setPos(entry.x + 2, rooms[1].bottom + 2):resize(roomW - 1, roomH1 - 1)
			Painter.set(level, rooms[3].left - 1, rooms[3].top, CRYSTAL_DOOR)

			rooms[4]:setPos(entry.x - roomW - 1, rooms[3].bottom + 2):resize(roomW, roomH2 - 1)
			Painter.set(level, rooms[4].right - 1, rooms[4].top - 1, CRYSTAL_DOOR)
			rooms[5]:setPos(entry.x + 1, rooms[3].bottom + 2):resize(roomW, roomH2 - 1)
			Painter.set(level, rooms[5].left + 1, rooms[5].top - 1, CRYSTAL_DOOR)

			prize1 = level:pointToCell(Class.make(Point, rooms[4].right, rooms[4].top))
			prize2 = level:pointToCell(Class.make(Point, rooms[5].left, rooms[5].top))
		else
			rooms[0]:setPos(entry.x - roomW - 1, self.bottom - roomH1):resize(roomW - 1, roomH1 - 1)
			Painter.set(level, rooms[0].right + 1, rooms[0].bottom, CRYSTAL_DOOR)
			rooms[1]:setPos(entry.x + 2, self.bottom - roomH1):resize(roomW - 1, roomH1 - 1)
			Painter.set(level, rooms[1].left - 1, rooms[1].bottom, CRYSTAL_DOOR)

			rooms[2]:setPos(entry.x - roomW - 1, rooms[1].top - roomH1 - 1):resize(roomW - 1, roomH1 - 1)
			Painter.set(level, rooms[2].right + 1, rooms[2].bottom, CRYSTAL_DOOR)
			rooms[3]:setPos(entry.x + 2, rooms[1].top - roomH1 - 1):resize(roomW - 1, roomH1 - 1)
			Painter.set(level, rooms[3].left - 1, rooms[3].bottom, CRYSTAL_DOOR)

			rooms[4]:setPos(entry.x - roomW - 1, rooms[3].top - roomH2 - 1):resize(roomW, roomH2 - 1)
			Painter.set(level, rooms[4].right - 1, rooms[4].bottom + 1, CRYSTAL_DOOR)
			rooms[5]:setPos(entry.x + 1, rooms[3].top - roomH2 - 1):resize(roomW, roomH2 - 1)
			Painter.set(level, rooms[5].left + 1, rooms[5].bottom + 1, CRYSTAL_DOOR)

			prize1 = level:pointToCell(Class.make(Point, rooms[4].right, rooms[4].bottom))
			prize2 = level:pointToCell(Class.make(Point, rooms[5].left, rooms[5].bottom))
		end
	end

	for _, room in rooms do
		Painter.fill(level, room, Terrain.EMPTY_SP)
	end
	Painter.set(level, prize1, Terrain.PEDESTAL)
	Painter.set(level, prize2, Terrain.PEDESTAL)

	local Generator, Item = J.Generator, J.Item
	local Category = Generator.Category

	--random potion/scroll in rooms 1-4, with lower value ones going into earlier rooms
	local potions = Class.make(J.ArrayList)
	local scrolls = Class.make(J.ArrayList)

	local duplicates = Class.make(J.ArrayList)

	local chance = J.ExoticCrystals.consumableExoticChance
	if Random.Int(2) == 0 then
		self:addRewardItem(Category.POTION, potions, duplicates)
		scrolls:add(
			if Random.Float() < chance()
				then Class.make(J.ScrollOfMetamorphosis)
				else Class.make(J.ScrollOfTransmutation)
		)
	else
		potions:add(
			if Random.Float() < chance()
				then Item.newInstance(J.PotionOfDivineInspiration)
				else Class.make(J.PotionOfExperience)
		)
		self:addRewardItem(Category.SCROLL, scrolls, duplicates)
	end
	self:addRewardItem(Category.POTION, potions, duplicates)
	self:addRewardItem(Category.SCROLL, scrolls, duplicates)
	self:addRewardItem(Category.POTION, potions, duplicates)
	self:addRewardItem(Category.SCROLL, scrolls, duplicates)

	--need to undo the changes to spawn chances that the duplicates created
	local ExoticPotion, ExoticScroll = J.ExoticPotion, J.ExoticScroll
	for _, i in duplicates do
		if Class.isA(i, ExoticPotion) then
			Generator.undoDrop(ExoticPotion.exoToReg:get(Class.of(i)))
		elseif Class.isA(i, ExoticScroll) then
			Generator.undoDrop(ExoticScroll.exoToReg:get(Class.of(i)))
		else
			Generator.undoDrop(i)
		end
	end

	--rarer potions/scrolls go later in the order
	J.Collections.sort(potions, byRarity(Category.POTION, ExoticPotion))
	J.Collections.sort(scrolls, byRarity(Category.SCROLL, ExoticScroll))

	--least valuable items go into rooms 2&3, then rooms 0&1, and finally 4&5
	local shuffle = Random.Int(2)
	level:drop(potions:removeAt(0), level:pointToCell(rooms[if shuffle == 1 then 2 else 3]:center()))
	level:drop(scrolls:removeAt(0), level:pointToCell(rooms[if shuffle == 1 then 3 else 2]:center()))

	level:drop(potions:removeAt(0), level:pointToCell(rooms[if shuffle == 1 then 0 else 1]:center()))
	level:drop(scrolls:removeAt(0), level:pointToCell(rooms[if shuffle == 1 then 1 else 0]:center()))

	--player can only see these if they unlock the previous doors, so don't count them for exploration
	level:drop(potions:removeAt(0), if shuffle == 1 then prize1 else prize2).autoExplored = true
	level:drop(scrolls:removeAt(0), if shuffle == 1 then prize2 else prize1).autoExplored = true

	local Dungeon = J.Dungeon
	level:addItemToSpawn(Class.make(J.CrystalKey, Dungeon.depth))
	level:addItemToSpawn(Class.make(J.CrystalKey, Dungeon.depth))
	level:addItemToSpawn(Class.make(J.CrystalKey, Dungeon.depth))

	self:entrance():set(J.Room.Door.Type.REGULAR)
end

return CrystalPathRoom
