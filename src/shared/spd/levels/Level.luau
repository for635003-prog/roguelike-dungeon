-- Pixel Dungeon
-- Copyright (C) 2012-2015 Oleg Dolya
--
-- Shattered Pixel Dungeon
-- Copyright (C) 2014-2026 Evan Debenham
--
-- Roguelike Dungeon: ported to Luau for Roblox from
-- core/src/main/java/com/shatteredpixel/shatteredpixeldungeon/levels/Level.java (v4.0.3).
-- GPL-3.0-or-later: see LICENSE.
--
-- Java's fields `width`, `height`, `length`, `entrance` and `exit` share their names with
-- methods, so the fields are `_width`, `_height`, `_length`, `_entrance` and `_exit`; the methods
-- keep their names (docs/PORTING.md section 3). Overloads that are one function here: the static
-- set(cell, terrain) and set(cell, terrain, level) (no level: Dungeon.level, as the two-argument
-- one), getTransition(Type) and getTransition(int cell) (told apart by a number), the public
-- pressCell(cell) and the private pressCell(cell, hard) (hard defaults to true, as the public one
-- passes), findPrizeItem() and findPrizeItem(Class).
--
-- The map, visited, mapped, discoverable, heroFOV and every flag array are JArrays of the cell
-- count. The private statics heroMindFov and modifiableBlocking are locals of this module.
-- Random.pushGenerator takes a long as halves; Dungeon.seedCurDepth's long is passed as it comes
-- (a number, halves or a Long box: pushSeed below).
--
-- Checked against the compiled original by tests/spec/level_core.spec.luau
-- (tools/oracle/LevelCoreOracle.java).

local J = require(script.Parent.Parent.Parent.J)
local Class = J.Class
local JArray = J.JArray
local Jm = J.Jm

local f32 = Jm.f32
local band = bit32.band

local Level = Class.new("com.shatteredpixel.shatteredpixeldungeon.levels.Level")
Class.implements(Level, J.Bundlable)

Level.Feeling = J.JEnum.new("com.shatteredpixel.shatteredpixeldungeon.levels.Level$Feeling", {
	"NONE",
	"CHASM",
	"WATER",
	"GRASS",
	"DARK",
	"LARGE",
	"TRAPS",
	"SECRETS",
})
local Feeling = Level.Feeling

function Feeling:title(): string
	return J.Messages.get(self, self:name() .. "_title")
end

function Feeling:desc(): string
	return J.Messages.get(self, self:name() .. "_desc")
end

-- ---------- classes this module reaches ----------

local GameScene = J.GameScene

-- Random.pushGenerator(long) with the long as Dungeon gives it: a number, halves or a Long box
local function pushSeed(seed: any, lo: number?)
	local Random = J.Random
	if lo ~= nil then
		Random.pushGenerator(seed, lo)
	elseif type(seed) == "table" then
		Random.pushGenerator(J.Long.unbox(seed))
	else
		Random.pushGenerator(seed)
	end
end

-- ---------- fields ----------

Level.TIME_TO_RESPAWN = 50

local VERSION = "version"
local WIDTH = "width"
local HEIGHT = "height"
local MAP = "map"
local VISITED = "visited"
local MAPPED = "mapped"
local TRANSITIONS = "transitions"
local LOCKED = "locked"
local HEAPS = "heaps"
local PLANTS = "plants"
local TRAPS = "traps"
local CUSTOM_TILES = "customTiles"
local CUSTOM_TERRAIN = "customTerrain"
local CUSTOM_WALLS = "customWalls"
local MOBS = "mobs"
local BLOBS = "blobs"
local FEELING = "feeling"

function Level:init()
	self._width = 0
	self._height = 0
	self._length = 0

	self.version = 0

	self.map = nil :: any
	self.visited = nil :: any
	self.mapped = nil :: any
	self.discoverable = nil :: any

	self.viewDistance = if J.Dungeon.isChallenged(J.Challenges.DARKNESS) then 2 else 8

	self.heroFOV = nil :: any

	self.passable = nil :: any
	self.losBlocking = nil :: any
	self.flamable = nil :: any
	self.secret = nil :: any
	self.solid = nil :: any
	self.avoid = nil :: any
	self.water = nil :: any
	self.pit = nil :: any

	self.openSpace = nil :: any

	self.feeling = Feeling.NONE

	self._entrance = 0
	self._exit = 0

	self.transitions = nil :: any

	--when a boss level has become locked.
	self.locked = false

	self.mobs = nil :: any
	self.heaps = nil :: any
	self.blobs = nil :: any
	self.plants = nil :: any
	self.traps = nil :: any
	self.customTiles = nil :: any
	self.customTerrain = nil :: any
	self.customWalls = nil :: any

	self.itemsToSpawn = Class.make(J.ArrayList)

	self.visuals = nil :: any
	self.wallVisuals = nil :: any

	self.color1 = 0x004400
	self.color2 = 0x88CC44

	self.mobsToSpawn = Class.make(J.ArrayList)

	self.respawner = nil :: any
end

function Level:create()
	local Dungeon = J.Dungeon
	local Random = J.Random
	local Generator = J.Generator

	J.TargetedCell.cells:clear()
	pushSeed(Dungeon.seedCurDepth())

	--TODO maybe just make this part of RegularLevel?
	if not Dungeon.bossLevel() and Dungeon.branch == 0 then
		self:addItemToSpawn(Generator.random(Generator.Category.FOOD))

		local LimitedDrops = Dungeon.LimitedDrops
		if Dungeon.posNeeded() then
			LimitedDrops.STRENGTH_POTIONS.count += 1
			self:addItemToSpawn(Class.make(J.PotionOfStrength))
		end
		if Dungeon.souNeeded() then
			LimitedDrops.UPGRADE_SCROLLS.count += 1
			--every 2nd scroll of upgrade is removed with forbidden runes challenge on
			--TODO while this does significantly reduce this challenge's levelgen impact, it doesn't quite remove it
			--for 0 levelgen impact, we need to do something like give the player all SOU, but nerf them
			--or give a random scroll (from a separate RNG) instead of every 2nd SOU
			if
				not Dungeon.isChallenged(J.Challenges.NO_SCROLLS)
				or math.fmod(LimitedDrops.UPGRADE_SCROLLS.count, 2) ~= 0
			then
				self:addItemToSpawn(Class.make(J.ScrollOfUpgrade))
			end
		end
		if Dungeon.asNeeded() then
			LimitedDrops.ARCANE_STYLI.count += 1
			self:addItemToSpawn(Class.make(J.Stylus))
		end
		if Dungeon.enchStoneNeeded() then
			LimitedDrops.ENCH_STONE:drop()
			self:addItemToSpawn(Class.make(J.StoneOfEnchantment))
		end
		if Dungeon.intStoneNeeded() then
			LimitedDrops.INT_STONE:drop()
			self:addItemToSpawn(Class.make(J.StoneOfIntuition))
		end
		if Dungeon.trinketCataNeeded() then
			LimitedDrops.TRINKET_CATA:drop()
			self:addItemToSpawn(Class.make(J.TrinketCatalyst))
		end

		if Dungeon.depth > 1 then
			--50% chance of getting a level feeling
			--~7.15% chance for each feeling
			local roll = Random.Int(14)
			if roll == 0 then
				self.feeling = Feeling.CHASM
			elseif roll == 1 then
				self.feeling = Feeling.WATER
			elseif roll == 2 then
				self.feeling = Feeling.GRASS
			elseif roll == 3 then
				self.feeling = Feeling.DARK
				self.viewDistance = Jm.round(f32(5 * self.viewDistance / 8))
			elseif roll == 4 then
				self.feeling = Feeling.LARGE
				self:addItemToSpawn(Generator.random(Generator.Category.FOOD))
			elseif roll == 5 then
				self.feeling = Feeling.TRAPS
			elseif roll == 6 then
				self.feeling = Feeling.SECRETS
			else
				--if-else statements are fine here as only one chance can be above 0 at a time
				-- we pre-generate the floats to ensure Random is called consistently
				local mossyChance = Random.Float()
				local trapMechChance = Random.Float()
				if mossyChance < J.MossyClump.overrideNormalLevelChance() then
					self.feeling = J.MossyClump.getNextFeeling()
				elseif trapMechChance < J.TrapMechanism.overrideNormalLevelChance() then
					self.feeling = J.TrapMechanism.getNextFeeling()
				else
					self.feeling = Feeling.NONE
				end
			end
		end
	end

	repeat
		self._width, self._height, self._length = 0, 0, 0

		self.transitions = Class.make(J.ArrayList)

		self.mobs = Class.make(J.HashSet)
		self.heaps = Class.make(J.SparseArray)
		self.blobs = Class.make(J.HashMap)
		self.plants = Class.make(J.SparseArray)
		self.traps = Class.make(J.SparseArray)
		self.customTiles = Class.make(J.ArrayList)
		self.customTerrain = Class.make(J.ArrayList)
		self.customWalls = Class.make(J.ArrayList)
	until self:build()

	self:buildFlagMaps()
	self:cleanWalls()

	self:createMobs()
	self:createItems()

	Random.popGenerator()
