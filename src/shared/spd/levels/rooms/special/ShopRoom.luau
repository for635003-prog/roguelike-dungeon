-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/rooms/special/ShopRoom.java
-- (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- ChooseBag's
-- HashMap<Bag, Integer> is keyed by objects, so it iterates in insertion order (section 4): which
-- bag a tie of counts picks is the original's identity-hash order, which no run repeats; a bag that
-- saves strictly more space is picked on both sides. Checked against the compiled original by
-- tests/spec/special_rooms_a.spec.luau.

local J = require(script.Parent.Parent.Parent.Parent.Parent.J)
local Class = J.Class
local Jm = J.Jm

local SpecialRoom = J.SpecialRoom
local ShopRoom = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.rooms.special.ShopRoom", SpecialRoom)

function ShopRoom:init()
	SpecialRoom.init(self)
	self.itemsToSpawn = nil :: any
end

function ShopRoom:minWidth(): number
	return math.max(7, Jm.toInt(math.sqrt(self:spacesNeeded()) + 3))
end

function ShopRoom:minHeight(): number
	return math.max(7, Jm.toInt(math.sqrt(self:spacesNeeded()) + 3))
end

function ShopRoom:spacesNeeded(): number
	if self.itemsToSpawn == nil then
		self.itemsToSpawn = ShopRoom.generateItems()
	end

	--sandbags spawn based on current level of an hourglass the player may be holding
	-- so, to avoid rare cases of min sizes differing based on that, we ignore all sandbags
	-- and then add 4 items in all cases, which is max number of sandbags that can be in the shop
	local spacesNeeded = self.itemsToSpawn:size()
	for _, i in self.itemsToSpawn do
		if Class.isA(i, J.TimekeepersHourglass.sandBag) then
			spacesNeeded -= 1
		end
	end
	spacesNeeded += 4

	--we also add 1 more space, for the shopkeeper
	spacesNeeded += 1
	return spacesNeeded
end

function ShopRoom:paint(level: any)
	local Painter, Terrain = J.Painter, J.Terrain

	Painter.fill(level, self, Terrain.WALL)
	Painter.fill(level, self, 1, Terrain.EMPTY_SP)

	self:placeShopkeeper(level)

	self:placeItems(level)

	for _, door in self.connected:values() do
		door:set(J.Room.Door.Type.REGULAR)
	end
end

function ShopRoom:canPlaceCharacter(_p: any, _l: any): boolean
	return false --no wandering or teleporting into shops
end

function ShopRoom:placeShopkeeper(level: any)
	local pos = level:pointToCell(self:center())

	local shopkeeper = Class.make(J.Shopkeeper)
	shopkeeper.pos = pos
	level.mobs:add(shopkeeper)
end

function ShopRoom:placeItems(level: any)
	local Terrain, Heap = J.Terrain, J.Heap

	if self.itemsToSpawn == nil then
		self.itemsToSpawn = ShopRoom.generateItems()
	end

	local entryInset = Class.make(J.Point, self:entrance())
	if entryInset.y == self.top then
		entryInset.y += 1
	elseif entryInset.y == self.bottom then
		entryInset.y -= 1
	elseif entryInset.x == self.left then
		entryInset.x += 1
	else
		entryInset.x -= 1
	end

	local curItemPlace = entryInset:clone()

	local inset = 1

	for _, item in self.itemsToSpawn:toArray() do
		--place items in a clockwise pattern
		if curItemPlace.x == self.left + inset and curItemPlace.y ~= self.top + inset then
			curItemPlace.y -= 1
		elseif curItemPlace.y == self.top + inset and curItemPlace.x ~= self.right - inset then
			curItemPlace.x += 1
		elseif curItemPlace.x == self.right - inset and curItemPlace.y ~= self.bottom - inset then
			curItemPlace.y += 1
		else
			curItemPlace.x -= 1
		end

		--once we get to the inset from the entrance again, move another cell inward and loop
		if curItemPlace:equals(entryInset) then
			if entryInset.y == self.top + inset then
				entryInset.y += 1
			elseif entryInset.y == self.bottom - inset then
				entryInset.y -= 1
			end
			if entryInset.x == self.left + inset then
				entryInset.x += 1
			elseif entryInset.x == self.right - inset then
				entryInset.x -= 1
			end
			inset += 1

			if inset > (math.min(self:width(), self:height()) - 3) // 2 then
				break --out of space!
			end

			curItemPlace = entryInset:clone()

			--make sure to step forward again
			if curItemPlace.x == self.left + inset and curItemPlace.y ~= self.top + inset then
				curItemPlace.y -= 1
			elseif curItemPlace.y == self.top + inset and curItemPlace.x ~= self.right - inset then
				curItemPlace.x += 1
			elseif curItemPlace.x == self.right - inset and curItemPlace.y ~= self.bottom - inset then
				curItemPlace.y += 1
			else
				curItemPlace.x -= 1
			end
		end

		local cell = level:pointToCell(curItemPlace)
		--prevents high grass from being trampled, potentially dropping dew/seeds onto shop items
		if level.map[cell] == Terrain.HIGH_GRASS then
			J.Level.set(cell, Terrain.GRASS, level)
			J.GameScene.updateMap(cell)
		end
		level:drop(item, cell).type = Heap.Type.FOR_SALE
		self.itemsToSpawn:remove(item)
	end

	--we didn't have enough space to place everything neatly, so now just fill in anything left
	if not self.itemsToSpawn:isEmpty() then
		for _, p in self:getPoints() do
			local cell = level:pointToCell(p)
			if
				(level.map[cell] == Terrain.EMPTY_SP or level.map[cell] == Terrain.EMPTY)
				and level.heaps:get(cell) == nil
				and level:findMob(cell) == nil
			then
				level:drop(self.itemsToSpawn:removeAt(0), level:pointToCell(p)).type = Heap.Type.FOR_SALE
			end
			if self.itemsToSpawn:isEmpty() then
				break
			end
		end
	end

	if not self.itemsToSpawn:isEmpty() then
		J.ShatteredPixelDungeon.reportException("RuntimeException: failed to place all items in a shop!")
	end
end

-- protected static ArrayList<Item> generateItems()
function ShopRoom.generateItems(): any
	local Dungeon, Generator, Random = J.Dungeon, J.Generator, J.Random
	local Category = Generator.Category

	local itemsToSpawn = Class.make(J.ArrayList)

	local w
	local m
	local depth = Dungeon.depth
	if depth == 11 then
		w = Generator.random(Generator.wepTiers[2])
		m = Generator.random(Generator.misTiers[2])
		itemsToSpawn:add(Class.make(J.MailArmor):identify(false))
	elseif depth == 16 then
		w = Generator.random(Generator.wepTiers[3])
		m = Generator.random(Generator.misTiers[3])
		itemsToSpawn:add(Class.make(J.ScaleArmor):identify(false))
	elseif depth == 20 or depth == 21 then
		w = Generator.random(Generator.wepTiers[4])
		m = Generator.random(Generator.misTiers[4])
		itemsToSpawn:add(Class.make(J.PlateArmor):identify(false))
		itemsToSpawn:add(Class.make(J.Torch))
		itemsToSpawn:add(Class.make(J.Torch))
		itemsToSpawn:add(Class.make(J.Torch))
	else -- case 6: default:
		w = Generator.random(Generator.wepTiers[1])
		m = Generator.random(Generator.misTiers[1])
		itemsToSpawn:add(Class.make(J.LeatherArmor):identify(false))
	end
	w:enchant(nil)
	w.cursed = false
	w:level(0)
	w:identify(false)
	itemsToSpawn:add(w)

	m:enchant(nil)
	m.cursed = false
	m:level(0)
	m:identify(false)
	itemsToSpawn:add(m)

	itemsToSpawn:add(J.TippedDart.randomTipped(2))

	itemsToSpawn:add(Class.make(J.Alchemize):quantity(Random.IntRange(2, 3)))

	local bag = ShopRoom.ChooseBag(Dungeon.hero.belongings)
	if bag ~= nil then
		itemsToSpawn:add(bag)
	end

	itemsToSpawn:add(Class.make(J.PotionOfHealing))
	itemsToSpawn:add(Generator.randomUsingDefaults(Category.POTION))
	itemsToSpawn:add(Generator.randomUsingDefaults(Category.POTION))

	itemsToSpawn:add(Class.make(J.ScrollOfIdentify))
	itemsToSpawn:add(Class.make(J.ScrollOfRemoveCurse))
	itemsToSpawn:add(Class.make(J.ScrollOfMagicMapping))

	for _ = 0, 1 do
		itemsToSpawn:add(
			if Random.Int(2) == 0
				then Generator.randomUsingDefaults(Category.POTION)
				else Generator.randomUsingDefaults(Category.SCROLL)
		)
	end

	itemsToSpawn:add(Class.make(J.SmallRation))
	itemsToSpawn:add(Class.make(J.SmallRation))

	local r = Random.Int(4)
	if r == 0 then
		itemsToSpawn:add(Class.make(J.Bomb))
	elseif r == 1 or r == 2 then
		itemsToSpawn:add(Class.make(J.Bomb.DoubleBomb))
	elseif r == 3 then
		itemsToSpawn:add(Class.make(J.Honeypot))
	end

	itemsToSpawn:add(Class.make(J.Ankh))
	itemsToSpawn:add(Class.make(J.StoneOfAugmentation))

	local TimekeepersHourglass = J.TimekeepersHourglass
	local hourglass = Dungeon.hero.belongings:getItem(TimekeepersHourglass)
	if hourglass ~= nil and hourglass:isIdentified() and not hourglass.cursed then
		local bags = 0
		--creates the given float percent of the remaining bags to be dropped.
		--this way players who get the hourglass late can still max it, usually.
		local f32 = Jm.f32
		if depth == 6 then
			bags = Jm.toInt(math.ceil(f32((5 - hourglass.sandBags) * f32(0.20))))
		elseif depth == 11 then
			bags = Jm.toInt(math.ceil(f32((5 - hourglass.sandBags) * f32(0.25))))
		elseif depth == 16 then
			bags = Jm.toInt(math.ceil(f32((5 - hourglass.sandBags) * f32(0.50))))
		elseif depth == 20 or depth == 21 then
			bags = Jm.toInt(math.ceil(f32((5 - hourglass.sandBags) * f32(0.80))))
		end

		for _ = 1, bags do
			itemsToSpawn:add(Class.make(TimekeepersHourglass.sandBag))
			hourglass.sandBags += 1
		end
	end

	local rare
	local roll = Random.Int(10)
	if roll == 0 then
		rare = Generator.random(Category.WAND)
		rare:level(0)
	elseif roll == 1 then
		rare = Generator.random(Category.RING)
		rare:level(0)
	elseif roll == 2 then
		rare = Generator.random(Category.ARTIFACT)
	else
		rare = Class.make(J.Stylus)
	end
	rare.cursed = false
	rare.cursedKnown = true
	itemsToSpawn:add(rare)

	--use a new generator here to prevent items in shop stock affecting levelgen RNG (e.g. sandbags)
	--we can use a random long for the seed as it will be the same long every time
	Random.pushGenerator(Random.Long())
	Random.shuffleList(itemsToSpawn)
	Random.popGenerator()

	return itemsToSpawn
end

-- protected static Bag ChooseBag(Belongings pack)
function ShopRoom.ChooseBag(pack: any): any
	local LimitedDrops = J.Dungeon.LimitedDrops
	local VelvetPouch, ScrollHolder = J.VelvetPouch, J.ScrollHolder
	local PotionBandolier, MagicalHolster = J.PotionBandolier, J.MagicalHolster

	--generate a hashmap of all valid bags.
	local bags = Class.make(J.HashMap)
	if not LimitedDrops.VELVET_POUCH:dropped() then
		bags:put(Class.make(VelvetPouch), 1)
	end
	if not LimitedDrops.SCROLL_HOLDER:dropped() then
		bags:put(Class.make(ScrollHolder), 0)
	end
	if not LimitedDrops.POTION_BANDOLIER:dropped() then
		bags:put(Class.make(PotionBandolier), 0)
	end
	if not LimitedDrops.MAGICAL_HOLSTER:dropped() then
		bags:put(Class.make(MagicalHolster), 0)
	end

	if bags:isEmpty() then
		return nil
	end

	--count up items in the main bag
	for _, item in pack.backpack.items do
		for _, bag in bags:keySet() do
			if bag:canHold(item) then
				bags:put(bag, bags:get(bag) + 1)
			end
		end
	end

	--find which bag will result in most inventory savings, drop that.
	local bestBag = nil
	for _, bag in bags:keySet() do
		-- selene: allow(if_same_then_else)
		if bestBag == nil then
			bestBag = bag
		elseif bags:get(bag) > bags:get(bestBag) then
			bestBag = bag
		end
	end

	if Class.isA(bestBag, VelvetPouch) then
		LimitedDrops.VELVET_POUCH:drop()
	elseif Class.isA(bestBag, ScrollHolder) then
		LimitedDrops.SCROLL_HOLDER:drop()
	elseif Class.isA(bestBag, PotionBandolier) then
		LimitedDrops.POTION_BANDOLIER:drop()
	elseif Class.isA(bestBag, MagicalHolster) then
		LimitedDrops.MAGICAL_HOLSTER:drop()
	end

	return bestBag
end

return ShopRoom
