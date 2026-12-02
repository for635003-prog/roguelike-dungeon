-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/RegularLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class. painter() is abstract. Java's fields `rooms` and `builder` share their names with
-- the methods rooms() and builder(), so the fields are `_rooms` and `_builder` (docs/PORTING.md
-- section 3). room(Class) and room(int pos) are one method, told apart by a number;
-- randomDropCell() and randomDropCell(Class) are one, the class defaulting to StandardRoom.
-- Random.shuffle(ArrayList) is Random.shuffleList. The static `limitedDocs` (a HashMap keyed by
-- Document, only looked up) is made on first use by the local limitedDocs().
--
-- Checked against the full dumps of tools/oracle/levelgen (floors 1 to 5 of many seeds, cell for
-- cell, every heap, mob, trap, plant, blob and bundle) by tests/spec/levelgen.spec.luau, against
-- its rooms mode by tests/spec/rooms.spec.luau, and mobLimit and randomDestination against
-- tools/oracle/MobsOracle.java by tests/spec/mobs.spec.luau.

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local f32 = Jm.f32

local Level = J.Level
local RegularLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.RegularLevel", Level)

function RegularLevel:init()
	Level.init(self)
	self._rooms = nil :: any

	self._builder = nil :: any

	self.roomEntrance = nil :: any
	self.roomExit = nil :: any
end

function RegularLevel:build(): boolean
	self._builder = self:builder()

	local initRooms = self:initRooms()
	J.Random.shuffleList(initRooms)

	repeat
		for _, r in initRooms do
			r.neigbours:clear()
			r.connected:clear()
		end
		self._rooms = self._builder:build(initRooms:clone())
	until self._rooms ~= nil

	return self:painter():paint(self, self._rooms)
end

function RegularLevel:initRooms(): any
	local Dungeon = J.Dungeon
	local Feeling = Level.Feeling
	local initRooms = Class.make(J.ArrayList)
	self.roomEntrance = J.EntranceRoom.createEntrance()
	initRooms:add(self.roomEntrance)
	self.roomExit = J.ExitRoom.createExit()
	initRooms:add(self.roomExit)

	--force max standard rooms and multiple by 1.5x for large levels
	local standards = self:standardRooms(self.feeling == Feeling.LARGE)
	if self.feeling == Feeling.LARGE then
		standards = math.ceil(f32(standards * f32(1.5)))
	end
	local StandardRoom = J.StandardRoom
	local i = 0
	while i < standards do
		local s
		repeat
			s = StandardRoom.createRoom()
		until s:setSizeCat(standards - i)
		i += s:sizeFactor() - 1
		initRooms:add(s)
		i += 1
	end

	if Dungeon.shopOnLevel() then
		initRooms:add(Class.make(J.ShopRoom))
	end

	--force max special rooms and add one more for large levels
	local specials = self:specialRooms(self.feeling == Feeling.LARGE)
	if self.feeling == Feeling.LARGE then
		specials += 1
	end
	local SpecialRoom = J.SpecialRoom
	SpecialRoom.initForFloor()
	i = 0
	while i < specials do
		local s = SpecialRoom.createRoom()
		if Class.isA(s, J.PitRoom) then
			specials += 1
		end
		initRooms:add(s)
		i += 1
	end

	local SecretRoom = J.SecretRoom
	local secrets = SecretRoom.secretsForFloor(Dungeon.depth)
	--one additional secret for secret levels
	if self.feeling == Feeling.SECRETS then
		secrets += 1
	end
	for _ = 0, secrets - 1 do
		initRooms:add(SecretRoom.createRoom())
	end

	return initRooms
end

function RegularLevel:standardRooms(_forceMax: boolean): number
	return 0
end

function RegularLevel:specialRooms(_forceMax: boolean): number
	return 0
end

function RegularLevel:builder(): any
	local Random = J.Random
	if Random.Int(2) == 0 then
		return Class.make(J.LoopBuilder):setLoopShape(2, Random.Float(0, f32(0.65)), Random.Float(0, f32(0.50)))
	else
		return Class.make(J.FigureEightBuilder):setLoopShape(2, Random.Float(f32(0.3), f32(0.8)), 0)
	end
end

-- protected abstract Painter painter();