end

function Level:setSize(w: number, h: number)
	self._width = w
	self._height = h
	self._length = w * h

	local length = self._length

	self.map = JArray.new(length, if self.feeling == Feeling.CHASM then J.Terrain.CHASM else J.Terrain.WALL)

	self.visited = JArray.new(length, false)
	self.mapped = JArray.new(length, false)

	self.heroFOV = JArray.new(length, false)

	self.passable = JArray.new(length, false)
	self.losBlocking = JArray.new(length, false)
	self.flamable = JArray.new(length, false)
	self.secret = JArray.new(length, false)
	self.solid = JArray.new(length, false)
	self.avoid = JArray.new(length, false)
	self.water = JArray.new(length, false)
	self.pit = JArray.new(length, false)

	self.openSpace = JArray.new(length, false)

	J.PathFinder.setMapSize(w, h)
end

function Level:reset()
	for _, mob in self.mobs:toArray() do
		if not mob:reset() then
			self.mobs:remove(mob)
		end
	end
	self:createMobs()
end

function Level:playLevelMusic()
	--do nothing by default
end

function Level:restoreFromBundle(bundle: any)
	self.version = bundle:getInt(VERSION)

	--saves from before v3.1.1 are not supported
	if self.version < J.ShatteredPixelDungeon.v3_1_1 then
		Jm.throw("RuntimeException", "old save")
	end

	self:setSize(bundle:getInt(WIDTH), bundle:getInt(HEIGHT))

	self.mobs = Class.make(J.HashSet)
	self.heaps = Class.make(J.SparseArray)
	self.blobs = Class.make(J.HashMap)
	self.plants = Class.make(J.SparseArray)
	self.traps = Class.make(J.SparseArray)
	self.customTiles = Class.make(J.ArrayList)
	self.customTerrain = Class.make(J.ArrayList)
	self.customWalls = Class.make(J.ArrayList)

	self.map = bundle:getIntArray(MAP)

	self.visited = bundle:getBooleanArray(VISITED)
	self.mapped = bundle:getBooleanArray(MAPPED)

	self.transitions = Class.make(J.ArrayList)
	for _, b in bundle:getCollection(TRANSITIONS) do
		self.transitions:add(b)
	end

	self.locked = bundle:getBoolean(LOCKED)

	local collection = bundle:getCollection(HEAPS)
	for _, heap in collection do
		if not heap:isEmpty() then
			self.heaps:put(heap.pos, heap)
		end
	end

	collection = bundle:getCollection(PLANTS)
	for _, plant in collection do
		self.plants:put(plant.pos, plant)
	end

	collection = bundle:getCollection(TRAPS)
	for _, trap in collection do
		self.traps:put(trap.pos, trap)
	end

	collection = bundle:getCollection(CUSTOM_TILES)
	for _, vis in collection do
		self.customTiles:add(vis)
	end

	collection = bundle:getCollection(CUSTOM_TERRAIN)
	for _, vis in collection do
		self.customTerrain:add(vis)
	end

	collection = bundle:getCollection(CUSTOM_WALLS)
	for _, vis in collection do
		self.customWalls:add(vis)
	end

	collection = bundle:getCollection(MOBS)
	for _, mob in collection do
		if mob ~= nil then
			self.mobs:add(mob)
		end
	end

	collection = bundle:getCollection(BLOBS)
	for _, blob in collection do
		self.blobs:put(Class.of(blob), blob)
	end

	self.feeling = bundle:getEnum(FEELING, Feeling)
	if self.feeling == Feeling.DARK then
		self.viewDistance = Jm.round(f32(5 * self.viewDistance / 8))
	end

	if bundle:contains("mobs_to_spawn") then
		for _, mob in bundle:getClassArray("mobs_to_spawn") do
			if mob ~= nil then
				self.mobsToSpawn:add(mob)
			end
		end
	end

	if bundle:contains("respawner") then
		self.respawner = bundle:get("respawner")
	end

	J.TargetedCell.cells:clear()
	if bundle:contains("targeted_cells") then
		collection = bundle:getCollection("targeted_cells")
		for _, cell in collection do
			if cell ~= nil then
				J.TargetedCell.cells:put(cell.pos, cell)
			end
		end
	end

	self:buildFlagMaps()
	self:cleanWalls()
end

function Level:storeInBundle(bundle: any)
	bundle:put(VERSION, J.Game.versionCode)
	bundle:put(WIDTH, self._width)
	bundle:put(HEIGHT, self._height)
	bundle:put(MAP, self.map)
	bundle:put(VISITED, self.visited)
	bundle:put(MAPPED, self.mapped)
	bundle:put(TRANSITIONS, self.transitions)
	bundle:put(LOCKED, self.locked)
	bundle:put(HEAPS, self.heaps:valueList())
	bundle:put(PLANTS, self.plants:valueList())
	bundle:put(TRAPS, self.traps:valueList())
	bundle:put(CUSTOM_TILES, self.customTiles)
	bundle:put(CUSTOM_TERRAIN, self.customTerrain)
	bundle:put(CUSTOM_WALLS, self.customWalls)
	bundle:put(MOBS, self.mobs)
	bundle:put(BLOBS, self.blobs:values())
	bundle:put(FEELING, self.feeling)
	bundle:put("mobs_to_spawn", self.mobsToSpawn:toArray())
	bundle:put("respawner", self.respawner)
	bundle:put("targeted_cells", J.TargetedCell.cells:valueList())
end

function Level:tunnelTile(): number
	return if self.feeling == Feeling.CHASM then J.Terrain.EMPTY_SP else J.Terrain.EMPTY
end

function Level:width(): number
	return self._width
end

function Level:height(): number
	return self._height
end

function Level:length(): number
	return self._length
