-- The level core (Terrain, Level, Patch, levels/features) gives the original's results.
-- tests/fixtures/level_core.json is printed by tools/oracle/LevelCoreOracle.java from the whole
-- original compiled headless (bash tools/oracle/run-levelcore.sh > tests/fixtures/level_core.json):
-- it holds each case's inputs (maps, cells, operations, seeds) and the original's results, and
-- every case here replays the inputs on the port and compares.
--
-- Classes other packages own are faked in J for the run (faking below), with the few lines of the
-- original each fake needs to drive the level the same way: Painter.set is the original's one line;
-- SewerLevel.buildFlagMaps marks barrels flamable as the original's does;
-- Heap.drop keeps the original's stacking and order rules; a plant withers as the original's does
-- (it uproots itself from Dungeon.level and draws one Random.Float); the drop checks of the fake
-- Dungeon (posNeeded and the rest) are the original's lines, Random draws included, so Level.create
-- draws in the same places; trinkets give what the original's give with no trinket held. Fake
-- classes carry the original's names under "fake." so nothing real is shadowed in the registry.
-- Generator's items are stand-ins: the original's Generator draws from its own category generators,
-- never from the level's (the probes in build() show it), so the stand-ins draw nothing and are
-- compared by kind (a food, a seed), not class.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local JArray = J.JArray
local Long = J.Long

local FIXTURE = serde.decode("json", fs.readFile("tests/fixtures/level_core.json"))

local FLAGS = {
	"passable",
	"losBlocking",
	"flamable",
	"secret",
	"solid",
	"avoid",
	"water",
	"pit",
	"openSpace",
	"discoverable",
}

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local function eq(got: any, want: any, label: string)
	if got ~= want then
		error(string.format("%s: got %s, want %s", label, tostring(got), tostring(want)), 2)
	end
end