function RegularLevel:nTraps(): number
	return J.Random.NormalIntRange(2, 3 + (J.Dungeon.depth // 5))
end

function RegularLevel:trapClasses(): any
	return JArray.of(J.WornDartTrap)
end

function RegularLevel:trapChances(): any
	return JArray.of(1)
end

function RegularLevel:mobLimit(): number
	local Dungeon = J.Dungeon
	if Dungeon.depth <= 1 then
		if not J.Statistics.amuletObtained then
			return 0
		else
			return 10
		end
	end

	local mobs = 3 + Dungeon.depth % 5 + J.Random.Int(3)
	if self.feeling == Level.Feeling.LARGE then
		mobs = math.ceil(f32(mobs * f32(1.33)))
	end
	return mobs
end

function RegularLevel:createMobs()
	local Dungeon = J.Dungeon
	local Random = J.Random
	local PathFinder = J.PathFinder
	local Terrain = J.Terrain
	local Char = J.Char
	--on floor 1, 8 pre-set mobs are created so the player can get level 2.
	local mobsToSpawn = if Dungeon.depth == 1 then 8 else self:mobLimit()

	local stdRooms = Class.make(J.ArrayList)
	for _, room in self._rooms do
		if Class.isA(room, J.StandardRoom) then
			for _ = 0, room:mobSpawnWeight() - 1 do
				stdRooms:add(room)
			end
		end
	end
	Random.shuffleList(stdRooms)
	-- Java's Iterator over stdRooms: the index of the next room
	local stdRoomIter = 0

	--enemies cannot be within a 8-tile FOV or 8-tile open space walk from the entrance
	local entranceFOV = JArray.new(self:length(), false)
	local c = self:cellToPoint(self:entrance())
	J.ShadowCaster.castShadow(c.x, c.y, self:width(), entranceFOV, self.losBlocking, 8)

	local entranceWalkable = J.BArray.not_(self.solid, nil)

	--doors within the entrance room are ignored for this walk, but doors on the edge are not
	for y = self.roomEntrance.top + 1, self.roomEntrance.bottom - 1 do
		for x = self.roomEntrance.left + 1, self.roomEntrance.right - 1 do
			local cell = x + y * self:width()
			if self.passable[cell] then
				entranceWalkable[cell] = true
			end
		end
	end

	PathFinder.buildDistanceMap(self:entrance(), entranceWalkable, 8)

	local spawning = Class.make(J.ArrayList)
	while spawning:size() < mobsToSpawn do
		local mob = self:createMob()
		self:rollForChampion(mob)
		spawning:add(mob)
	end

	-- the do-while condition both placement loops share
	local function badCell(mob: any, roomToSpawn: any): boolean
		local pos = mob.pos
		return self:findMob(pos) ~= nil
			or entranceFOV[pos]
			or PathFinder.distance[pos] ~= Jm.INT_MAX
			or not self.passable[pos]
			or self.solid[pos]
			or not roomToSpawn:canPlaceCharacter(self:cellToPoint(pos), self)
			or pos == self:exit()
			or self.traps:get(pos) ~= nil
			or self.plants:get(pos) ~= nil
			or (not self.openSpace[pos] and mob:properties():contains(Char.Property.LARGE))
	end

	while not spawning:isEmpty() do
		local mob = spawning:get(0)
		local roomToSpawn

		if stdRoomIter >= stdRooms:size() then
			stdRoomIter = 0
		end
		roomToSpawn = stdRooms:get(stdRoomIter)
		stdRoomIter += 1

		local tries = 30
		repeat
			mob.pos = self:pointToCell(roomToSpawn:random())
			tries -= 1
		until not (tries >= 0 and badCell(mob, roomToSpawn))

		if tries >= 0 then
			self.mobs:add(mob)
			spawning:remove(mob)

			--chance to add a second mob to this room, except on floor 1
			if Dungeon.depth > 1 and not spawning:isEmpty() and Random.Int(4) == 0 then
				mob = spawning:get(0)

				tries = 30
				repeat
					mob.pos = self:pointToCell(roomToSpawn:random())
					tries -= 1
				until not (tries >= 0 and badCell(mob, roomToSpawn))

				if tries >= 0 then
					self.mobs:add(mob)
					spawning:remove(mob)
				end
			end
		end
	end

	for _, m in self.mobs do
		if self.map[m.pos] == Terrain.HIGH_GRASS or self.map[m.pos] == Terrain.FURROWED_GRASS then
			self.map[m.pos] = Terrain.GRASS
			self.losBlocking[m.pos] = false
		end
	end
end

function RegularLevel:randomRespawnCell(ch: any): number
	local Actor = J.Actor
	local Char = J.Char
	local count = 0
	local cell = -1

	while true do
		count += 1
		if count > 30 then
			return -1
		end

		local room = self:randomRoom(J.StandardRoom)
		if room == nil or room == self.roomEntrance then
			continue
		end

		cell = self:pointToCell(room:random(1))
		if
			not self.heroFOV[cell]
			and Actor.findChar(cell) == nil
			and self.passable[cell]
			and not self.solid[cell]
			and (not Char.hasProp(ch, Char.Property.LARGE) or self.openSpace[cell])
			and room:canPlaceCharacter(self:cellToPoint(cell), self)
			and cell ~= self:exit()
		then
			return cell
		end
	end
end

function RegularLevel:randomDestination(ch: any): number
	local Random = J.Random
	local Char = J.Char
	local count = 0
	local cell = -1

	while true do
		count += 1
		if count > 30 then
			return -1
		end

		local room = Random.element(self._rooms)
		if room == nil then
			continue
		end

		local points = room:charPlaceablePoints(self)
		if not points:isEmpty() then
			cell = self:pointToCell(Random.element(points))
			if self.passable[cell] and (not Char.hasProp(ch, Char.Property.LARGE) or self.openSpace[cell]) then
				return cell
			end
		end
	end
end

local limitedDocsMap: any = nil
-- the static HashMap<Document, Dungeon.LimitedDrops> limitedDocs, made on first use
local function limitedDocs(): any
	if limitedDocsMap == nil then
		local Document = J.Document
		local LimitedDrops = J.Dungeon.LimitedDrops
		limitedDocsMap = Class.make(J.HashMap)
		limitedDocsMap:put(Document.SEWERS_GUARD, LimitedDrops.LORE_SEWERS)
		limitedDocsMap:put(Document.PRISON_WARDEN, LimitedDrops.LORE_PRISON)
		limitedDocsMap:put(Document.CAVES_EXPLORER, LimitedDrops.LORE_CAVES)
		limitedDocsMap:put(Document.CITY_WARLOCK, LimitedDrops.LORE_CITY)
		limitedDocsMap:put(Document.HALLS_KING, LimitedDrops.LORE_HALLS)
	end
	return limitedDocsMap
end

-- grass a drop lands on is cut, as every block of createItems does
local function cutGrass(self: any, cell: number)
	local Terrain = J.Terrain
	if self.map[cell] == Terrain.HIGH_GRASS or self.map[cell] == Terrain.FURROWED_GRASS then
		self.map[cell] = Terrain.GRASS
		self.losBlocking[cell] = false
	end
end

function RegularLevel:createItems()
	local Dungeon = J.Dungeon
	local Random = J.Random
	local Generator = J.Generator
	local Heap = J.Heap
	local Mimic = J.Mimic
	local MimicTooth = J.MimicTooth
	local Feeling = Level.Feeling

	-- drops 3/4/5 items 60%/30%/10% of the time
	local nItems = 3 + Random.chances(JArray.of(6, 3, 1))

	if self.feeling == Feeling.LARGE then
		nItems += 2
	end

	for _ = 0, nItems - 1 do
		local toDrop = Generator.random()
		if toDrop == nil then
			continue
		end

		local cell = self:randomDropCell()
		cutGrass(self, cell)

		local typ = nil
		local roll = Random.Int(20)
		local spawnedMimic = false
		if roll == 0 then
			typ = Heap.Type.SKELETON
		elseif roll >= 1 and roll <= 4 then
			--base mimic chance is 1/20, regular chest is 4/20
			-- so each +1x mimic spawn rate converts to a 25% chance here
			if Random.Float() < f32(f32(MimicTooth.mimicChanceMultiplier() - 1) / 4) and self:findMob(cell) == nil then
				self.mobs:add(Mimic.spawnAt(cell, toDrop))
				spawnedMimic = true
			else
				typ = Heap.Type.CHEST
			end
		elseif roll == 5 then
			if Dungeon.depth > 1 and self:findMob(cell) == nil then
				self.mobs:add(Mimic.spawnAt(cell, toDrop))
				spawnedMimic = true
			else
				typ = Heap.Type.CHEST
			end
		else
			typ = Heap.Type.HEAP
		end
		-- the switch's `continue`
		if spawnedMimic then
			continue
		end

		if
			(Class.isA(toDrop, J.Artifact) and Random.Int(2) == 0)
			or (toDrop:isUpgradable() and Random.Int(4 - toDrop:level()) == 0)
		then
			local mimicChance = f32(f32(1 / f32(10)) * MimicTooth.mimicChanceMultiplier())
			if Dungeon.depth > 1 and Random.Float() < mimicChance and self:findMob(cell) == nil then
				self.mobs:add(Mimic.spawnAt(cell, J.GoldenMimic, toDrop))
			else
				local dropped = self:drop(toDrop, cell)
				if self.heaps:get(cell) == dropped then
					dropped.type = Heap.Type.LOCKED_CHEST
					self:addItemToSpawn(Class.make(J.GoldenKey, Dungeon.depth))
				end
			end
		else
			local dropped = self:drop(toDrop, cell)
			dropped.type = typ
			if typ == Heap.Type.SKELETON then
				dropped:setHauntedIfCursed()
			end
		end
	end

	for _, item in self.itemsToSpawn do
		local cell = self:randomDropCell()
		if Class.isA(item, J.TrinketCatalyst) then
			self:drop(item, cell).type = Heap.Type.LOCKED_CHEST
			local keyCell = self:randomDropCell()
			self:drop(Class.make(J.GoldenKey, Dungeon.depth), keyCell).type = Heap.Type.HEAP
			cutGrass(self, keyCell)
		else
			self:drop(item, cell).type = Heap.Type.HEAP
		end
		cutGrass(self, cell)
	end

	--use separate generator(s) for this to prevent held items, meta progress, and talents from affecting levelgen
	--we can use a random long for these as they will be the same longs every time

	Random.pushGenerator(Random.Long())
	if Dungeon.isChallenged(J.Challenges.DARKNESS) then
		local cell = self:randomDropCell()
		cutGrass(self, cell)
		self:drop(Class.make(J.Torch), cell)
		--add a second torch to help with the larger floor
		if self.feeling == Feeling.LARGE then
			cell = self:randomDropCell()
			cutGrass(self, cell)
			self:drop(Class.make(J.Torch), cell)
		end
	end
	Random.popGenerator()

	Random.pushGenerator(Random.Long())
	local bonesItems = J.Bones.get()
	if bonesItems ~= nil then
		local cell = self:randomDropCell()
		cutGrass(self, cell)
		for _, i in bonesItems do
			self:drop(i, cell):setHauntedIfCursed().type = Heap.Type.REMAINS
		end
	end
	Random.popGenerator()

	Random.pushGenerator(Random.Long())
	local DriedRose = J.DriedRose
	local rose = Dungeon.hero.belongings:getItem(DriedRose)
	if rose ~= nil and rose:isIdentified() and not rose.cursed and J.Ghost.Quest.completed() then
		--aim to drop 1 petal every 2 floors
		local petalsNeeded = Jm.toInt(math.ceil(f32(f32((Dungeon.depth // 2) - rose.droppedPetals) / 3)))

		for _ = 1, petalsNeeded do
			--the player may miss a single petal and still max their rose.
			if rose.droppedPetals < 11 then
				local item = Class.make(DriedRose.Petal)
				local cell = self:randomDropCell()
				self:drop(item, cell).type = Heap.Type.HEAP
				cutGrass(self, cell)
				rose.droppedPetals += 1
			end
		end
	end
	Random.popGenerator()

	--cached rations try to drop in a special room on floors 2/4/7, to a max of 2/3
	--we increment dropped by 2 for compatibility with old saves, when the talent dropped 4/6 items
	Random.pushGenerator(Random.Long())
	local Talent = J.Talent
	if Dungeon.hero:hasTalent(Talent.CACHED_RATIONS) then
		local dropped = J.Buff.affect(Dungeon.hero, Talent.CachedRationsDropped)
		local targetFloor = Jm.toInt(2 + dropped:count())
		if dropped:count() > 4 then
			targetFloor += 1
		end
		if
			Dungeon.depth >= targetFloor
			and dropped:count() < 2 + 2 * Dungeon.hero:pointsInTalent(Talent.CACHED_RATIONS)
		then
			local Terrain = J.Terrain
			local cell
			local tries = 100
			local valid
			repeat
				cell = self:randomDropCell(J.SpecialRoom)
				valid = cell ~= -1
					and not Class.isA(self:room(cell), J.SecretRoom)
					and not Class.isA(self:room(cell), J.ShopRoom)
					and self.map[cell] ~= Terrain.EMPTY_SP
					and self.map[cell] ~= Terrain.WATER
					and self.map[cell] ~= Terrain.PEDESTAL
				local more = tries > 0
				tries -= 1
			until not (more and not valid)
			if valid then
				cutGrass(self, cell)
				self:drop(Class.make(J.SupplyRation), cell).type = Heap.Type.CHEST
				dropped:countUp(2)
			end
		end
	end
	Random.popGenerator()

	--guide pages
	Random.pushGenerator(Random.Long())
	local Document = J.Document
	local allPages = Document.ADVENTURERS_GUIDE:pageNames()
	local missingPages = Class.make(J.ArrayList)
	for _, page in allPages do
		if not Document.ADVENTURERS_GUIDE:isPageFound(page) then
			missingPages:add(page)
		end
	end

	--a total of 6 pages drop randomly, the rest are specially dropped or are given at the start
	missingPages:remove(Document.GUIDE_SEARCHING)

	--chance to find a page is 0/25/50/75/100% for floors 1/2/3/4/5+
	local dropChance = f32(f32(0.25) * (Dungeon.depth - 1))
	if not missingPages:isEmpty() and Random.Float() < dropChance then
		local p = Class.make(J.GuidePage)
		p:page(missingPages:get(0))
		local cell = self:randomDropCell()
		cutGrass(self, cell)
		self:drop(p, cell)
	end
	Random.popGenerator()

	--lore pages
	--TODO a fair bit going on here, I might want to refactor/externalize this in the future
	Random.pushGenerator(Random.Long())
	if Document.ADVENTURERS_GUIDE:allPagesFound() then
		local region = 1 + Jm.idiv(Dungeon.depth - 1, 5)

		local regionDoc
		if region == 1 then
			regionDoc = Document.SEWERS_GUARD
		elseif region == 2 then
			regionDoc = Document.PRISON_WARDEN
		elseif region == 3 then
			regionDoc = Document.CAVES_EXPLORER
		elseif region == 4 then
			regionDoc = Document.CITY_WARLOCK
		elseif region == 5 then
			regionDoc = Document.HALLS_KING
		else
			regionDoc = nil
		end

		if regionDoc ~= nil and not regionDoc:allPagesFound() then
			local limit = limitedDocs():get(regionDoc)

			if limit == nil or not limit:dropped() then
				local totalPages = 0
				local pagesFound = 0
				local pageToDrop = nil
				for _, page in regionDoc:pageNames() do
					totalPages += 1
					if not regionDoc:isPageFound(page) then
						if pageToDrop == nil then
							pageToDrop = page
						end
					else
						pagesFound += 1
					end
				end
				local percentComplete = f32(pagesFound / totalPages)

				-- initial value is the first floor in a region
				local targetFloor = 5 * (region - 1) + 1
				targetFloor += Jm.round(f32(3 * percentComplete))

				--TODO maybe drop last page in boss floor with custom logic?
				if Dungeon.depth >= targetFloor then
					local page = J.RegionLorePage.pageForDoc(regionDoc)
					page:page(pageToDrop)
					local cell = self:randomDropCell()
					cutGrass(self, cell)
					self:drop(page, cell)
					if limit ~= nil then
						limit:drop()
					end
				end
			end
		end
	end
	Random.popGenerator()

	--ebony mimics >:)
	Random.pushGenerator(Random.Long())
	if Random.Float() < MimicTooth.ebonyMimicChance() then
		local Terrain = J.Terrain
		local candidateCells = Class.make(J.ArrayList)
		if Random.Int(2) == 0 then
			for _, h in self.heaps:valueList() do
				if
					h.type == Heap.Type.HEAP
					and not Class.isA(self:room(h.pos), J.SpecialRoom)
					and self:findMob(h.pos) == nil
				then
					candidateCells:add(h.pos)
				end
			end
		end

		if candidateCells:isEmpty() then
			if Random.Int(5) == 0 and self:findMob(self:exit()) == nil then
				candidateCells:add(self:exit())
			else
				for i = 0, self:length() - 1 do
					if self.map[i] == Terrain.DOOR and self:findMob(i) == nil then
						candidateCells:add(i)
					end
				end
			end
		end

		local pos = Random.element(candidateCells)
		self.mobs:add(Mimic.spawnAt(pos, J.EbonyMimic, false))
	end
	Random.popGenerator()

	--extra spyglass loot
	Random.pushGenerator(Random.Long())
	local items = Jm.toInt(f32(Random.Float() + J.CrackedSpyglass.extraLootChance()))
	for _ = 0, items - 1 do
		local cell = self:randomDropCell()
		cutGrass(self, cell)
		self:drop(Generator.randomUsingDefaults(), cell).hidden = true
	end
	Random.popGenerator()

	--extra exotic crystals loot
	Random.pushGenerator(Random.Long())
	if Random.Float() < J.ExoticCrystals.extraConsumableChance() then
		local item = Generator.random(Random.oneOf(Generator.Category.POTION, Generator.Category.SCROLL))
		local cell = self:randomDropCell()
		cutGrass(self, cell)
		self:drop(item, cell)
	end
	Random.popGenerator()
end

function RegularLevel:rooms(): any
	return Class.make(J.ArrayList, self._rooms)
end

function RegularLevel:randomRoom(cls: any): any
	J.Random.shuffleList(self._rooms)
	return self:room(cls)
end

-- room(Class type): the first room of the type; room(int pos): the room the cell is inside
function RegularLevel:room(arg: any): any
	if type(arg) == "number" then
		local pos = arg
		for _, room in self._rooms do
			if room:inside(self:cellToPoint(pos)) then
				return room
			end
		end

		return nil
	end
	for _, r in self._rooms do
		if Class.isA(r, arg) then
			return r
		end
	end

	return nil
end

-- randomDropCell() and randomDropCell(Class roomType)
function RegularLevel:randomDropCell(roomType: any?): number
	roomType = roomType or J.StandardRoom
	local tries = 100
	while true do
		local more = tries > 0
		tries -= 1
		if not more then
			break
		end
		local room = self:randomRoom(roomType)
		if room == nil then
			return -1
		end
		if room ~= self.roomEntrance then
			local pos = self:pointToCell(room:random())
			if
				self.passable[pos]
				and not self.solid[pos]
				and pos ~= self:exit()
				and self.heaps:get(pos) == nil
				and room:canPlaceItem(self:cellToPoint(pos), self)
				and self:findMob(pos) == nil
			then
				local t = self.traps:get(pos)

				--items cannot spawn on traps which destroy items
				if
					t == nil
					or not (
						Class.isA(t, J.BurningTrap)
						or Class.isA(t, J.BlazingTrap)
						or Class.isA(t, J.ChillingTrap)
						or Class.isA(t, J.FrostTrap)
						or Class.isA(t, J.ExplosiveTrap)
						or Class.isA(t, J.DisintegrationTrap)
						or Class.isA(t, J.PitfallTrap)
					)
				then
					return pos
				end
			end
		end
	end
	return -1
end

function RegularLevel:fallCell(fallIntoPit: boolean): number
	if fallIntoPit then
		for _, room in self._rooms do
			if Class.isA(room, J.PitRoom) then
				local candidates = Class.make(J.ArrayList)
				for _, p in room:getPoints() do
					local cell = self:pointToCell(p)
					if self.passable[cell] and self:findMob(cell) == nil then
						candidates:add(cell)
					end
				end

				if not candidates:isEmpty() then
					return J.Random.element(candidates)
				end
			end
		end
	end

	return Level.fallCell(self, fallIntoPit)
end

function RegularLevel:levelExplorePercent(depth: number): number
	local Heap = J.Heap
	local Terrain = J.Terrain
	--A room is considered not explored if:
	local missedRooms = Class.make(J.HashSet)

	--There are levelgen heaps which are undiscovered, in an openable container, or which contain keys
	for _, h in self.heaps:valueList() do
		if h.autoExplored then
			continue
		end

		--we ignore crystal chests too as not all are openable
		if
			not h.seen
			or (h.type ~= Heap.Type.HEAP and h.type ~= Heap.Type.FOR_SALE and h.type ~= Heap.Type.CRYSTAL_CHEST)
		then
			missedRooms:add(self:room(h.pos))
		else
			for _, i in h.items do
				if Class.isA(i, J.Key) then
					missedRooms:add(self:room(h.pos))
					break
				end
			end
		end
	end

	--There is magical fire (blocks items) or sacrificial fire (contains items) in it
	for _, b in self.blobs:values() do
		if b.volume > 0 then
			if Class.isA(b, J.MagicalFireRoom.EternalFire) then
				missedRooms:add(self:room(J.MagicalFireRoom))
			elseif Class.isA(b, J.SacrificialFire) then
				missedRooms:add(self:room(J.SacrificeRoom))
			end
		end
	end

	--There are undefeated statues or mimics in it
	for _, m in self.mobs:toArray() do
		if m.alignment ~= J.Char.Alignment.ALLY then
			if Class.isA(m, J.Statue) and m.levelGenStatue then
				missedRooms:add(self:room(J.StatueRoom)) --use room the statue came from
			elseif Class.isA(m, J.Mimic) then
				missedRooms:add(self:room(m.pos))
			end
		end
	end

	--it contains a barricade, locked door (player locked doors are fine though), or hidden door
	for i = 0, self._length - 1 do
		if
			self.map[i] == Terrain.BARRICADE
			or self.map[i] == Terrain.LOCKED_DOOR
			or self.map[i] == Terrain.SECRET_DOOR
		then
			--we use adjacent cells to find the room this is connected to
			-- we ignore connection rooms and prefer rooms already missed
			-- note that if the tile borders two non-connection rooms, it only counts one
			local candidate = nil
			for _, j in J.PathFinder.NEIGHBOURS4 do
				if self:room(i + j) ~= nil then
					if candidate == nil or not missedRooms:contains(candidate) then
						candidate = self:room(i + j)
					end
				end
			end
			if candidate ~= nil then
				missedRooms:add(candidate)
			end
		end
	end

	--There are unused crystal keys for this room (only one crystal key room can be on each floor)
	-- we ignore regular and golden keys as earlier checks would have already caught them
	local Notes = J.Notes
	for _, rec in Notes.getRecords(Notes.KeyRecord) do
		if rec:depth() == depth and rec:type() == J.CrystalKey then
			for _, r in self:rooms() do
				if J.SpecialRoom.CRYSTAL_KEY_SPECIALS:contains(Class.of(r)) then
					missedRooms:add(r)
				end
			end
		end
	end

	--Note that it is NOT required for the player to see every tile or discover every trap.

	--score is reduced by 50%/30%/20% for each room missed
	-- at 3 rooms missed this gives a score of 0 for the floor.
	--Yes this is a bit harsh, but it's to preserve balance from older versions
	-- where a single missed room gave a score of 0.
	local n = missedRooms:size()
	if n == 0 then
		return 1
	elseif n == 1 then
		return 0.5
	elseif n == 2 then
		return f32(0.2)
	else
		return 0
	end
end

function RegularLevel:storeInBundle(bundle: any)
	Level.storeInBundle(self, bundle)
	bundle:put("rooms", self._rooms)
end

function RegularLevel:restoreFromBundle(bundle: any)
	Level.restoreFromBundle(self, bundle)

	self._rooms = Class.make(J.ArrayList, bundle:getCollection("rooms"))
	for _, r in self._rooms do
		r:onLevelLoad(self)
		if r:isEntrance() then
			self.roomEntrance = r
		elseif r:isExit() then
			self.roomExit = r
		end
	end
end

return RegularLevel