end

function Level:tilesTex(): string?
	return nil
end

function Level:waterTex(): string?
	return nil
end

-- abstract protected boolean build();
function Level:build(): boolean
	error("abstract method Level.build called on " .. tostring(Class.of(self)), 2)
end

function Level:createMob(): any
	if self.mobsToSpawn == nil or self.mobsToSpawn:isEmpty() then
		self.mobsToSpawn = J.MobSpawner.getMobRotation(J.Dungeon.depth)
	end

	return Class.instantiate(self.mobsToSpawn:removeAt(0))
end

function Level:rollForChampion(m: any)
	J.ChampionEnemy.rollForChampion(m)
end

-- abstract protected void createMobs();
function Level:createMobs()
	error("abstract method Level.createMobs called on " .. tostring(Class.of(self)), 2)
end

-- abstract protected void createItems();
function Level:createItems()
	error("abstract method Level.createItems called on " .. tostring(Class.of(self)), 2)
end

function Level:entrance(): number
	local l = self:getTransition(nil)
	if l ~= nil then
		return l:cell()
	end
	return 0
end

function Level:exit(): number
	local l = self:getTransition(J.LevelTransition.Type.REGULAR_EXIT)
	if l ~= nil then
		return l:cell()
	end
	return 0
end

-- getTransition(LevelTransition.Type type) and getTransition(int cell)
function Level:getTransition(typ: any): any
	if type(typ) == "number" then
		local cell = typ
		for _, transition in self.transitions do
			if transition:inside(cell) then
				return transition
			end
		end
		return nil
	end

	if self.transitions:isEmpty() then
		return nil
	end
	local Type = J.LevelTransition.Type
	for _, transition in self.transitions do
		--if we don't specify a type, prefer to return any entrance
		if
			typ == nil
			and (
				transition.type == Type.REGULAR_ENTRANCE
				or transition.type == Type.BRANCH_ENTRANCE
				or transition.type == Type.SURFACE
			)
		then
			return transition
		elseif transition.type == typ then
			return transition
		end
	end
	return if typ ~= nil then self:getTransition(nil) else self.transitions:get(0)
end

--returns true if we immediately transition, false otherwise
function Level:activateTransition(_hero: any, transition: any): boolean
	if self.locked then
		return false
	end

	Level.beforeTransition()
	local InterlevelScene = J.InterlevelScene
	local Type = J.LevelTransition.Type
	InterlevelScene.curTransition = transition
	if transition.type == Type.REGULAR_EXIT or transition.type == Type.BRANCH_EXIT then
		InterlevelScene.mode = InterlevelScene.Mode.DESCEND
	else
		InterlevelScene.mode = InterlevelScene.Mode.ASCEND
	end
	J.Game.switchScene(InterlevelScene)
	return true
end

--some buff effects have special logic or are cancelled from the hero before transitioning levels
function Level.beforeTransition()
	local Dungeon = J.Dungeon
	local hero = Dungeon.hero

	--time freeze effects need to resolve their pressed cells before transitioning
	local timeFreeze = hero:buff(J.TimekeepersHourglass.timeFreeze)
	if timeFreeze ~= nil then
		timeFreeze:disarmPresses()
	end
	local timeBubble = hero:buff(J.Swiftthistle.TimeBubble)
	if timeBubble ~= nil then
		timeBubble:disarmPresses()
	end

	--These buffs do not persist between floors
	local foodImmune = hero:buff(J.Talent.WarriorFoodImmunity)
	if foodImmune ~= nil then
		foodImmune:detach()
	end
	local arena = hero:buff(J.ScrollOfChallenge.ChallengeArena)
	if arena ~= nil then
		arena:detach()
	end
	local duel = hero:buff(J.Challenge.DuelParticipant)
	if duel ~= nil then
		duel:detach()
	end
	--awareness also doesn't, honestly it's weird that it's a buff
	local awareness = hero:buff(J.Awareness)
	if awareness ~= nil then
		awareness:detach()
	end

	--stasis doesn't persist between floors if it is holding an immovable ally
	local ally = J.Stasis.getStasisAlly()
	local Char = J.Char
	if Char.hasProp(ally, Char.Property.IMMOVABLE) then
		hero:buff(J.Stasis.StasisBuff):act()
		J.GLog.w(J.Messages.get(J.Stasis.StasisBuff, "left_behind"))
	end

	--spend the hero's partial turns,  so the hero cannot take partial turns between floors
	hero:spendToWhole()
	for _, a in J.Actor.all() do
		--also adjust any other actors that are now ahead of the hero due to this
		if a:cooldown() < hero:cooldown() then
			a:spendToWhole()
		end
	end
end

function Level:seal()
	if not self.locked then
		self.locked = true
		J.Buff.affect(J.Dungeon.hero, J.LockedFloor)
	end
end

function Level:unseal()
	if self.locked then
		self.locked = false
		local hero = J.Dungeon.hero
		if hero:buff(J.LockedFloor) ~= nil then
			hero:buff(J.LockedFloor):detach()
		end
	end
end

function Level:getItemsToPreserveFromSealedResurrect(): any
	local items = Class.make(J.ArrayList)
	for _, h in self.heaps:valueList() do
		if h.type == J.Heap.Type.HEAP then
			for _, i in h.items do
				if Class.isA(i, J.Bomb) then
					i.fuse = nil
				end
				items:add(i)
			end
		end
	end
	for _, m in self.mobs do
		for _, b in m:buffs(J.PinCushion) do
			items:addAll(b:getStuckItems())
		end
	end
	for _, b in J.Dungeon.hero:buffs(J.HeavyBoomerang.CircleBack) do
		if b:activeDepth() == J.Dungeon.depth then
			items:add(b:cancel())
		end
	end
	return items
end

function Level:addVisuals(): any
	if self.visuals == nil or self.visuals.parent == nil then
		self.visuals = Class.make(J.Group)
	else
		self.visuals:clear()
		self.visuals._camera = nil
	end
	-- WindParticle.Wind and FlowParticle.Flow are made once the particles are ported
	local particles = true
	for i = 0, self:length() - 1 do
		if self.pit[i] then
			if particles then
				self.visuals:add(Class.make(J.WindParticle.Wind, i))
			end
			if i >= self:width() and self.water[i - self:width()] then
				if particles then
					self.visuals:add(Class.make(J.FlowParticle.Flow, i - self:width()))
				end
			end
		end
	end
	return self.visuals
end

--for visual effects that should render above wall overhang tiles
function Level:addWallVisuals(): any
	if self.wallVisuals == nil or self.wallVisuals.parent == nil then
		self.wallVisuals = Class.make(J.Group)
	else
		self.wallVisuals:clear()
		self.wallVisuals._camera = nil
	end
	return self.wallVisuals
end

function Level:mobLimit(): number
	return 0
end

function Level:mobCount(): number
	local Char = J.Char
	local count = 0
	for _, mob in J.Dungeon.level.mobs:toArray() do
		if mob.alignment == Char.Alignment.ENEMY and not mob:properties():contains(Char.Property.MINIBOSS) then
			count = f32(count + mob:spawningWeight())
		end
	end
	return Jm.round(count)
end

function Level:findMob(pos: number): any
	for _, mob in self.mobs do
		if mob.pos == pos then
			return mob
		end
	end
	return nil
end