local function deepEq(a: any, b: any): boolean
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deepEq(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

local function bools(a: any): string
	local t = table.create(a.length)
	for i = 0, a.length - 1 do
		t[i + 1] = if a[i] then "1" else "0"
	end
	return table.concat(t)
end

local function fromBools(s: string): any
	local a = JArray.new(#s, false)
	for i = 1, #s do
		a[i - 1] = string.sub(s, i, i) == "1"
	end
	return a
end

local function sameInts(a: any, list: { number }, label: string)
	eq(a.length, #list, label .. " length")
	for i = 0, a.length - 1 do
		if a[i] ~= list[i + 1] then
			error(string.format("%s: cell %d is %s, want %s", label, i, tostring(a[i]), tostring(list[i + 1])), 2)
		end
	end
end

-- the map and every flag array against the original's
local function sameArrays(level: any, want: any, label: string)
	sameInts(level.map, want.map, label .. " map")
	for _, f in FLAGS do
		local got = bools(level[f])
		if got ~= want[f] then
			local at = 1
			while string.sub(got, at, at) == string.sub(want[f], at, at) do
				at += 1
			end
			error(string.format("%s: %s differs first at cell %d", label, f, at - 1), 2)
		end
	end
end

-- the original's class name without the package prefix, from a fake's "fake." name
local function nameOf(obj: any): string?
	if obj == nil then
		return nil
	end
	local cls = Class.of(obj) :: any
	return (string.gsub(Class.name(cls), "^fake%.", ""))
end

-- two Random.Int() draws: where an operation left the generator
local function probe(): { number }
	local Random = J.Random
	return { Random.Int(), Random.Int() }
end

local function sameProbes(got: { number }, want: { number }, label: string)
	check(got[1] == want[1] and got[2] == want[2], label .. ": the generator is not where the original's is")
end

-- Runs fn with these classes faked in J, then puts back what J held.
local function faking(fakes: { [string]: any }, fn: () -> ())
	local saved = {}
	for name, fake in fakes do
		saved[name] = rawget(J, name)
		rawset(J, name, fake)
	end
	local ok, err = pcall(fn)
	for name in fakes do
		rawset(J, name, saved[name])
	end
	if not ok then
		error(err, 0)
	end
end

-- ---------- the fakes ----------

local Level = J.Level
local Terrain = J.Terrain

local function enum(name: string, names: { string }): any
	return J.JEnum.new("fake." .. name, names)
end

-- items: the original's class names; weapons and armour do not stack, seeds and dew do
local itemClasses: { [string]: any } = {}
-- the armours' superclass, for findPrizeItem(Armor.class)
local Armor = Class.new("fake.items.armor.Armor")
local function itemClass(name: string, stackable: boolean?, dropsDownHeap: boolean?): any
	local cls = itemClasses[name]
	if cls == nil then
		cls = Class.new("fake." .. name, if string.find(name, "^items%.armor%.") then Armor else nil)
		function cls:init()
			self.stackable = stackable == true
			self.dropsDownHeap = dropsDownHeap == true
			self.quantity = 1
		end
		function cls:isSimilar(item: any): boolean
			return Class.of(self) == Class.of(item)
		end
		function cls:merge(other: any): any
			self.quantity += other.quantity
			return self
		end
		itemClasses[name] = cls
	end
	return cls
end
local ITEMS = {
	"items.weapon.melee.Dagger",
	"items.weapon.melee.Sword",
	"items.weapon.melee.Mace",
	"items.weapon.melee.Quarterstaff",
	"items.weapon.melee.Spear",
	"items.weapon.melee.HandAxe",
	"items.armor.LeatherArmor",
	"items.armor.MailArmor",
}
local function newItem(k: number): any
	return Class.make(itemClass(ITEMS[k % 8 + 1]))
end

-- a heap does nothing with its sprite here (the oracle gives every heap one whose methods do
-- nothing; see LevelCoreOracle.java)
local NO_SPRITE = {
	drop = function() end,
	link = function() end,
}

local Heap = Class.new("fake.items.Heap")
Heap.Type = enum("items.Heap$Type", {
	"HEAP",
	"FOR_SALE",
	"CHEST",
	"LOCKED_CHEST",
	"CRYSTAL_CHEST",
	"TOMB",
	"SKELETON",
	"REMAINS",
})
function Heap:init()
	self.type = Heap.Type.HEAP
	self.pos = 0
	self.sprite = nil
	self.seen = false
	self.items = Class.make(J.LinkedList)
end
-- the original's Heap.drop, without the parts no item here reaches (shops, lost backpacks, darts)
function Heap:drop(item: any)
	if item.stackable and self.type ~= Heap.Type.FOR_SALE then
		for _, i in self.items do
			if i:isSimilar(item) then
				item = i:merge(item)
				break
			end
		end
		self.items:remove(item)
	end
	--certain items always go on the bottom of a heap if possible
	if item.dropsDownHeap and self.type ~= Heap.Type.FOR_SALE then
		self.items:add(item)
	else
		self.items:addFirst(item)
	end
end
function Heap:isEmpty(): boolean
	return self.items == nil or self.items:size() == 0
end

local traps = {
	Class.new("fake.levels.traps.WornDartTrap"),
	Class.new("fake.levels.traps.ChillingTrap"),
	Class.new("fake.levels.traps.ToxicTrap"),
	Class.new("fake.levels.traps.AlarmTrap"),
}
for _, T in traps do
	function T:init()
		self.pos = 0
		self.visible = false
		self.active = true
		self.canBeHidden = true
	end
	function T:set(pos: number): any
		self.pos = pos
		return self
	end
	function T:reveal(): any
		self.visible = true
		return self
	end
	function T:hide(): any
		if self.canBeHidden then
			self.visible = false
			return self
		end
		return self:reveal()
	end
end
local function newTrap(k: number): any
	return Class.make(traps[k % 4 + 1])
end

-- plants and their seeds; a plant withers as the original's does
local plants: { [string]: any } = {}
local function plantClass(name: string): any
	if plants[name] == nil then
		local P = Class.new("fake.plants." .. name)
		function P:init()
			self.pos = 0
		end
		function P:wither()
			J.Dungeon.level:uproot(self.pos)
			-- seedChance is 0 with no Lotus around; the original still draws
			local _ = J.Random.Float() < 0
		end
		plants[name] = P
	end
	return plants[name]
end
local SEED_PLANTS = { "Sungrass", "Firebloom", "Icecap", "Fadeleaf" }
local seedClasses: { [string]: any } = {}
local function newSeed(k: number): any
	local plantName = SEED_PLANTS[k % 4 + 1]
	local S = seedClasses[plantName]
	if S == nil then
		S = Class.new("fake.plants." .. plantName .. "$Seed")
		function S:couch(pos: number, _level: any): any
			local p = Class.make(plantClass(plantName))
			p.pos = pos
			return p
		end
		seedClasses[plantName] = S
	end
	return Class.make(S)
end

-- what the original's trinkets give with no trinket held (trinketLevel -1)
local PetrifiedSeed = {
	grassLootMultiplier = function()
		return 1
	end,
	stoneInsteadOfSeedChance = function()
		return 0
	end,
}
local noOverride = {
	overrideNormalLevelChance = function()
		return 0
	end,
}
local DimensionalSundial = {
	spawnMultiplierAtCurrentTime = function()
		return 1
	end,
}

-- Generator's items, by kind
local Generator = {
	Category = { FOOD = "FOOD", SEED = "SEED", STONE = "STONE" },
	random = function(cat: string): any
		if cat == "SEED" then
			return Class.make(itemClass("Generator:SEED", true, false))
		end
		return Class.make(itemClass("Generator:" .. cat))
	end,
	randomUsingDefaults = function(cat: string): any
		return Class.make(itemClass("Generator:" .. cat))
	end,
}

local Char = {
	Alignment = enum("actors.Char$Alignment", { "ENEMY", "NEUTRAL", "ALLY" }),
	Property = enum("actors.Char$Property", { "LARGE", "IMMOVABLE", "MINIBOSS", "OBJECT" }),
	hasProp = function(ch: any, _prop: any): boolean
		return ch ~= nil and false
	end,
}

local Challenges = {
	DARKNESS = 64,
	NO_SCROLLS = 32,
	NO_HERBALISM = 16,
	isItemBlocked = function()
		return false
	end,
}

-- Dungeon: what the level reads, and the original's drop checks (Dungeon.java:529-587)
local function makeDungeon(): any
	local D: any = {
		level = nil,
		hero = nil,
		depth = 1,
		branch = 0,
		droppedItems = nil,
		levelSeed = "0",
	}
	D.isChallenged = function(_c: number): boolean
		return false
	end
	D.observe = function() end
	D.dropToChasm = function(item: any)
		local depth = D.depth + 1
		local dropped = D.droppedItems:get(depth)
		if dropped == nil then
			dropped = Class.make(J.ArrayList)
			D.droppedItems:put(depth, dropped)
		end
		dropped:add(item)
	end
	D.seedCurDepth = function(): (number, number)
		return Long.parse(D.levelSeed)
	end
	D.bossLevel = function(): boolean
		local depth = D.depth
		return depth == 5 or depth == 10 or depth == 15 or depth == 20 or depth == 25
	end
	D.LimitedDrops = {}
	local LD = D.LimitedDrops
	local Random = J.Random
	D.posNeeded = function(): boolean
		--2 POS each floor set
		local posLeftThisSet = 2 - (LD.STRENGTH_POTIONS.count - (D.depth // 5) * 2)
		if posLeftThisSet <= 0 then
			return false
		end
		local floorThisSet = D.depth % 5
		--pos drops every two floors, (numbers 1-2, and 3-4) with a 50% chance for the earlier one each time.
		local targetPOSLeft = 2 - floorThisSet // 2
		if floorThisSet % 2 == 1 and Random.Int(2) == 0 then
			targetPOSLeft -= 1
		end
		return targetPOSLeft < posLeftThisSet
	end
	D.souNeeded = function(): boolean
		--3 SOU each floor set
		local souLeftThisSet = 3 - (LD.UPGRADE_SCROLLS.count - (D.depth // 5) * 3)
		if souLeftThisSet <= 0 then
			return false
		end
		local floorThisSet = D.depth % 5
		--chance is floors left / scrolls left
		return Random.Int(5 - floorThisSet) < souLeftThisSet
	end
	D.asNeeded = function(): boolean
		--1 AS each floor set
		local asLeftThisSet = 1 - (LD.ARCANE_STYLI.count - D.depth // 5)
		if asLeftThisSet <= 0 then
			return false
		end
		local floorThisSet = D.depth % 5
		--chance is floors left / scrolls left
		return Random.Int(5 - floorThisSet) < asLeftThisSet
	end
	D.enchStoneNeeded = function(): boolean
		--1 enchantment stone, spawns on chapter 2 or 3
		if not LD.ENCH_STONE:dropped() then
			local region = 1 + D.depth // 5
			if region > 1 then
				local floorsVisited = D.depth - 5
				if floorsVisited > 4 then
					floorsVisited -= 1 --skip floor 10
				end
				return Random.Int(9 - floorsVisited) == 0 --1/8 chance each floor
			end
		end
		return false
	end
	D.intStoneNeeded = function(): boolean
		--one stone on floors 1-3
		return D.depth < 5 and not LD.INT_STONE:dropped() and Random.Int(4 - D.depth) == 0
	end
	D.trinketCataNeeded = function(): boolean
		--one trinket catalyst on floors 1-3
		return D.depth < 5 and not LD.TRINKET_CATA:dropped() and Random.Int(4 - D.depth) == 0
	end
	return D
end
local function limitedDrops(D: any, names: { string }, counts: { number })
	table.clear(D.LimitedDrops)
	for i, name in names do
		D.LimitedDrops[name] = {
			count = counts[i],
			dropped = function(self)
				return self.count ~= 0
			end,
			drop = function(self)
				self.count = 1
			end,
		}
	end
end

-- the concrete levels: TestLevel is LevelCoreOracle.TestLevel, SewerLevel a Level of that class
local TestLevel = Class.new("fake.TestLevel", Level)
function TestLevel:init()
	Level.init(self)
	self.buildMap = nil
	self.buildW, self.buildH = 0, 0
	self.failFirst = 0
	self.attempts = 0
	self.probes = {}
end
function TestLevel:build(): boolean
	self.attempts += 1
	table.insert(self.probes, J.Random.Int())
	if self.buildMap ~= nil then
		self:setSize(self.buildW, self.buildH)
		for i, t in self.buildMap do
			self.map[i - 1] = t
		end
	end
	return self.attempts > self.failFirst
end
function TestLevel:createMobs()
	table.insert(self.probes, J.Random.Int())
end
function TestLevel:createItems()
	table.insert(self.probes, J.Random.Int())
end
function TestLevel:drop(item: any, cell: number): any
	local heap = Level.drop(self, item, cell)
	if heap.sprite == nil then
		heap.sprite = NO_SPRITE
	end
	return heap
end

local SewerLevel = Class.new("fake.levels.SewerLevel", Level)
function SewerLevel:build(): boolean
	return true
end
-- the original's SewerLevel.buildFlagMaps (SewerLevel.java:186-193): barrels burn
function SewerLevel:buildFlagMaps()
	Level.buildFlagMaps(self)
	for i = 0, self:length() - 1 do
		if self.map[i] == Terrain.REGION_DECO or self.map[i] == Terrain.REGION_DECO_ALT then
			self.flamable[i] = true
		end
	end
end
function SewerLevel:createMobs() end
function SewerLevel:createItems() end

local Room = Class.new("fake.levels.rooms.Room", J.Rect)
function Room:init()
	J.Rect.init(self)
	self.connected = Class.make(J.LinkedHashMap)
end
function Room:width(): number
	return J.Rect.width(self) + 1
end
function Room:height(): number
	return J.Rect.height(self) + 1
end

local function item(name: string): any
	return itemClass(name)
end

local DUNGEON = makeDungeon()

-- Level names WandOfRegrowth.Lotus and WandOfWarding.Ward; those wands are ported, so load them
-- while J still holds the real classes (they extend NPC, which extends Char, faked below)
do
	local _ = J.WandOfRegrowth
	local _ = J.WandOfWarding
end

local FAKES = {
	-- for Messages' static initializer, if this spec is the first to load it
	SPDSettings = {
		language = function()
			return J.Languages.ENGLISH
		end,
	},
	Dungeon = DUNGEON,
	Challenges = Challenges,
	Painter = {
		-- Painter.set(Level level, int cell, int value)
		set = function(level: any, cell: number, value: number)
			level.map[cell] = value
		end,
	},
	Heap = Heap,
	Char = Char,
	Generator = Generator,
	PetrifiedSeed = PetrifiedSeed,
	MossyClump = noOverride,
	TrapMechanism = noOverride,
	DimensionalSundial = DimensionalSundial,
	Statistics = { amuletObtained = false },
	Dewdrop = itemClass("items.Dewdrop", true, true),
	SewerLevel = SewerLevel,
	Room = Room,
	ShatteredPixelDungeon = {
		v3_1_1 = 850,
		scene = function()
			return nil
		end,
	},
	PotionOfStrength = item("items.potions.PotionOfStrength"),
	ScrollOfUpgrade = item("items.scrolls.ScrollOfUpgrade"),
	Stylus = item("items.Stylus"),
	StoneOfEnchantment = item("items.stones.StoneOfEnchantment"),
	StoneOfIntuition = item("items.stones.StoneOfIntuition"),
	TrinketCatalyst = item("items.trinkets.TrinketCatalyst"),
}

-- the containers Level.create makes before each build()
local function fresh(level: any): any
	level.transitions = Class.make(J.ArrayList)
	level.mobs = Class.make(J.HashSet)
	level.heaps = Class.make(J.SparseArray)
	level.blobs = Class.make(J.HashMap)
	level.plants = Class.make(J.SparseArray)
	level.traps = Class.make(J.SparseArray)
	level.customTiles = Class.make(J.ArrayList)
	level.customTerrain = Class.make(J.ArrayList)
	level.customWalls = Class.make(J.ArrayList)
	return level
end

local function levelWith(cls: any, w: number, h: number, map: { number }): any
	local level = fresh(Class.make(cls))
	level:setSize(w, h)
	for i, t in map do
		level.map[i - 1] = t
	end
	level:buildFlagMaps()
	level:cleanWalls()
	return level
end

local function trapList(level: any): { any }
	local out = {}
	for _, t in level.traps:valueList() do
		table.insert(out, { pos = t.pos, class = nameOf(t), visible = t.visible, active = t.active })
	end
	return out
end

local function plantList(level: any): { any }
	local out = {}
	for _, p in level.plants:valueList() do
		table.insert(out, { pos = p.pos, class = nameOf(p) })
	end
	return out
end

-- the original's item class as this spec names it: Generator's items by kind
local function kindOf(name: string): string
	if string.find(name, "%$Seed$") then
		return "Generator:SEED"
	elseif name == "items.food.Food" or name == "items.food.Pasty" or name == "items.food.MysteryMeat" then
		return "Generator:FOOD"
	end
	return name
end

local function heapList(level: any): { any }
	local out = {}
	for _, h in level.heaps:valueList() do
		local items = {}
		for _, i in h.items do
			table.insert(items, nameOf(i))
		end
		table.insert(out, { pos = h.pos, type = h.type:name(), seen = h.seen, items = items })
	end
	return out
end

local function sameHeaps(got: { any }, want: { any }, label: string)
	eq(#got, #want, label .. ": heaps")
	for i, w in want do
		local g = got[i]
		eq(g.pos, w.pos, label .. ": heap " .. i .. " cell")
		eq(g.type, w.type, label .. ": heap " .. i .. " type")
		eq(g.seen, w.seen, label .. ": heap " .. i .. " seen")
		eq(#g.items, #w.items, label .. ": heap " .. i .. " items")
		for n, name in w.items do
			eq(g.items[n], kindOf(name), label .. ": heap " .. i .. " item " .. n)
		end
	end
end

local function run(fn: () -> ())
	-- the hero extends Char, which this spec fakes: it loads first, on the real Char, as a module
	-- first loaded while a fake stands in for its superclass would keep the fake (the features ask
	-- J.opt("Hero") about whoever enters a cell)
	if J.has("Hero") then
		local _ = J.Hero
	end
	faking(FAKES, function()
		J.Actor.clear()
		DUNGEON.level = nil
		DUNGEON.hero = nil
		DUNGEON.depth = 1
		DUNGEON.branch = 0
		fn()
	end)
end

local function transitionFields(t: any): any
	local b = Class.make(J.Bundle)
	t:storeInBundle(b)
	return {
		left = t.left,
		top = t.top,
		right = t.right,
		bottom = t.bottom,
		cell = t:cell(),
		type = if t.type ~= nil then t.type:name() else nil,
		destDepth = t.destDepth,
		destBranch = t.destBranch,
		destType = if t.destType ~= nil then t.destType:name() else nil,
		width = t:width(),
		height = t:height(),
		bundle = serde.decode("json", b:toString()),
	}
end

local function sameTransition(t: any, want: any, label: string)
	local got = transitionFields(t)
	for _, k in
		{ "left", "top", "right", "bottom", "cell", "type", "destDepth", "destBranch", "destType", "width", "height" }
	do
		eq(got[k], want[k], label .. " " .. k)
	end
	check(deepEq(got.bundle, serde.decode("json", want.bundle)), label .. ": the bundle differs from the original's")
end

local Type = J.LevelTransition.Type

return {
	["Terrain's flags and discover are the original's"] = function()
		local t = FIXTURE.terrain
		for i = 0, 255 do
			eq(Terrain.flags[i], t.flags[i + 1], "flags[" .. i .. "]")
			eq(Terrain.discover(i), t.discover[i + 1], "discover(" .. i .. ")")
		end
	end,

	["buildFlagMaps and cleanWalls give the original's arrays"] = function()
		run(function()
			for n, c in FIXTURE.flagMaps do
				local level = levelWith(TestLevel, c.w, c.h, c.input)
				sameArrays(level, c, "map " .. n .. " (" .. c.w .. "x" .. c.h .. ")")
			end
		end)
	end,

	["set updates the cell's flags, open space and traps as the original does"] = function()
		run(function()
			for n, c in FIXTURE.set do
				local level = levelWith(if c.sewer then SewerLevel else TestLevel, c.w, c.h, c.input)
				DUNGEON.level = level
				for _, cell in c.traps0 do
					level:setTrap(newTrap(cell), cell)
				end
				for _, op in c.ops do
					if op[3] then
						Level.set(op[1], op[2], level)
					else
						Level.set(op[1], op[2])
					end
				end
				local label = "set " .. n .. (if c.sewer then " (sewer)" else "")
				sameArrays(level, c, label)
				check(deepEq(trapList(level), c.traps), label .. ": traps differ")
			end
		end)
	end,

	["discover opens secret doors and reveals hidden traps"] = function()
		run(function()
			for n, c in FIXTURE.discover do
				local level = levelWith(TestLevel, c.w, c.h, c.input)
				DUNGEON.level = level
				for _, t in c.traps0 do
					local trap = level:setTrap(newTrap(t[1]), t[1])
					if t[2] then
						trap:reveal()
					else
						trap:hide()
					end
				end
				for _, cell in c.cells do
					level:discover(cell)
				end
				sameArrays(level, c, "discover " .. n)
				check(deepEq(trapList(level), c.traps), "discover " .. n .. ": traps differ")
			end
		end)
	end,

	["drop puts items in heaps, chasms and around chests as the original does"] = function()
		run(function()
			for n, c in FIXTURE.drop do
				local label = "drop " .. n
				local level = levelWith(TestLevel, c.w, c.h, c.input)
				DUNGEON.level = if c.dungeonLevel == "self"
					then level
					elseif c.dungeonLevel == "other" then Class.make(TestLevel)
					else nil
				local fov = fromBools(c.heroFOV)
				for i = 0, fov.length - 1 do
					level.heroFOV[i] = fov[i]
				end
				DUNGEON.depth = c.depth
				DUNGEON.droppedItems = Class.make(J.SparseArray)
				for _, chest in c.chests do
					local heap = level:drop(newItem(chest[2]), chest[1])
					heap.type = Heap.Type[chest[3]]
				end
				local items = {}
				for i = 0, #c.ops - 1 do
					items[i + 1] = newItem(i + n - 1)
				end
				J.Random.pushGenerator(c.seed)
				for i, op in c.ops do
					eq(nameOf(items[i]), op[2], label .. ": item " .. i)
					local heap = level:drop(items[i], op[1])
					eq(heap.pos, op[3], label .. ": the heap item " .. i .. " went to")
				end
				local probes = probe()
				J.Random.popGenerator()
				sameProbes(probes, c.probes, label)
				sameHeaps(heapList(level), c.heaps, label)
				local chasm = {}
				local dropped = DUNGEON.droppedItems:get(DUNGEON.depth + 1)
				if dropped ~= nil then
					for _, it in dropped do
						table.insert(chasm, nameOf(it))
					end
				end
				check(deepEq(chasm, c.chasm), label .. ": items that fell differ")
			end
		end)
	end,

	["plant grows grass, withers and replaces plants as the original does"] = function()
		run(function()
			for n, c in FIXTURE.plant do
				local label = "plant " .. n
				local level = levelWith(SewerLevel, c.w, c.h, c.input)
				DUNGEON.level = level
				local seeds = {}
				for i = 1, 4 do
					seeds[i] = newSeed(i - 1)
					eq(nameOf(seeds[i]), c.seeds[i], label .. ": seed " .. i)
				end
				J.Random.pushGenerator(c.seed)
				for i, op in c.ops do
					local p = level:plant(seeds[op[2] + 1], op[1])
					eq(if p == nil then "null" else nameOf(p), op[3], label .. ": plant " .. i)
				end
				local probes = probe()
				J.Random.popGenerator()
				sameProbes(probes, c.probes, label)
				sameArrays(level, c, label)
				check(deepEq(plantList(level), c.plants), label .. ": plants differ")
			end
		end)
	end,

	["setTrap, disarmTrap and uproot keep the original's bookkeeping"] = function()
		run(function()
			for n, c in FIXTURE.traps do
				local label = "traps " .. n
				local level = levelWith(TestLevel, c.w, c.h, c.input)
				DUNGEON.level = level
				for i, op in c.ops do
					if op[1] == "setTrap" then
						local t = level:setTrap(newTrap(i - 1), op[2])
						eq(nameOf(t), op[3], label .. ": trap " .. i)
					elseif op[1] == "disarmTrap" then
						level:disarmTrap(op[2])
					elseif op[1] == "plant" then
						local s = newSeed(i - 1)
						eq(nameOf(s), op[3], label .. ": seed " .. i)
						level:plant(s, op[2])
					else
						level:uproot(op[2])
					end
				end
				sameArrays(level, c, label)
				check(deepEq(trapList(level), c.traps), label .. ": traps differ")
				check(deepEq(plantList(level), c.plants), label .. ": plants differ")
			end
		end)
	end,

	["Patch.generate gives the original's patches"] = function()
		local Random = J.Random
		for n, c in FIXTURE.patch do
			Random.pushGenerator(c.seed)
			local r = J.Patch.generate(c.w, c.h, c.fill, c.clustering, c.force)
			local probes = probe()
			Random.popGenerator()
			local label = string.format("patch %d (%dx%d fill %s x%d)", n, c.w, c.h, tostring(c.fill), c.clustering)
			eq(bools(r), c.result, label)
			sameProbes(probes, c.probes, label)
		end
	end,

	["Maze.generate gives the original's mazes"] = function()
		run(function()
			local Random = J.Random
			local Maze = J.Maze
			for n, c in FIXTURE.maze do
				local label = "maze " .. n .. " (" .. c.kind .. ")"
				Maze.allowDiagonals = c.allowDiagonals
				Random.pushGenerator(c.seed)
				local m
				if c.kind == "array" then
					local w, h = #c.start, #c.start[1]
					local start = JArray.new2(w, h, false)
					for x = 0, w - 1 do
						for y = 0, h - 1 do
							start[x][y] = string.sub(c.start[x + 1], y + 1, y + 1) == "1"
						end
					end
					m = Maze.generate(start)
				elseif c.kind == "terrain" then
					local r = Class.make(J.Rect, c.rect[1], c.rect[2], c.rect[3], c.rect[4])
					m = Maze.generate(r, JArray.from(c.terrain), c.width, Terrain.WALL)
				else
					local room = Class.make(Room)
					room:set(c.rect[1], c.rect[2], c.rect[3], c.rect[4])
					for _, d in c.doors do
						room.connected:put(Class.make(Room), Class.make(J.Point, d[1], d[2]))
					end
					m = Maze.generate(room)
				end
				local probes = probe()
				Random.popGenerator()
				eq(m.length, #c.maze, label .. " width")
				for x = 0, m.length - 1 do
					eq(bools(m[x]), c.maze[x + 1], label .. " column " .. x)
				end
				sameProbes(probes, c.probes, label)
			end
			Maze.allowDiagonals = false
		end)
	end,

	["LevelTransition and the level's transitions are the original's"] = function()
		run(function()
			local t = FIXTURE.transitions
			local level = fresh(Class.make(TestLevel))
			level:setSize(11, 9)
			DUNGEON.level = level
			DUNGEON.depth = 3
			DUNGEON.branch = 0
			local LevelTransition = J.LevelTransition
			local made = {}
			for i, typ in Type.values() do
				made[i + 1] = Class.make(LevelTransition, level, 12 + 7 * i, typ)
			end
			DUNGEON.branch = 1
			table.insert(made, Class.make(LevelTransition, level, 30, Type.REGULAR_EXIT))
			DUNGEON.branch = 0
			table.insert(made, Class.make(LevelTransition, level, 40, Type.BRANCH_EXIT, 7, 2, nil))
			table.insert(made, Class.make(LevelTransition, level, 41, Type.BRANCH_ENTRANCE, 2, 1, Type.BRANCH_EXIT))
			eq(#made, #t.made, "transitions made")
			for i, tr in made do
				sameTransition(tr, t.made[i], "transition " .. i)
			end

			local wide = Class.make(LevelTransition, level, 25, Type.REGULAR_EXIT)
			wide:set(2, 1, 6, 4)
			sameTransition(wide, t.wide, "wide")
			local inside = {}
			for i = 0, level:length() - 1 do
				inside[i + 1] = if wide:inside(i) then "1" else "0"
			end
			eq(table.concat(inside), t.inside, "inside(cell)")

			local Random = J.Random
			Random.pushGenerator(12345)
			local c = 0
			for _, r in
				{
					{ 0, 0, 0, 0 },
					{ 0, 0, 1, 0 },
					{ 0, 0, 0, 1 },
					{ 1, 1, 2, 2 },
					{ 1, 1, 4, 3 },
					{ -3, -2, 2, 3 },
					{ -4, -4, -1, -2 },
					{ 2, 3, 7, 3 },
					{ 5, 0, 8, 7 },
				}
			do
				local tr = Class.make(LevelTransition, level, 0, Type.SURFACE)
				tr:set(r[1], r[2], r[3], r[4])
				for _ = 1, 4 do
					c += 1
					local p = tr:center()
					local want = t.centers[c]
					check(want[1] == r[1] and want[4] == r[4], "center: the same rect")
					eq(p.x .. "," .. p.y, want[5] .. "," .. want[6], "center of " .. table.concat(r, ","))
				end
			end
			sameProbes(probe(), t.centerProbes, "center()")
			Random.popGenerator()

			for n, l in t.lists do
				local label = "transition list " .. n
				level.transitions = Class.make(J.ArrayList)
				for i, entry in l.list do
					local tr = Class.make(LevelTransition, level, entry[2], Type.valueOf(entry[1]))
					if i == 2 then
						tr:set(tr.left, tr.top, tr.right + 1, tr.bottom + 1)
					end
					eq(
						tr.left .. "," .. tr.top .. "," .. tr.right .. "," .. tr.bottom,
						table.concat(entry, ",", 3),
						label
					)
					level.transitions:add(tr)
				end
				eq(level:entrance(), l.entrance, label .. " entrance()")
				eq(level:exit(), l.exit, label .. " exit()")
				local g = level:getTransition(nil)
				eq(
					if g == nil then -1 else level.transitions:indexOf(g),
					l.byType["null"],
					label .. " getTransition(null)"
				)
				for _, typ in Type.values() do
					g = level:getTransition(typ)
					eq(
						if g == nil then -1 else level.transitions:indexOf(g),
						l.byType[typ:name()],
						label .. " getTransition(" .. typ:name() .. ")"
					)
				end
				for i = 0, level:length() - 1 do
					g = level:getTransition(i)
					eq(
						if g == nil then -1 else level.transitions:indexOf(g),
						l.byCell[i + 1],
						label .. " getTransition(" .. i .. ")"
					)
				end
			end
		end)
	end,

	["Level's helpers, text and random cells are the original's"] = function()
		run(function()
			local m = FIXTURE.misc
			local level = levelWith(TestLevel, m.w, m.h, m.input)
			local Jm = J.Jm
			for _, d in m.distance do
				eq(level:distance(d[1], d[2]), d[3], "distance")
				eq(level:adjacent(d[1], d[2]), d[4], "adjacent")
				eq(level:trueDistance(d[1], d[2]), Jm.f32(d[5]), "trueDistance")
			end
			local inside = {}
			for tile = -20, level:length() + 19 do
				table.insert(inside, if level:insideMap(tile) then "1" else "0")
			end
			eq(table.concat(inside), m.insideMap, "insideMap")
			for i = 0, level:length() - 1 do
				local p = level:cellToPoint(i)
				local want = m.cellToPoint[i + 1]
				eq(
					p.x .. "," .. p.y .. "," .. level:pointToCell(p),
					table.concat(want, ","),
					"cellToPoint(" .. i .. ")"
				)
			end
			local invalid = {}
			for t = 0, 39 do
				table.insert(invalid, if level:invalidHeroPos(t + m.w) then "1" else "0")
			end
			eq(table.concat(invalid), m.invalidHeroPos, "invalidHeroPos")
			for t = 0, 40 do
				eq(level:tileName(t), m.tileName[t + 1], "tileName(" .. t .. ")")
				eq(level:tileDesc(t), m.tileDesc[t + 1], "tileDesc(" .. t .. ")")
			end
			for i, f in Level.Feeling.values() do
				local want = m.feelings[i + 1]
				eq(f:name(), want.name, "feeling")
				eq(f:title(), want.title, f:name() .. " title")
				eq(f:desc(), want.desc, f:name() .. " desc")
				level.feeling = f
				eq(level:tunnelTile(), want.tunnelTile, f:name() .. " tunnelTile")
				local sized = fresh(Class.make(TestLevel))
				sized.feeling = f
				sized:setSize(4, 3)
				eq(sized.map[0], want.fill, f:name() .. " setSize fill")
			end
			level.feeling = Level.Feeling.NONE
			eq(level:mobLimit(), m.mobLimit, "mobLimit")
			eq(level:levelExplorePercent(3), m.levelExplorePercent, "levelExplorePercent")
			eq(level.viewDistance, m.viewDistance, "viewDistance")
			eq(level.color1, m.color1, "color1")
			eq(level.color2, m.color2, "color2")
			eq(level:tilesTex(), m.tilesTex, "tilesTex")
			eq(level:waterTex(), m.waterTex, "waterTex")

			DUNGEON.level = level
			DUNGEON.depth = 1
			eq(level:respawnCooldown(), m.respawnCooldown, "respawnCooldown")
			level.feeling = Level.Feeling.DARK
			eq(level:respawnCooldown(), m.respawnCooldownDark, "respawnCooldown on a dark level")
			level.feeling = Level.Feeling.NONE

			local fov = fromBools(m.heroFOV)
			for i = 0, fov.length - 1 do
				level.heroFOV[i] = fov[i]
			end
			for _, cell in m.trapCells do
				level:setTrap(newTrap(0), cell)
			end
			local Random = J.Random
			Random.pushGenerator(31337)
			for n, want in m.cells do
				local got = { level:randomRespawnCell(nil), level:randomDestination(nil), level:fallCell(n % 2 == 1) }
				eq(table.concat(got, ","), table.concat(want, ","), "random cells " .. n)
			end
			DUNGEON.level = nil
			for n, want in m.cellsNotCurrent do
				eq(level:randomRespawnCell(nil), want, "randomRespawnCell off the current level " .. n)
			end
			sameProbes(probe(), m.cellsProbes, "random cells")
			Random.popGenerator()

			Random.pushGenerator(4242)
			for k = 0, 2 do
				local l = Class.make(TestLevel)
				local want = m.prizes[k + 1]
				local pool = {}
				for n = 0, 5 + k do
					local it = newItem(n * 3 + k)
					l:addItemToSpawn(it)
					table.insert(pool, nameOf(it))
				end
				if k == 1 then
					l:addItemToSpawn(Class.make(FAKES.TrinketCatalyst))
					table.insert(pool, "items.trinkets.TrinketCatalyst")
				end
				l:addItemToSpawn(nil)
				check(deepEq(pool, want.pool), "prize pool " .. k)
				local got = {
					nameOf(l:findPrizeItem(itemClass("items.weapon.melee.Dagger"))) or "null",
					nameOf(l:findPrizeItem(Armor)) or "null",
				}
				for _ = 1, 12 do
					table.insert(got, nameOf(l:findPrizeItem()) or "null")
				end
				for i, w in want.got do
					eq(got[i], if w == nil then "null" else w, "prize " .. k .. "/" .. i)
				end
			end
			sameProbes(probe(), m.prizeProbes, "findPrizeItem")
			Random.popGenerator()
		end)
	end,

	["HighGrass.trample turns grass and drops seeds and dew as the original does"] = function()
		run(function()
			for n, c in FIXTURE.trample do
				local label = "trample " .. n .. " (" .. c.feeling .. ")"
				local level = levelWith(TestLevel, c.w, c.h, c.input)
				level.feeling = Level.Feeling.valueOf(c.feeling)
				DUNGEON.level = level
				J.Random.pushGenerator(c.seed)
				for _, cell in c.ops do
					J.HighGrass.trample(level, cell)
				end
				local probes = probe()
				J.Random.popGenerator()
				sameProbes(probes, c.probes, label)
				sameArrays(level, c, label)
				sameHeaps(heapList(level), c.heaps, label)
			end
		end)
	end,

	["storeInBundle writes the original's bundle and restoreFromBundle reads it back"] = function()
		run(function()
			local Game = J.Game
			local versionCode = Game.versionCode
			Game.versionCode = FIXTURE.versionCode
			local ok, err = pcall(function()
				for n, c in FIXTURE.save do
					local label = "save " .. n
					local level = levelWith(TestLevel, c.w, c.h, c.input)
					DUNGEON.level = level
					DUNGEON.depth = 4
					level.visited = fromBools(c.visited)
					level.mapped = fromBools(c.mapped)
					local LevelTransition = J.LevelTransition
					level.transitions = Class.make(J.ArrayList)
					level.transitions:add(Class.make(LevelTransition, level, c.w + 2, Type.REGULAR_ENTRANCE))
					level.transitions:add(Class.make(LevelTransition, level, 2 * c.w + 5, Type.REGULAR_EXIT))
					if n == 2 then
						level.transitions:add(
							Class.make(LevelTransition, level, 3 * c.w + 3, Type.BRANCH_EXIT, 7, 1, nil)
						)
					end
					level.locked = c.locked
					level.feeling = Level.Feeling.valueOf(c.feeling)
					local bundle = Class.make(J.Bundle)
					level:storeInBundle(bundle)
					local got = serde.decode("json", bundle:toString())
					local want = serde.decode("json", c.bundle)
					for k, v in want do
						check(deepEq(got[k], v), label .. ": " .. k .. " differs from the original's")
					end
					for k in got do
						check(want[k] ~= nil, label .. ": " .. k .. " is not in the original's bundle")
					end

					-- the original's bundle, restored by the port
					local back = Class.make(TestLevel)
					back:restoreFromBundle(J.Bundle.read(c.bundle))
					local r = c.restored
					sameArrays(back, r, label .. " restored")
					eq(bools(back.visited), r.visited, label .. " visited")
					eq(bools(back.mapped), r.mapped, label .. " mapped")
					for _, k in { "width", "height", "length", "entrance", "exit" } do
						eq(back[k](back), r[k], label .. " " .. k)
					end
					eq(back.version, r.version, label .. " version")
					eq(back.locked, r.locked, label .. " locked")
					eq(back.feeling:name(), r.feeling, label .. " feeling")
					eq(back.viewDistance, r.viewDistance, label .. " viewDistance")
					eq(back.transitions:size(), #r.transitions, label .. " transitions")
					for i, tr in back.transitions do
						sameTransition(tr, r.transitions[i + 1], label .. " transition " .. i)
					end
				end
			end)
			Game.versionCode = versionCode
			if not ok then
				error(err, 0)
			end
		end)
	end,

	["a level and its heaps, plants, traps, mobs and blobs survive a save"] = function()
		-- bundlable stand-ins for the classes the level saves by name
		local function bundlable(name: string): any
			local cls = Class.new("fake.save." .. name)
			Class.implements(cls, J.Bundlable)
			function cls:init()
				self.pos = 0
			end
			function cls:storeInBundle(b: any)
				b:put("pos", self.pos)
			end
			function cls:restoreFromBundle(b: any)
				self.pos = b:getInt("pos")
			end
			function cls:isEmpty(): boolean
				return false
			end
			return cls
		end
		local SHeap, SPlant, STrap, SMob, SBlob =
			bundlable("Heap"), bundlable("Plant"), bundlable("Trap"), bundlable("Mob"), bundlable("Blob")
		function SBlob:onBuildFlagMaps(level: any)
			level.solid[self.pos] = true
		end
		run(function()
			local Game = J.Game
			local versionCode = Game.versionCode
			Game.versionCode = FIXTURE.versionCode
			local ok, err = pcall(function()
				local c = FIXTURE.flagMaps[5]
				local level = levelWith(TestLevel, c.w, c.h, c.input)
				DUNGEON.level = level
				level.feeling = Level.Feeling.TRAPS
				for i = 0, level:length() - 1 do
					level.visited[i] = i % 3 == 0
					level.mapped[i] = i % 5 == 0
				end
				level.transitions:add(Class.make(J.LevelTransition, level, c.w + 1, Type.SURFACE))
				for _, cell in { 14, 15, 30, 47 } do
					local h = Class.make(SHeap)
					h.pos = cell
					level.heaps:put(cell, h)
					local p = Class.make(SPlant)
					p.pos = cell + 1
					level.plants:put(cell + 1, p)
					local t = Class.make(STrap)
					t.pos = cell + 2
					level.traps:put(cell + 2, t)
					local m = Class.make(SMob)
					m.pos = cell + 3
					level.mobs:add(m)
				end
				local blob = Class.make(SBlob)
				blob.pos = 40
				level.blobs:put(SBlob, blob)
				level.mobsToSpawn:add(SMob)

				local text = J.Bundle.write((function()
					local b = Class.make(J.Bundle)
					level:storeInBundle(b)
					return b
				end)())
				local back = Class.make(TestLevel)
				back:restoreFromBundle(J.Bundle.read(text))

				level:buildFlagMaps()
				level:cleanWalls()
				sameInts(back.map, JArray.toList(level.map), "map")
				for _, f in FLAGS do
					eq(bools(back[f]), bools(level[f]), f)
				end
				eq(bools(back.visited), bools(level.visited), "visited")
				eq(bools(back.mapped), bools(level.mapped), "mapped")
				eq(back.feeling, Level.Feeling.TRAPS, "feeling")
				eq(back.solid[40], true, "the blob's onBuildFlagMaps ran on restore")
				local function keys(sparse: any): string
					local k = {}
					for key in sparse do
						table.insert(k, key)
					end
					return table.concat(k, ",")
				end
				eq(keys(back.heaps), keys(level.heaps), "heaps")
				eq(keys(back.plants), keys(level.plants), "plants")
				eq(keys(back.traps), keys(level.traps), "traps")
				eq(back.mobs:size(), 4, "mobs")
				eq(back.blobs:get(SBlob).pos, 40, "blob")
				eq(back.mobsToSpawn:get(0), SMob, "mobs to spawn")
				eq(back.transitions:get(0):cell(), c.w + 1, "transition")
				eq(back:entrance(), c.w + 1, "entrance")
			end)
			Game.versionCode = versionCode
			if not ok then
				error(err, 0)
			end
		end)
	end,

	["create draws, rolls the feeling and retries build as the original does"] = function()
		run(function()
			for n, c in FIXTURE.create do
				local label = string.format("create %d (seed %s, depth %d, branch %d)", n, c.seed, c.depth, c.branch)
				limitedDrops(DUNGEON, c.limitedDrops, c.before)
				DUNGEON.depth = c.depth
				DUNGEON.branch = c.branch
				DUNGEON.levelSeed = c.levelSeed
				local level = Class.make(TestLevel)
				level.buildW, level.buildH = c.w, c.h
				level.buildMap = c.input
				level.failFirst = c.failFirst
				level:create()
				eq(level.feeling:name(), c.feeling, label .. " feeling")
				eq(level.viewDistance, c.viewDistance, label .. " viewDistance")
				eq(level.attempts, c.attempts, label .. " build attempts")
				eq(#level.probes, #c.probes, label .. " probes")
				for i, p in c.probes do
					eq(level.probes[i], p, label .. " probe " .. i)
				end
				local spawn = {}
				for _, it in level.itemsToSpawn do
					table.insert(spawn, nameOf(it))
				end
				eq(#spawn, #c.itemsToSpawn, label .. " items to spawn")
				for i, name in c.itemsToSpawn do
					eq(spawn[i], kindOf(name), label .. " item to spawn " .. i)
				end
				for i, name in c.limitedDrops do
					eq(DUNGEON.LimitedDrops[name].count, c.after[i], label .. " " .. name)
				end
				eq(level.transitions:size(), c.transitions, label .. " transitions")
				sameArrays(level, c, label)
			end
		end)
	end,

	["a mob's field of view is the original's, sighted and blind"] = function()
		run(function()
			local Blindness = J.opt("Blindness")
			for n, c in FIXTURE.fov do
				local level = levelWith(TestLevel, c.w, c.h, c.input)
				DUNGEON.level = level
				local rat = {
					pos = 0,
					viewDistance = c.viewDistance,
					alignment = Char.Alignment.ENEMY,
				}
				function rat.buff(_self: any, cls: any): any
					if c.blind and cls == Blindness then
						return {}
					end
					return nil
				end
				function rat.buffs(_self: any, _cls: any): any
					return Class.make(J.ArrayList)
				end
				function rat.isAlive(_self: any): boolean
					return c.alive
				end
				for v, view in c.views do
					rat.pos = view[1]
					local fov = JArray.new(level:length(), false)
					level:updateFieldOfView(rat, fov)
					eq(bools(fov), view[2], "fov " .. n .. " view " .. v .. (if c.blind then " (blind)" else ""))
				end
			end
		end)
	end,

	["levels generate headless: with no scene up the view does nothing"] = function()
		run(function()
			local level = levelWith(TestLevel, 6, 5, table.create(30, Terrain.EMPTY))
			DUNGEON.level = level
			check(J.GameScene.scene == nil, "no scene is up")
			level:setTrap(newTrap(0), 8)
			level:uproot(8)
			J.Door.enter(9)
			eq(level.map[9], Terrain.OPEN_DOOR, "Door.enter opens the door")
			J.Door.leave(9)
			eq(level.map[9], Terrain.DOOR, "Door.leave shuts it when nothing stands there")
			level.heroFOV[9] = true
			J.Door.enter(9)
			eq(level.map[9], Terrain.OPEN_DOOR, "with the hero watching")
		end)
	end,
}
