-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/VaultLevel.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- The whole class, with its nested VaultFlameTrap. The anonymous CityPainter of painter() is a
-- CityPainter with hiddenDoorChance set on it. The bare `java.util.Collections.shuffle` calls of
-- setupConsumables are J.Collections.shuffle (Collections' own static generator, docs/PORTING.md
-- section 4); watabou's Random.shuffle(array) and Random.shuffle(list) are Random.shuffle and
-- Random.shuffleList. equipmentLoot is a JArray of JArrays (Item[][]); generatedClasses a HashSet
-- of classes, only asked whether it holds one. The private field mobsToSpawn, which hides Level's,
-- is `mobsToSpawn_` (as FogOfWar's `visible_`, docs/PORTING.md section 9).
--
-- Checked against the original's vault, built for several seeds by tools/oracle/levelgen, by
-- tests/spec/levelgen.spec.luau (the --vault fixtures).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local f32 = J.Jm.f32

local CityLevel = J.CityLevel
local VaultLevel = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.VaultLevel", CityLevel)

function VaultLevel:init()
	CityLevel.init(self)

	--only occurs in levelgen, no need to bundle these
	-- use arrays here as we want to be able to track and access indices
	-- this lets us guarantee an even distribution of loot
	-- more specifically, every 6 items generated from T2/3 and T0/1 are guaranteed to be:
	-- 2x melee weapon, 1x armor, 1x thrown weapon, 1x wand, 1x ring
	self.equipmentLoot = JArray.new(4, nil)
	self.higherTierIdx = 0
	self.lowerTierIdx = 0

	--cannot generate two of the same equipment item (except armor)
	-- note that this does currently result in infinite loops if too many items are generated
	-- currently we're designing around a theoretical max of about 12 genereated from each tier, which is almost 2x the actual max
	self.generatedClasses = Class.make(J.HashSet)

	--only occurs in levelgen, no need to bundle these
	self.consumableLoot = Class.make(J.ArrayList)

	self.mobsToSpawn_ = Class.make(J.ArrayList)
end

function VaultLevel.__clinit()
	VaultLevel.T3SolveItems = JArray.of(J.StoneOfBlink, J.PotionOfInvisibility)

	VaultLevel.T2SolveItems = JArray.of(J.StoneOfBlink, J.PotionOfInvisibility)

	VaultLevel.T1Mobs = JArray.of(J.VaultSkeleton, J.VaultDM100)

	VaultLevel.T2Mobs = JArray.of(
		J.VaultShaman,
		J.VaultDM200,
		J.VaultGhoul --only if solo
	)

	VaultLevel.T3Mobs = JArray.of(
		--vault ghoul if more than one
		J.VaultElemental,
		J.VaultGolem
	)
end

function VaultLevel:playLevelMusic()
	J.Music.INSTANCE:play(J.Assets.Music.CITY_TENSE, true)
end

function VaultLevel:build(): boolean
	local Generator = J.Generator
	self.itemsToSpawn:clear()

	for _ = 0, 3 do
		self:addItemToSpawn(self:createEquipment(0))
	end
	self:addItemToSpawn(Class.make(J.Dart))
	for _ = 0, 4 do
		self:addItemToSpawn(self:createConsumabe(0))
	end
	self:addItemToSpawn(Generator.randomUsingDefaults(Generator.Category.FOOD))
	self:addItemToSpawn(Generator.randomUsingDefaults(Generator.Category.FOOD))
	self:addItemToSpawn(Generator.randomUsingDefaults(Generator.Category.FOOD))

	return CityLevel.build(self)
end

function VaultLevel:initRooms(): any
	local VaultRoom, VaultTreasureRoom = J.VaultRoom, J.VaultTreasureRoom
	local initRooms = Class.make(J.ArrayList)

	self.roomEntrance = Class.make(J.VaultEntranceRoom)
	initRooms:add(self.roomEntrance)
	VaultRoom.setupChances()

	local i = 0
	while i < 9 do
		local r = VaultRoom.createRoom()
		i += r:sizeFactor()
		initRooms:add(r)
	end
	initRooms:add(Class.make(J.VaultTokensRoom))
	initRooms:add(Class.make(J.VaultSimpleEnemyTreasureRoom))

	VaultTreasureRoom.generateRoomList()
	for _ = 0, 6 do
		initRooms:add(VaultTreasureRoom.nextRoom())
	end

	initRooms:add(Class.make(J.VaultFinalRoom))
	return initRooms
end

function VaultLevel:levelExplorePercent(_depth: number): number
	-- Each 1% of tiles seen = 1.25% explored. 80% seen = 100% explored
	local seen, total = 0, 0
	for i = 0, self._length - 1 do
		if self.discoverable[i] then
			total += 1
		end
		if self.visited[i] then
			seen += 1
		end
	end
	return math.min(1, f32(f32(seen * f32(1.25)) / total))
end

function VaultLevel:builder(): any
	return Class.make(J.GridBuilder)
end

function VaultLevel:painter(): any
	local painter = Class.make(J.CityPainter)
	painter.hiddenDoorChance = function(_self: any, _l: any): number
		return 0 --no hidden doors in the vault
	end
	return painter
		:setWater(f32(0.15), 12) --water is less common and more clustered (a few leaks with lack of maintenance)
		:setGrass(f32(0.30), 3) --grass is a little more common (overgrowth over time)
		:setTraps(self:nTraps(), self:trapClasses(), self:trapChances())
end

function VaultLevel:nTraps(): number
	return 0
end

function VaultLevel:activateTransition(_hero: any, _transition: any): boolean
	--walking onto transitions does nothing, need to use crystal
	return false
end

function VaultLevel:setupEquipment()
	for i = 0, self.equipmentLoot.length - 1 do
		local empty = true
		if self.equipmentLoot[i] ~= nil then
			for j = 0, self.equipmentLoot[i].length - 1 do
				if self.equipmentLoot[i][j] ~= nil then
					empty = false
				end
			end
		end
		if empty then
			self:setupEquipmentAtTier(i)
		end
	end
end

-- the weapon of a tier's category, drawn until its class is new (or always, when allowDupes says)
local function drawUntilNew(self: any, category: any, allowDupes: boolean): any
	local Generator = J.Generator
	local loot
	repeat
		loot = Generator.randomUsingDefaults(category)
	until allowDupes or not self.generatedClasses:contains(Class.of(loot))
	return loot
end

-- level and enchantment of a weapon, as each block of setupEquipmentAtTier does
local function enchantOrNot(loot: any, lootTier: number)
	if J.Random.Int(3) >= lootTier then
		loot:enchant(nil)
	else
		loot:enchant()
	end
end

function VaultLevel:setupEquipmentAtTier(lootTier: number)
	local Generator, Random = J.Generator, J.Random
	local Category = Generator.Category

	local lootList = Class.make(J.ArrayList)

	local loot
	--first weapon (lower tier, more upgrades)
	--T2 weapon duplicates allowed, because so many can be generated
	if lootTier == 2 then
		loot = drawUntilNew(self, Category.WEP_T3, false)
	elseif lootTier == 3 then
		loot = drawUntilNew(self, Category.WEP_T4, false)
	else
		loot = drawUntilNew(self, Category.WEP_T2, true)
	end
	self.generatedClasses:add(Class.of(loot))
	if lootTier == 0 then --always +0 at T0
		loot:level(lootTier)
	else
		loot:level(lootTier + 1)
	end
	enchantOrNot(loot, lootTier)
	lootList:add(loot)

	--second weapon (higher tier, fewer upgrades)
	--T2 weapon duplicates allowed, because so many can be generated
	if lootTier == 1 then
		loot = drawUntilNew(self, Category.WEP_T3, false)
	elseif lootTier == 2 then
		loot = drawUntilNew(self, Category.WEP_T4, false)
	elseif lootTier == 3 then
		loot = drawUntilNew(self, Category.WEP_T5, false)
	else
		loot = drawUntilNew(self, Category.WEP_T2, true)
	end
	self.generatedClasses:add(Class.of(loot))
	loot:level(lootTier)
	enchantOrNot(loot, lootTier)
	lootList:add(loot)

	--missile weapon (same level/tiering as 2nd weapon)
	if lootTier == 1 then
		loot = drawUntilNew(self, Category.MIS_T3, false)
	elseif lootTier == 2 then
		loot = drawUntilNew(self, Category.MIS_T4, false)
	elseif lootTier == 3 then
		loot = drawUntilNew(self, Category.MIS_T5, false)
	else
		loot = drawUntilNew(self, Category.MIS_T2, false)
	end
	self.generatedClasses:add(Class.of(loot))
	loot:level(lootTier)
	enchantOrNot(loot, lootTier)
	lootList:add(loot)

	--armor (same level/tiering as 2nd weapon)
	if lootTier == 1 then
		loot = Class.make(J.MailArmor)
	elseif lootTier == 2 then
		loot = Class.make(J.ScaleArmor)
	elseif lootTier == 3 then
		loot = Class.make(J.PlateArmor)
	else
		loot = Class.make(J.LeatherArmor)
	end
	--skip duplicate check, only 1 armor per tier atm anyway
	self.generatedClasses:add(Class.of(loot))
	loot:level(lootTier)
	if Random.Int(3) >= lootTier then
		loot:inscribe(nil)
	else
		loot:inscribe()
	end
	lootList:add(loot)

	--wand (some wands are banned)
	repeat
		loot = Generator.randomUsingDefaults(Category.WAND)
	until not (
			self.generatedClasses:contains(Class.of(loot))
			or Class.isA(loot, J.WandOfRegrowth)
			or Class.isA(loot, J.WandOfTransfusion)
			or Class.isA(loot, J.WandOfCorruption)
		)
	self.generatedClasses:add(Class.of(loot))
	loot:level(lootTier)
	loot.curCharges = loot.maxCharges
	lootList:add(loot)

	--ring (some rings are banned)
	repeat
		loot = Generator.randomUsingDefaults(Category.RING)
	until not (
			self.generatedClasses:contains(Class.of(loot))
			or Class.isA(loot, J.RingOfWealth)
			or Class.isA(loot, J.RingOfMight)
			or Class.isA(loot, J.RingOfForce)
		)
	self.generatedClasses:add(Class.of(loot))
	loot:level(lootTier)
	lootList:add(loot)

	self.equipmentLoot[lootTier] = lootList:toArray()
end

function VaultLevel:createEquipment(lootTier: number): any
	--ensure we don't have any empty loot lists
	self:setupEquipment()

	local idx
	if lootTier >= 2 then
		idx = self.higherTierIdx
		if idx >= self.equipmentLoot[lootTier].length then
			idx = 0
			self.higherTierIdx = 0
		else
			self.higherTierIdx += 1
		end
	else
		idx = self.lowerTierIdx
		if idx >= self.equipmentLoot[lootTier].length then
			idx = 0
			self.lowerTierIdx = 0
		else
			self.lowerTierIdx += 1
		end
	end

	while self.equipmentLoot[lootTier][idx] == nil do
		idx += 1
		if idx >= self.equipmentLoot[lootTier].length then
			idx = 0
		end
	end

	local loot = self.equipmentLoot[lootTier][idx]
	self.equipmentLoot[lootTier][idx] = nil

	loot.cursed = false
	if Class.isA(loot, J.Ring) then
		--rings in the vault get 20% of ID for each defeated enemy. See Mob.destroy()
		loot.cursedKnown = true
		loot.levelKnown = true
	else
		loot:identify(false)
	end

	return loot
end

-- Reflection.newInstance(Random.oneOf(classes...))
local function oneOfNew(...: any): any
	return J.Reflection.newInstance(J.Random.oneOf(...))
end

-- private
function VaultLevel:setupConsumables()
	local Collections = J.Collections
	local consumableLoot = self.consumableLoot
	if consumableLoot:isEmpty() then
		consumableLoot:add(Class.make(J.ArrayList))
		consumableLoot:add(Class.make(J.ArrayList))
		consumableLoot:add(Class.make(J.ArrayList))
		consumableLoot:add(Class.make(J.ArrayList))
	end

	--T0, floor loot
	if consumableLoot:get(0):isEmpty() then
		consumableLoot:get(0):addAll(
			J.Arrays.asList(
				oneOfNew(J.PotionOfFrost, J.PotionOfLevitation),
				oneOfNew(J.Mageroyal.Seed, J.Icecap.Seed, J.Stormvine.Seed),
				oneOfNew(J.ScrollOfMirrorImage, J.ScrollOfTeleportation),
				oneOfNew(J.StoneOfFlock, J.StoneOfShock, J.StoneOfFear)
			)
		)
		Collections.shuffle(consumableLoot:get(0))
		--first item in each tier is always a potion of healing (except T3, which has one randomly)
		consumableLoot:get(0):add(0, Class.make(J.PotionOfHealing))
	end

	--T1
	if consumableLoot:get(1):isEmpty() then
		consumableLoot:get(1):addAll(
			J.Arrays.asList(
				oneOfNew(J.PotionOfToxicGas, J.PotionOfParalyticGas),
				oneOfNew(J.Firebloom.Seed, J.Sorrowmoss.Seed, J.Blindweed.Seed),
				oneOfNew(J.ScrollOfRecharging, J.ScrollOfTerror),
				oneOfNew(J.StoneOfDeepSleep, J.StoneOfClairvoyance, J.StoneOfAggression)
			)
		)
		Collections.shuffle(consumableLoot:get(1))
		consumableLoot:get(1):add(0, Class.make(J.PotionOfHealing))
	end

	--T2
	if consumableLoot:get(2):isEmpty() then
		consumableLoot:get(2):addAll(
			J.Arrays.asList(
				oneOfNew(J.PotionOfMindVision, J.PotionOfLiquidFlame),
				oneOfNew(J.Swiftthistle.Seed, J.Sungrass.Seed),
				oneOfNew(J.ScrollOfLullaby, J.ScrollOfMagicMapping),
				oneOfNew(J.StoneOfBlast, J.StoneOfBlink)
			)
		)
		Collections.shuffle(consumableLoot:get(2))
		consumableLoot:get(2):add(0, Class.make(J.PotionOfHealing))
	end

	--T3
	if consumableLoot:get(3):isEmpty() then
		consumableLoot:get(3):addAll(
			J.Arrays.asList(
				oneOfNew(J.PotionOfExperience, J.PotionOfInvisibility),
				oneOfNew(J.Earthroot.Seed, J.Starflower.Seed),
				oneOfNew(J.ScrollOfRetribution, J.ScrollOfTransmutation),
				oneOfNew(J.StoneOfEnchantment, J.StoneOfAugmentation),
				Class.make(J.PotionOfHealing)
			)
		)
		Collections.shuffle(consumableLoot:get(3))
	end
end

function VaultLevel:createConsumabe(tier: number): any
	if self.consumableLoot:isEmpty() or self.consumableLoot:get(tier):isEmpty() then
		self:setupConsumables()
	end
	local result = self.consumableLoot:get(tier):removeAt(0)
	return result
end

-- findT3SolveItem and findT2SolveItem: the static array is shuffled in place, as the original's
local function findSolveItem(self: any, items: any): any
	J.Random.shuffle(items)
	local result = nil
	for _, itemCls in items do
		result = self:findPrizeItem(itemCls)
		if result ~= nil then
			return result
		end
	end
	return nil
end

function VaultLevel:findT3SolveItem(): any
	return findSolveItem(self, VaultLevel.T3SolveItems)
end

function VaultLevel:findT2SolveItem(): any
	local result = findSolveItem(self, VaultLevel.T2SolveItems)
	if result ~= nil then
		return result
	end
	--if we can't find a T2 solve, try to place a T3 solve instead (instead of having it be floor loot)
	return self:findT3SolveItem()
end

function VaultLevel:createMob(): any
	local Random = J.Random
	local Collections = J.Collections
	local mobsToSpawn = self.mobsToSpawn_
	if mobsToSpawn:isEmpty() then
		--rotation is 3 mobs at each tier
		Collections.addAll(mobsToSpawn, table.unpack(JArray.toList(VaultLevel.T1Mobs)))
		mobsToSpawn:add(Random.oneOf(table.unpack(JArray.toList(VaultLevel.T1Mobs))))
		Collections.addAll(mobsToSpawn, table.unpack(JArray.toList(VaultLevel.T2Mobs)))
		Collections.addAll(mobsToSpawn, table.unpack(JArray.toList(VaultLevel.T3Mobs)))
		mobsToSpawn:add(Random.oneOf(table.unpack(JArray.toList(VaultLevel.T3Mobs))))
		Random.shuffleList(mobsToSpawn)
	end
	local cls = mobsToSpawn:removeAt(0)
	if cls == J.VaultElemental then
		cls = J.VaultElemental.random()
	end
	return J.Reflection.newInstance(cls)
end

function VaultLevel:rollForChampion(_m: any)
	--no champions on this level
end

--important to try and preserve mobs that can't spawn in a certain place (e.g. corridors)
function VaultLevel:returnMob(cls: any)
	self.mobsToSpawn_:add(0, cls)
end

function VaultLevel:createMobs()
	--mob creation handled by individual rooms
end

function VaultLevel:occupyCell(ch: any)
	local Dungeon = J.Dungeon
	local Quest = J.Imp.Quest
	CityLevel.occupyCell(self, ch)
	--extra check to ensure vault is left if quest is completed
	if ch == Dungeon.hero and (Quest.isCompleted() and not Quest.isOld()) then
		local LevelTransition, InterlevelScene = J.LevelTransition, J.InterlevelScene
		J.Level.beforeTransition()
		InterlevelScene.curTransition = Class.make(
			LevelTransition,
			Dungeon.level,
			Dungeon.hero.pos,
			LevelTransition.Type.BRANCH_ENTRANCE,
			Dungeon.depth,
			0,
			LevelTransition.Type.BRANCH_EXIT
		)
		InterlevelScene.mode = InterlevelScene.Mode.ASCEND
		J.Game.switchScene(InterlevelScene)
	elseif ch == Dungeon.hero then
		local r = self:room(ch.pos)
		if Class.isA(r, J.VaultFinalRoom) then
			r:processHeroStep(ch)
		end
	end
end

function VaultLevel:addRespawner(): any
	return nil
end

-- the copypasta of createItems: a heap at cell, with tall grass under it trampled
local function dropHeap(self: any, item: any, cell: number)
	local Terrain = J.Terrain
	self:drop(item, cell).type = J.Heap.Type.HEAP
	if self.map[cell] == Terrain.HIGH_GRASS or self.map[cell] == Terrain.FURROWED_GRASS then
		self.map[cell] = Terrain.GRASS
		self.losBlocking[cell] = false
	end
end

function VaultLevel:createItems()
	local Random = J.Random
	--copypasta from super.createItems
	for _, item in self.itemsToSpawn do
		local cell = self:randomDropCell()
		dropHeap(self, item, cell)
	end

	--also generate 2 torches if into darkness is enabled. Separate seed to avoid affecting other parts of levelgen
	if J.Dungeon.isChallenged(J.Challenges.DARKNESS) then
		Random.pushGenerator(Random.Long())
		for _ = 0, 1 do
			local cell = self:randomDropCell()
			dropHeap(self, Class.make(J.Torch), cell)
		end
		Random.popGenerator()
	end

	--generate one extra healing potion that is (almost)guaranteed to be in a room adjacent to the entrance
	local tries = 1000
	local cell
	local r
	repeat
		cell = self:randomDropCell()
		r = self:room(cell)
		tries -= 1
	until not (not r.connected:containsKey(self.roomEntrance) and tries > 0)
	dropHeap(self, Class.make(J.PotionOfHealing), cell)
end

function VaultLevel:seal()
	if not self.locked then
		self.locked = true
		--don't apply locked floor buff here
		-- no need to restrict regen and the player IS able to leave
	end
end

function VaultLevel:unseal()
	CityLevel.unseal(self)
	for _, r in self.rooms do
		if Class.isA(r, J.VaultFinalRoom) then
			r:unlock()
		end
	end
	J.Game.runOnRenderThread(function()
		local Music = J.Music
		Music.INSTANCE:fadeOut(5, function()
			Music.INSTANCE:end_()
		end)
	end)
end

-- ---------- VaultLevel.VaultFlameTrap (public static, a Trap) ----------

local Trap = J.Trap
local VaultFlameTrap = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.VaultLevel$VaultFlameTrap", Trap)
VaultLevel.VaultFlameTrap = VaultFlameTrap

function VaultFlameTrap:init()
	Trap.init(self)
	self.color = Trap.BLACK
	self.shape = Trap.DOTS

	self.canBeHidden = false
	self.active = false
end

function VaultFlameTrap:activate()
	--does nothing, this trap is just decoration and is always deactivated
end

function VaultFlameTrap:desc(): string
	return J.Messages.get(self, "desc")
end

function VaultFlameTrap.setupTrap(level: any, cell: number, initialCD: number, afterTriggerCD: number, triggers: number)
	local traps = J.Blob.seed(0, 0, J.VaultFlameTraps, level)
	traps.curCooldowns[cell] = initialCD
	traps.afterTriggerCooldowns[cell] = afterTriggerCD
	traps.triggersAfterCooldown[cell] = triggers
	level:setTrap(Class.make(VaultFlameTrap):reveal(), cell)
	J.Painter.set(level, cell, J.Terrain.INACTIVE_TRAP)
end

return VaultLevel