function Level:addRespawner(): any
	if self.respawner == nil then
		self.respawner = Class.make(J.MobSpawner)
		J.Actor.addDelayed(self.respawner, self:respawnCooldown())
	else
		J.Actor.add(self.respawner)
		if self.respawner:cooldown() > self:respawnCooldown() then
			self.respawner:resetCooldown()
		end
	end
	return self.respawner
end

function Level:respawnCooldown(): number
	local Dungeon = J.Dungeon
	local TIME_TO_RESPAWN = Level.TIME_TO_RESPAWN
	local cooldown
	if J.Statistics.amuletObtained then
		if Dungeon.depth == 1 then
			--very fast spawns on floor 1! 0/2/4/6/8/10/12, etc.
			cooldown = f32(Dungeon.level:mobCount() * f32(TIME_TO_RESPAWN / 25))
		else
			--respawn time is 5/5/10/15/20/25/25, etc.
			cooldown = Jm.round(
				J.GameMath.gate(
					f32(TIME_TO_RESPAWN / 10),
					f32(Dungeon.level:mobCount() * f32(TIME_TO_RESPAWN / 10)),
					f32(TIME_TO_RESPAWN / 2)
				)
			)
		end
	elseif Dungeon.level.feeling == Feeling.DARK then
		cooldown = f32(2 * TIME_TO_RESPAWN / 3)
	else
		cooldown = TIME_TO_RESPAWN
	end
	local DimensionalSundial = J.DimensionalSundial
	local multiplier = DimensionalSundial.spawnMultiplierAtCurrentTime()
	return f32(cooldown / multiplier)
end

function Level:spawnMob(disLimit: number): boolean
	local Dungeon = J.Dungeon
	local PathFinder = J.PathFinder
	PathFinder.buildDistanceMap(Dungeon.hero.pos, J.BArray.or_(self.passable, self.avoid, nil))

	local mob = self:createMob()

	self:rollForChampion(mob)
	if mob.state ~= mob.PASSIVE then
		mob.state = mob.WANDERING
	end
	local tries = 30
	repeat
		mob.pos = self:randomRespawnCell(mob)
		tries -= 1
	until not ((mob.pos == -1 or PathFinder.distance[mob.pos] < disLimit) and tries > 0)

	if Dungeon.hero:isAlive() and mob.pos ~= -1 and PathFinder.distance[mob.pos] >= disLimit then
		-- not the view: GameScene.add(Mob) puts the mob on the level with or without a scene, which
		-- is all it does while no scene is up (docs/PORTING.md section 9)
		J.GameScene.add(mob)
		if not mob:buffs(J.ChampionEnemy):isEmpty() then
			J.GLog.w(J.Messages.get(J.ChampionEnemy, "warn"))
		end
		return true
	else
		return false
	end
end

function Level:randomRespawnCell(ch: any): number
	local Random = J.Random
	local Char = J.Char
	local Actor = J.Actor
	local Dungeon = J.Dungeon
	local cell
	local count = 0
	repeat
		count += 1
		if count > 30 then
			return -1
		end

		cell = Random.Int(self:length())
	until not (
			(Dungeon.level == self and self.heroFOV[cell])
			or not self.passable[cell]
			or (Char.hasProp(ch, Char.Property.LARGE) and not self.openSpace[cell])
			or Actor.findChar(cell) ~= nil
		)
	return cell
end

function Level:randomDestination(ch: any): number
	local Random = J.Random
	local Char = J.Char
	local cell
	repeat
		cell = Random.Int(self:length())
	until not (not self.passable[cell] or (Char.hasProp(ch, Char.Property.LARGE) and not self.openSpace[cell]))
	return cell
end

function Level:addItemToSpawn(item: any)
	if item ~= nil then
		self.itemsToSpawn:add(item)
	end
end

-- findPrizeItem() and findPrizeItem(Class<? extends Item> match)
function Level:findPrizeItem(match: any?): any
	if self.itemsToSpawn:size() == 0 then
		return nil
	end

	if match == nil then
		--if we have a trinket catalyst, always return that first
		for _, item in self.itemsToSpawn do
			if Class.isA(item, J.TrinketCatalyst) then
				self.itemsToSpawn:remove(item)
				return item
			end
		end

		local item = J.Random.element(self.itemsToSpawn)
		self.itemsToSpawn:remove(item)
		return item
	end

	for _, item in self.itemsToSpawn do
		if Class.isA(item, match) then
			self.itemsToSpawn:remove(item)
			return item
		end
	end

	return nil
end

function Level:buildFlagMaps()
	local Terrain = J.Terrain
	local flagsOf = Terrain.flags
	local PASSABLE, LOS_BLOCKING, FLAMABLE, SECRET =
		Terrain.PASSABLE, Terrain.LOS_BLOCKING, Terrain.FLAMABLE, Terrain.SECRET
	local SOLID, AVOID, LIQUID, PIT = Terrain.SOLID, Terrain.AVOID, Terrain.LIQUID, Terrain.PIT

	local length = self:length()
	local map = self.map
	do
		local passable, losBlocking, flamable, secret = self.passable, self.losBlocking, self.flamable, self.secret
		local solid, avoid, water, pit = self.solid, self.avoid, self.water, self.pit
		for i = 0, length - 1 do
			local flags = flagsOf[map[i]]
			passable[i] = band(flags, PASSABLE) ~= 0
			losBlocking[i] = band(flags, LOS_BLOCKING) ~= 0
			flamable[i] = band(flags, FLAMABLE) ~= 0
			secret[i] = band(flags, SECRET) ~= 0
			solid[i] = band(flags, SOLID) ~= 0
			avoid[i] = band(flags, AVOID) ~= 0
			water[i] = band(flags, LIQUID) ~= 0
			pit[i] = band(flags, PIT) ~= 0
		end
	end

	for _, b in self.blobs:values() do
		b:onBuildFlagMaps(self)
	end

	local passable, losBlocking, solid, avoid = self.passable, self.losBlocking, self.solid, self.avoid
	local width = self:width()
	local lastRow = length - width
	for i = 0, width - 1 do
		passable[i], avoid[i] = false, false
		losBlocking[i], solid[i] = true, true
		passable[lastRow + i], avoid[lastRow + i] = false, false
		losBlocking[lastRow + i], solid[lastRow + i] = true, true
	end
	for i = width, lastRow - 1, width do
		passable[i], avoid[i] = false, false
		losBlocking[i], solid[i] = true, true
		passable[i + width - 1], avoid[i + width - 1] = false, false
		losBlocking[i + width - 1], solid[i + width - 1] = true, true
	end

	--an open space is large enough to fit large mobs. A space is open when
	-- it is open/passable and there is an open/passable corner with both adjacent cells open/passable.
	local openSpace = self.openSpace
	local CIRCLE8 = J.PathFinder.CIRCLE8
	for i = 0, length - 1 do
		openSpace[i] = false
		if not solid[i] or passable[i] then
			for j = 1, CIRCLE8.length - 1, 2 do
				local a = i + CIRCLE8[j % 8]
				local b = i + CIRCLE8[(j + 1) % 8]
				local c = i + CIRCLE8[(j + 2) % 8]
				if
					(not solid[a] or passable[a])
					and (not solid[b] or passable[b])
					and (not solid[c] or passable[c])
				then
					openSpace[i] = true
					break
				end
			end
		end
	end
end

--updates open space both on the cell itself and adjacent cells
function Level:updateOpenSpace(cell: number)
	local PathFinder = J.PathFinder
	local CIRCLE8 = PathFinder.CIRCLE8
	local solid, openSpace = self.solid, self.openSpace
	for _, i in PathFinder.NEIGHBOURS9 do
		if self:insideMap(cell + i) then
			if solid[cell + i] then
				openSpace[cell + i] = false
			else
				for j = 1, CIRCLE8.length - 1, 2 do
					if solid[cell + i + CIRCLE8[j]] then
						openSpace[cell + i] = false
					elseif
						not solid[cell + i + CIRCLE8[(j + 1) % 8]] and not solid[cell + i + CIRCLE8[(j + 2) % 8]]
					then
						openSpace[cell + i] = true
						break
					end
				end
			end
		end
	end
end

function Level:destroy(pos: number)
	local Terrain = J.Terrain
	--if raw tile type is flammable or empty
	local terr = self.map[pos]
	if
		terr == Terrain.EMPTY
		or terr == Terrain.EMPTY_DECO
		or band(Terrain.flags[self.map[pos]], Terrain.FLAMABLE) ~= 0
	then
		Level.set(pos, Terrain.EMBERS)
	end
	local web = self.blobs:get(J.Web)
	if web ~= nil then
		web:clear(pos)
	end
end

function Level:cleanWalls()
	if self.discoverable == nil or self.discoverable.length ~= self._length then
		self.discoverable = JArray.new(self:length(), false)
	end

	local Terrain = J.Terrain
	local WALL, WALL_DECO = Terrain.WALL, Terrain.WALL_DECO
	local NEIGHBOURS9 = J.PathFinder.NEIGHBOURS9
	local map, discoverable = self.map, self.discoverable
	local length = self:length()

	for i = 0, length - 1 do
		local d = false

		for j = 0, NEIGHBOURS9.length - 1 do
			local n = i + NEIGHBOURS9[j]
			if n >= 0 and n < length and map[n] ~= WALL and map[n] ~= WALL_DECO then
				d = true
				break
			end
		end

		discoverable[i] = d
	end
end

-- set(int cell, int terrain) and set(int cell, int terrain, Level level); the first sets on
-- Dungeon.level
function Level.set(cell: number, terrain: number, level: any?)
	local Terrain = J.Terrain
	local onLevel: any = if level ~= nil then level else J.Dungeon.level
	J.Painter.set(onLevel, cell, terrain)

	if terrain ~= Terrain.TRAP and terrain ~= Terrain.SECRET_TRAP and terrain ~= Terrain.INACTIVE_TRAP then
		onLevel.traps:remove(cell)
	end

	onLevel:updateCellFlags(cell)
end

function Level:updateCellFlags(cell: number)
	local Terrain = J.Terrain
	local terrain = self.map[cell]

	local flags = Terrain.flags[terrain]
	self.passable[cell] = band(flags, Terrain.PASSABLE) ~= 0
	self.losBlocking[cell] = band(flags, Terrain.LOS_BLOCKING) ~= 0
	self.flamable[cell] = band(flags, Terrain.FLAMABLE) ~= 0
	self.secret[cell] = band(flags, Terrain.SECRET) ~= 0
	self.solid[cell] = band(flags, Terrain.SOLID) ~= 0
	self.avoid[cell] = band(flags, Terrain.AVOID) ~= 0
	self.pit[cell] = band(flags, Terrain.PIT) ~= 0
	self.water[cell] = terrain == Terrain.WATER

	if Class.isA(self, J.SewerLevel) then
		if self.map[cell] == Terrain.REGION_DECO or self.map[cell] == Terrain.REGION_DECO_ALT then
			self.flamable[cell] = true
		end
	end

	for _, b in self.blobs:values() do
		b:onUpdateCellFlags(self, cell)
	end

	self:updateOpenSpace(cell)
end

function Level:drop(item: any, cell: number): any
	local Dungeon = J.Dungeon
	local Heap = J.Heap

	if item == nil or J.Challenges.isItemBlocked(item) then
		--create a dummy heap, give it a dummy sprite, don't add it to the game, and return it.
		--effectively nullifies whatever the logic calling this wants to do, including dropping items.
		local heap = Class.make(Heap)
		local sprite = Class.make(J.ItemSprite)
		heap.sprite = sprite
		sprite:link(heap)
		return heap
	end

	local heap = self.heaps:get(cell)
	if heap == nil then
		heap = Class.make(Heap)
		heap.seen = Dungeon.level == self and self.heroFOV[cell]
		heap.pos = cell
		heap:drop(item)
		if self.map[cell] == J.Terrain.CHASM or (Dungeon.level ~= nil and self.pit[cell]) then
			Dungeon.dropToChasm(item)
			GameScene.discard(heap)
		else
			self.heaps:put(cell, heap)
			GameScene.add(heap)
		end
	elseif heap.type == Heap.Type.LOCKED_CHEST or heap.type == Heap.Type.CRYSTAL_CHEST then
		local NEIGHBOURS8 = J.PathFinder.NEIGHBOURS8
		local n
		repeat
			n = cell + NEIGHBOURS8[J.Random.Int(8)]
		until not (not self.passable[n] and not self.avoid[n])
		return self:drop(item, n)
	else
		heap:drop(item)
	end

	if Dungeon.level ~= nil and Class.isA(J.ShatteredPixelDungeon.scene(), J.GameScene) then
		self:pressCell(cell)
	end

	return heap
end

function Level:plant(seed: any, pos: number): any
	local Terrain = J.Terrain

	local plant = self.plants:get(pos)
	if plant ~= nil then
		plant:wither()
	end

	local map = self.map
	if
		map[pos] == Terrain.HIGH_GRASS
		or map[pos] == Terrain.FURROWED_GRASS
		or map[pos] == Terrain.EMPTY
		or map[pos] == Terrain.EMBERS
		or map[pos] == Terrain.EMPTY_DECO
	then
		Level.set(pos, Terrain.GRASS, self)
		GameScene.updateMap(pos)
	end

	--we have to get this far as grass placement has RNG implications in levelgen
	if J.Dungeon.isChallenged(J.Challenges.NO_HERBALISM) then
		return nil
	end

	plant = seed:couch(pos, self)
	self.plants:put(pos, plant)

	GameScene.plantSeed(pos)

	local Actor = J.Actor
	local Lotus = J.WandOfRegrowth.Lotus
	for _, ch in Actor.chars() do
		if Class.isA(ch, Lotus) and ch:inRange(pos) and Actor.findChar(pos) ~= nil then
			plant:trigger()
			return nil
		end
	end

	return plant
end

function Level:uproot(pos: number)
	self.plants:remove(pos)
	GameScene.updateMap(pos)
end

function Level:setTrap(trap: any, pos: number): any
	local existingTrap = self.traps:get(pos)
	if existingTrap ~= nil then
		self.traps:remove(pos)
	end
	trap:set(pos)
	self.traps:put(pos, trap)
	GameScene.updateMap(pos)
	return trap
end

function Level:disarmTrap(pos: number)
	Level.set(pos, J.Terrain.INACTIVE_TRAP)
	GameScene.updateMap(pos)
end

function Level:discover(cell: number)
	Level.set(cell, J.Terrain.discover(self.map[cell]))
	local trap = self.traps:get(cell)
	if trap ~= nil then
		trap:reveal()
	end
	GameScene.updateMap(cell)
end

function Level:setCellToWater(includeTraps: boolean, cell: number): boolean
	local Terrain = J.Terrain
	local Point = J.Point
	local p = self:cellToPoint(cell)

	--if a custom tilemap is over that cell, check if it allows water
	for _, cust in self.customTiles do
		local custPoint = Class.make(Point, p)
		custPoint.x -= cust.tileX
		custPoint.y -= cust.tileY
		if custPoint.x >= 0 and custPoint.y >= 0 and custPoint.x < cust.tileW and custPoint.y < cust.tileH then
			if not cust:allowWater(custPoint.x, custPoint.y) then
				return false
			end
		end
	end

	local terr = self.map[cell]
	if
		terr == Terrain.EMPTY
		or terr == Terrain.GRASS
		or terr == Terrain.EMBERS
		or terr == Terrain.EMPTY_SP
		or terr == Terrain.HIGH_GRASS
		or terr == Terrain.FURROWED_GRASS
		or terr == Terrain.EMPTY_DECO
	then
		Level.set(cell, Terrain.WATER)
		GameScene.updateMap(cell)
		return true
	elseif includeTraps and (terr == Terrain.SECRET_TRAP or terr == Terrain.TRAP or terr == Terrain.INACTIVE_TRAP) then
		Level.set(cell, Terrain.WATER)
		J.Dungeon.level.traps:remove(cell)
		GameScene.updateMap(cell)
		return true
	end

	return false
end

function Level:fallCell(_fallIntoPit: boolean): number
	local result
	repeat
		result = self:randomRespawnCell(nil)
		if result == -1 then
			return -1
		end
	until not (self.traps:get(result) ~= nil or self:findMob(result) ~= nil)
	return result
end

function Level:occupyCell(ch: any)
	local Dungeon = J.Dungeon
	local Terrain = J.Terrain
	local Buff = J.Buff

	local Web = J.Web
	if not ch:isImmune(Web) and J.Blob.volumeAt(ch.pos, Web) > 0 then
		self.blobs:get(Web):clear(ch.pos)
		Web.affectChar(ch)
	end

	if J.Blob.volumeAt(ch.pos, J.SacrificialFire) > 0 and ch:buff(J.SacrificialFire.Marked) == nil then
		if Dungeon.level.heroFOV[ch.pos] then
			J.CellEmitter.get(ch.pos):burst(J.SacrificialParticle.FACTORY, 5)
		end
		Buff.prolong(ch, J.SacrificialFire.Marked, J.SacrificialFire.Marked.DURATION)
	end

	if not ch.flying then
		--we call act here instead of detach in case the debuffs haven't managed to deal dmg once yet
		if self.map[ch.pos] == Terrain.WATER then
			local Burning = J.Burning
			if ch:buff(Burning) ~= nil then
				ch:buff(Burning):act()
			end
			local Ooze = J.Ooze
			if ch:buff(Ooze) ~= nil then
				ch:buff(Ooze):act()
			end
		end

		if
			(self.map[ch.pos] == Terrain.GRASS or self.map[ch.pos] == Terrain.EMBERS)
			and ch == Dungeon.hero
			and Dungeon.hero:hasTalent(J.Talent.REJUVENATING_STEPS)
			and ch:buff(J.Talent.RejuvenatingStepsCooldown) == nil
		then
			local Talent = J.Talent
			-- the original's two branches that set furrowed grass
			-- selene: allow(if_same_then_else)
			if not J.Regeneration.regenOn() then
				Level.set(ch.pos, Terrain.FURROWED_GRASS)
			elseif
				ch:buff(Talent.RejuvenatingStepsFurrow) ~= nil
				and ch:buff(Talent.RejuvenatingStepsFurrow):count() >= 200
			then
				Level.set(ch.pos, Terrain.FURROWED_GRASS)
			else
				Level.set(ch.pos, Terrain.HIGH_GRASS)
				Buff.count(
					ch,
					Talent.RejuvenatingStepsFurrow,
					3 - Dungeon.hero:pointsInTalent(Talent.REJUVENATING_STEPS)
				)
			end
			GameScene.updateMap(ch.pos)
			Buff.affect(
				ch,
				Talent.RejuvenatingStepsCooldown,
				f32(15 - f32(5 * Dungeon.hero:pointsInTalent(Talent.REJUVENATING_STEPS)))
			)
		end

		if self.pit[ch.pos] then
			if ch == Dungeon.hero then
				J.Chasm.heroFall(ch.pos)
			elseif Class.isA(ch, J.Mob) then
				J.Chasm.mobFall(ch)
			end
			return
		end

		--characters which are not the hero or a sheep 'soft' press cells
		self:pressCell(ch.pos, Class.isA(ch, J.Hero) or Class.isA(ch, J.Sheep))
	else
		if self.map[ch.pos] == Terrain.DOOR then
			J.Door.enter(ch.pos)
		end
	end

	if ch:isAlive() and Class.isA(ch, J.Piranha) and not self.water[ch.pos] then
		ch:dieOnLand()
	end
end

-- pressCell(int cell): the public method for forcing the hard press of a cell. e.g. when an item
-- lands on it. pressCell(int cell, boolean hard), private in the original:
--a 'soft' press ignores hidden traps
--a 'hard' press triggers all things
function Level:pressCell(cell: number, hard: boolean?)
	if hard == nil then
		hard = true
	end
	local Terrain = J.Terrain
	local Random = J.Random
	local Assets = J.Assets

	local trap = nil

	local terrain = self.map[cell]
	if terrain == Terrain.SECRET_TRAP then
		if hard then
			trap = self.traps:get(cell)
			J.GLog.i(J.Messages.get(Level, "hidden_trap", trap:name()))
		end
	elseif terrain == Terrain.TRAP then
		trap = self.traps:get(cell)
	elseif terrain == Terrain.HIGH_GRASS or terrain == Terrain.FURROWED_GRASS then
		J.HighGrass.trample(self, cell)
	elseif terrain == Terrain.WELL then
		J.WellWater.affectCell(cell)
	elseif terrain == Terrain.DOOR then
		J.Door.enter(cell)
	end

	local hero = J.Dungeon.hero
	local timeFreeze = hero:buff(J.TimekeepersHourglass.timeFreeze)

	local bubble = hero:buff(J.Swiftthistle.TimeBubble)

	if trap ~= nil then
		if bubble ~= nil then
			J.Sample.INSTANCE:play(Assets.Sounds.TRAP)
			self:discover(cell)
			bubble:setDelayedPress(cell)
		elseif timeFreeze ~= nil then
			J.Sample.INSTANCE:play(Assets.Sounds.TRAP)
			self:discover(cell)
			timeFreeze:setDelayedPress(cell)
		else
			if hero.pos == cell then
				hero:interrupt()
			end
			trap:trigger()
		end
	end

	local plant = self.plants:get(cell)
	if plant ~= nil then
		if bubble ~= nil then
			J.Sample.INSTANCE:play(Assets.Sounds.TRAMPLE, 1, Random.Float(f32(0.96), f32(1.05)))
			bubble:setDelayedPress(cell)
		elseif timeFreeze ~= nil then
			J.Sample.INSTANCE:play(Assets.Sounds.TRAMPLE, 1, Random.Float(f32(0.96), f32(1.05)))
			timeFreeze:setDelayedPress(cell)
		else
			plant:trigger()
		end
	end

	if hard and J.Blob.volumeAt(cell, J.Web) > 0 then
		self.blobs:get(J.Web):clear(cell)
	end
end

local heroMindFov: any = nil

local modifiableBlocking: any = nil

function Level:updateFieldOfView(c: any, fieldOfView: any)
	local Dungeon = J.Dungeon
	local BArray = J.BArray
	local PathFinder = J.PathFinder
	local Char = J.Char
	local Hero = J.Hero

	local width = self:width()
	local cx = math.fmod(c.pos, width)
	local cy = Jm.idiv(c.pos, width)

	local sighted = c:buff(J.Blindness) == nil and c:buff(J.Shadows) == nil and c:isAlive()
	if sighted then
		local blocking = nil
		local level = Dungeon.level

		if modifiableBlocking == nil or modifiableBlocking.length ~= level.losBlocking.length then
			modifiableBlocking = JArray.new(level.losBlocking.length, false)
		end

		--grass is see-through by some specific entities, but not during the fungi quest
		if not Class.isA(level, J.MiningLevel) or J.Blacksmith.Quest.Type() ~= J.Blacksmith.Quest.FUNGI then
			if
				(Class.isA(c, Hero) and c.subClass == J.HeroSubClass.WARDEN)
				or Class.isA(c, J.YogFist.SoiledFist)
				or Class.isA(c, J.GnollGeomancer)
			then
				if blocking == nil then
					JArray.copy(level.losBlocking, 0, modifiableBlocking, 0, modifiableBlocking.length)
					blocking = modifiableBlocking
				end
				local Terrain = J.Terrain
				for i = 0, blocking.length - 1 do
					if
						blocking[i]
						and (level.map[i] == Terrain.HIGH_GRASS or level.map[i] == Terrain.FURROWED_GRASS)
					then
						blocking[i] = false
					end
				end
			end
		end

		--allies and specific enemies can see through shrouding fog
		local SmokeScreen = J.SmokeScreen
		if
			(c.alignment ~= Char.Alignment.ALLY and not Class.isA(c, J.GnollGeomancer))
			and level.blobs:containsKey(SmokeScreen)
			and level.blobs:get(SmokeScreen).volume > 0
		then
			if blocking == nil then
				JArray.copy(level.losBlocking, 0, modifiableBlocking, 0, modifiableBlocking.length)
				blocking = modifiableBlocking
			end
			local s = level.blobs:get(SmokeScreen)
			for i = 0, blocking.length - 1 do
				if not blocking[i] and s.cur[i] > 0 then
					blocking[i] = true
				end
			end
		end

		if blocking == nil then
			blocking = level.losBlocking
		end

		local viewDist = c.viewDistance
		if Class.isA(c, Hero) then
			viewDist = f32(viewDist * f32(1 + f32(0.25 * c:pointsInTalent(J.Talent.FARSIGHT))))
			local EyeOfNewt = J.EyeOfNewt
			viewDist = f32(viewDist * (EyeOfNewt.visionRangeMultiplier()))
		end

		J.ShadowCaster.castShadow(cx, cy, width, fieldOfView, blocking, Jm.round(viewDist))
	else
		BArray.setFalse(fieldOfView)
	end

	local sense = 1
	--Currently only the hero can get mind vision
	if c:isAlive() and c == Dungeon.hero then
		for _, b in c:buffs(J.MindVision) do
			sense = math.max(b.distance, sense)
		end
		if c:buff(J.MagicalSight) ~= nil then
			sense = math.max(J.MagicalSight.DISTANCE, sense)
		end
	end

	--uses rounding
	if not sighted or sense > 1 then
		local rounding = J.ShadowCaster.rounding

		for y = math.max(0, cy - sense), math.min(self:height() - 1, cy + sense) do
			local left, right
			local dy = math.abs(cy - y)
			if rounding[sense][dy] < dy then
				left = cx - rounding[sense][dy]
			else
				left = sense
				while rounding[sense][left] < rounding[sense][dy] do
					left -= 1
				end
				left = cx - left
			end
			right = math.min(width - 1, cx + cx - left)
			left = math.max(0, left)
			local pos = left + y * width
			JArray.copy(self.discoverable, pos, fieldOfView, pos, right - left + 1)
		end
	end

	local NEIGHBOURS9 = PathFinder.NEIGHBOURS9

	if Class.isA(c, J.SpiritHawk.HawkAlly) and Dungeon.hero:pointsInTalent(J.Talent.EAGLE_EYE) >= 3 then
		local range = 1 + (Dungeon.hero:pointsInTalent(J.Talent.EAGLE_EYE) - 2)
		for _, mob in self.mobs do
			local p = mob.pos
			if not fieldOfView[p] and self:distance(c.pos, p) <= range then
				for _, i in NEIGHBOURS9 do
					fieldOfView[mob.pos + i] = true
				end
			end
		end
	end

	--Currently only the hero can get mind vision or awareness
	if c:isAlive() and c == Dungeon.hero then
		if heroMindFov == nil or heroMindFov.length ~= self:length() then
			heroMindFov = JArray.new(self._length, false)
		else
			BArray.setFalse(heroMindFov)
		end

		Dungeon.hero.mindVisionEnemies:clear()

		local mindVisRange = 0
		local DivineSenseTracker = J.DivineSense.DivineSenseTracker
		if c:buff(J.MindVision) ~= nil then
			mindVisRange = Jm.INT_MAX
		else
			local Talent = J.Talent
			if c:hasTalent(Talent.HEIGHTENED_SENSES) then
				mindVisRange = 1 + c:pointsInTalent(Talent.HEIGHTENED_SENSES)
			end
			if c:buff(DivineSenseTracker) ~= nil then
				if c.heroClass == J.HeroClass.CLERIC then
					mindVisRange = 4 + 4 * c:pointsInTalent(Talent.DIVINE_SENSE)
				else
					mindVisRange = 1 + 2 * c:pointsInTalent(Talent.DIVINE_SENSE)
				end
			end
			local EyeOfNewt = J.EyeOfNewt
			mindVisRange = math.max(mindVisRange, EyeOfNewt.mindVisionRange())
		end

		if mindVisRange >= 1 then
			--power of many's life link spell allows allies to get divine sense
			local ally = J.PowerOfMany.getPoweredAlly()
			if ally ~= nil and ally:buff(DivineSenseTracker) == nil then
				ally = nil
			end

			local Mimic = J.Mimic
			for _, mob in self.mobs do
				if
					(Class.isA(mob, Mimic) and mob.alignment == Char.Alignment.NEUTRAL and mob:stealthy())
					or Char.hasProp(mob, Char.Property.OBJECT)
				then
					continue
				end
				local p = mob.pos
				if
					not fieldOfView[p]
					and (
						self:distance(c.pos, p) <= mindVisRange
						or (ally ~= nil and self:distance(ally.pos, p) <= mindVisRange)
					)
				then
					for _, i in NEIGHBOURS9 do
						heroMindFov[mob.pos + i] = true
					end
				end
			end
		end

		if c:buff(J.Awareness) ~= nil then
			for _, heap in self.heaps:valueList() do
				local p = heap.pos
				for _, i in NEIGHBOURS9 do
					heroMindFov[p + i] = true
				end
			end
		end

		for _, a in c:buffs(J.TalismanOfForesight.CharAwareness) do
			local ch = J.Actor.findById(a.charID)
			if ch == nil or not ch:isAlive() or Char.hasProp(ch, Char.Property.OBJECT) then
				continue
			end
			local p = ch.pos
			for _, i in NEIGHBOURS9 do
				heroMindFov[p + i] = true
			end
		end

		for _, h in c:buffs(J.TalismanOfForesight.HeapAwareness) do
			if Dungeon.depth ~= h.depth or Dungeon.branch ~= h.branch then
				continue
			end
			for _, i in NEIGHBOURS9 do
				heroMindFov[h.pos + i] = true
			end
		end

		local Ward = J.WandOfWarding.Ward
		local Lotus = J.WandOfRegrowth.Lotus
		local HawkAlly = J.SpiritHawk.HawkAlly
		local PowerBuff = J.PowerOfMany.PowerBuff
		for _, m in self.mobs do
			if Class.isA(m, Ward) or Class.isA(m, Lotus) or Class.isA(m, HawkAlly) or m:buff(PowerBuff) ~= nil then
				if m.fieldOfView == nil or m.fieldOfView.length ~= self:length() then
					m.fieldOfView = JArray.new(self:length(), false)
					Dungeon.level:updateFieldOfView(m, m.fieldOfView)
				end
				BArray.or_(heroMindFov, m.fieldOfView, heroMindFov)
			end
		end

		for _, a in c:buffs(J.RevealedArea) do
			if Dungeon.depth ~= a.depth or Dungeon.branch ~= a.branch then
				continue
			end
			for _, i in NEIGHBOURS9 do
				heroMindFov[a.pos + i] = true
			end
		end

		--set mind vision chars
		for _, mob in self.mobs do
			if heroMindFov[mob.pos] and not fieldOfView[mob.pos] then
				Dungeon.hero.mindVisionEnemies:add(mob)
			end
		end

		BArray.or_(heroMindFov, fieldOfView, fieldOfView)
	end

	if c == Dungeon.hero then
		for _, heap in self.heaps:valueList() do
			if not heap.seen and fieldOfView[heap.pos] then
				heap.seen = true
			end
		end
	end
end

function Level:levelExplorePercent(_depth: number): number
	return 0
end

function Level:distance(a: number, b: number): number
	local width = self:width()
	local ax = math.fmod(a, width)
	local ay = Jm.idiv(a, width)
	local bx = math.fmod(b, width)
	local by = Jm.idiv(b, width)
	return math.max(math.abs(ax - bx), math.abs(ay - by))
end

function Level:adjacent(a: number, b: number): boolean
	return self:distance(a, b) == 1
end

--uses Pythagorean theorem for true distance, as if there was no movement grid
function Level:trueDistance(a: number, b: number): number
	local width = self:width()
	local ax = math.fmod(a, width)
	local ay = Jm.idiv(a, width)
	local bx = math.fmod(b, width)
	local by = Jm.idiv(b, width)
	return f32(math.sqrt(math.abs(ax - bx) ^ 2 + math.abs(ay - by) ^ 2))
end

--usually just if the base terrain of a cell is solid, but other cases exist too
--only check on base terrain, we want to ignore temporary changes from blobs (e.g. light wall)
function Level:invalidHeroPos(tile: number): boolean
	local Terrain = J.Terrain
	local flags = Terrain.flags[self.map[tile]]
	--not passable and not avoid
	return band(flags, Terrain.PASSABLE) == 0 and band(flags, Terrain.AVOID) == 0
end

--returns true if the input is a valid tile within the level
function Level:insideMap(tile: number): boolean
	local width, length = self._width, self._length
	-- the first two tests leave only tiles in [width, length - width), where `%` is Java's
	--top and bottom row and beyond
	return not (
		(tile < width or tile >= length - width)
		--left and right column
		or (tile % width == 0 or tile % width == width - 1)
	)
end

function Level:cellToPoint(cell: number): any
	local width = self:width()
	return Class.make(J.Point, math.fmod(cell, width), Jm.idiv(cell, width))
end

function Level:pointToCell(p: any): number
	return p.x + p.y * self:width()
end

function Level:tileName(tile: number): string
	local T = J.Terrain
	local function get(key: string): string
		return J.Messages.get(Level, key)
	end

	if tile == T.CHASM then
		return get("chasm_name")
	elseif
		tile == T.EMPTY
		or tile == T.EMPTY_SP
		or tile == T.EMPTY_DECO
		or tile == T.CUSTOM_DECO_EMPTY
		or tile == T.SECRET_TRAP
	then
		return get("floor_name")
	elseif tile == T.GRASS then
		return get("grass_name")
	elseif tile == T.WATER then
		return get("water_name")
	elseif tile == T.WALL or tile == T.WALL_DECO or tile == T.SECRET_DOOR then
		return get("wall_name")
	elseif tile == T.DOOR then
		return get("closed_door_name")
	elseif tile == T.OPEN_DOOR then
		return get("open_door_name")
	elseif tile == T.ENTRANCE or tile == T.ENTRANCE_SP then
		return get("entrace_name")
	elseif tile == T.EXIT then
		return get("exit_name")
	elseif tile == T.EMBERS then
		return get("embers_name")
	elseif tile == T.FURROWED_GRASS then
		return get("furrowed_grass_name")
	elseif tile == T.LOCKED_DOOR or tile == T.HERO_LKD_DR then
		return get("locked_door_name")
	elseif tile == T.CRYSTAL_DOOR then
		return get("crystal_door_name")
	elseif tile == T.PEDESTAL then
		return get("pedestal_name")
	elseif tile == T.BARRICADE then
		return get("barricade_name")
	elseif tile == T.HIGH_GRASS then
		return get("high_grass_name")
	elseif tile == T.LOCKED_EXIT then
		return get("locked_exit_name")
	elseif tile == T.UNLOCKED_EXIT then
		return get("unlocked_exit_name")
	elseif tile == T.WELL then
		return get("well_name")
	elseif tile == T.EMPTY_WELL then
		return get("empty_well_name")
	elseif tile == T.STATUE or tile == T.STATUE_SP then
		return get("statue_name")
	elseif tile == T.INACTIVE_TRAP then
		return get("inactive_trap_name")
	elseif tile == T.BOOKSHELF then
		return get("bookshelf_name")
	elseif tile == T.ALCHEMY then
		return get("alchemy_name")
	else
		return get("default_name")
	end
end

function Level:tileDesc(tile: number): string
	local T = J.Terrain
	local function get(key: string): string
		return J.Messages.get(Level, key)
	end

	if tile == T.CHASM then
		return get("chasm_desc")
	elseif tile == T.WATER then
		return get("water_desc")
	elseif tile == T.ENTRANCE or tile == T.ENTRANCE_SP then
		return get("entrance_desc")
	elseif tile == T.EXIT or tile == T.UNLOCKED_EXIT then
		return get("exit_desc")
	elseif tile == T.EMBERS then
		return get("embers_desc")
	elseif tile == T.HIGH_GRASS or tile == T.FURROWED_GRASS then
		return get("high_grass_desc")
	elseif tile == T.LOCKED_DOOR or tile == T.HERO_LKD_DR then
		return get("locked_door_desc")
	elseif tile == T.CRYSTAL_DOOR then
		return get("crystal_door_desc")
	elseif tile == T.LOCKED_EXIT then
		return get("locked_exit_desc")
	elseif tile == T.BARRICADE then
		return get("barricade_desc")
	elseif tile == T.INACTIVE_TRAP then
		return get("inactive_trap_desc")
	elseif tile == T.STATUE or tile == T.STATUE_SP then
		return get("statue_desc")
	elseif tile == T.ALCHEMY then
		return get("alchemy_desc")
	elseif tile == T.EMPTY_WELL then
		return get("empty_well_desc")
	else
		return ""
	end
end

return Level
