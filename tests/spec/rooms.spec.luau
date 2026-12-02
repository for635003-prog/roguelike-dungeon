-- The rooms and builders (Room, StandardRoom, ConnectionRoom, SpecialRoom, SecretRoom, the entrance,
-- exit and sewer boss rooms, Builder, RegularBuilder, LoopBuilder, FigureEightBuilder) and the
-- build part of RegularLevel, SewerLevel and SewerBossLevel give the original's room layout.
--
-- Against the rooms mode of tools/oracle/levelgen (tests/fixtures/levels/rooms-seed-N.json, printed
-- from the compiled original at the line of RegularLevel.build() that hands the builder's rooms to
-- the painter): for every committed seed, floors 1 to 5 are made by the port's own Level.create and
-- build(), stopped where the oracle stops, and compared room by room: the shuffled input list, every
-- room's class, rect, size category, connections (in the LinkedHashMap's order) and neighbours (in
-- list order), and where the floor's generator stands (its draws and its 48-bit state). The run's
-- special and secret room queues and the lab room count after the floor are compared with the full
-- dump of the same seed (seed-N.json, whose run state before the floor is where each floor starts).
--
-- Against tools/oracle/RoomsOracle.java (tests/fixtures/rooms.json, bash tools/oracle/run-rooms.sh),
-- each over many more cases than those floors reach: Builder.angleBetweenPoints, findFreeSpace and
-- placeRoom; LoopBuilder's and FigureEightBuilder's targetAngle; every room class's size and
-- connection rules; the per-depth class tables; SpecialRoom's and SecretRoom's run and floor
-- queues. Each case replays the printed inputs under the printed seed and compares the results
-- and where the generator stands after (a probe of two Random.Int() draws).
--
-- Classes other packages own are faked in J for the run, as tests/spec/level_core.spec.luau does:
-- the fake Dungeon's drop checks and labRoomNeeded are the original's lines, Random draws included;
-- Generator's items are stand-ins that draw nothing (the original's draw from their own category
-- generators, never the level's); the trinkets give what they give with none held. The painter is
-- a fake SewerPainter that notes where the generator stands when it is made (painter() makes it
-- before nTraps() draws, and the oracle's breakpoint is on the line that calls painter()), takes
-- the rooms in paint() and stops the floor there.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Long = J.Long

local DIR = "tests/fixtures/levels"
local PREFIX = "com.shatteredpixel.shatteredpixeldungeon."
local TWO24 = 16777216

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

local function readJson(path: string): any
	return serde.decode("json", fs.readFile(path))
end

-- the committed rooms dumps, by seed text
local function roomsFixtures(): { [string]: any }
	local out = {}
	for _, name in fs.readDir(DIR) do
		local seed = string.match(name, "^rooms%-seed%-(.+)%.json$")
		if seed then
			out[seed] = readJson(DIR .. "/" .. name)
		end
	end
	return out
end

-- the original's class name without the package prefix, as the dumps write it
local function nameOf(cls: any): string
	return (string.gsub(Class.name(cls), "^" .. string.gsub(PREFIX, "%.", "%%."), ""))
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

local itemClasses: { [string]: any } = {}
local function itemClass(name: string): any
	local cls = itemClasses[name]
	if cls == nil then
		cls = Class.new("fake." .. name)
		itemClasses[name] = cls
	end
	return cls
end

-- Generator's items, by kind: the original's draw from their own generators, not the level's
local Generator = {
	Category = { FOOD = "FOOD" },
	random = function(cat: string): any
		return Class.make(itemClass("Generator:" .. cat))
	end,
}

local noOverride = {
	overrideNormalLevelChance = function()
		return 0
	end,
}

local Challenges = {
	DARKNESS = 64,
	NO_SCROLLS = 32,
}

-- Dungeon: what levelgen reads up to the builder, and the original's drop checks
-- (Dungeon.java:433-443 and 529-599)
local function makeDungeon(): any
	local D: any = {
		depth = 1,
		branch = 0,
		levelSeed = "0",
		LimitedDrops = {},
	}
	local LD = D.LimitedDrops
	D.isChallenged = function(_c: number): boolean
		return false
	end
	D.seedCurDepth = function(): (number, number)
		return Long.parse(D.levelSeed)
	end
	D.shopOnLevel = function(): boolean
		return D.depth == 6 or D.depth == 11 or D.depth == 16
	end
	D.bossLevel = function(depth: number?): boolean
		depth = depth or D.depth
		return depth == 5 or depth == 10 or depth == 15 or depth == 20 or depth == 25
	end
	D.posNeeded = function(): boolean
		--2 POS each floor set
		local posLeftThisSet = 2 - (LD.STRENGTH_POTIONS.count - (D.depth // 5) * 2)
		if posLeftThisSet <= 0 then
			return false
		end
		local floorThisSet = D.depth % 5
		--pos drops every two floors, (numbers 1-2, and 3-4) with a 50% chance for the earlier one each time.
		local targetPOSLeft = 2 - floorThisSet // 2
		if floorThisSet % 2 == 1 and J.Random.Int(2) == 0 then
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
		return J.Random.Int(5 - floorThisSet) < souLeftThisSet
	end
	D.asNeeded = function(): boolean
		--1 AS each floor set
		local asLeftThisSet = 1 - (LD.ARCANE_STYLI.count - D.depth // 5)
		if asLeftThisSet <= 0 then
			return false
		end
		local floorThisSet = D.depth % 5
		--chance is floors left / scrolls left
		return J.Random.Int(5 - floorThisSet) < asLeftThisSet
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
				return J.Random.Int(9 - floorsVisited) == 0 --1/8 chance each floor
			end
		end
		return false
	end
	D.intStoneNeeded = function(): boolean
		--one stone on floors 1-3
		return D.depth < 5 and not LD.INT_STONE:dropped() and J.Random.Int(4 - D.depth) == 0
	end
	D.trinketCataNeeded = function(): boolean
		--one trinket catalyst on floors 1-3
		return D.depth < 5 and not LD.TRINKET_CATA:dropped() and J.Random.Int(4 - D.depth) == 0
	end
	D.labRoomNeeded = function(): boolean
		--one laboratory each floor set, in floor 3 or 4, 1/2 chance each floor
		local region = 1 + D.depth // 5
		if region > LD.LAB_ROOM.count then
			local floorThisRegion = D.depth % 5
			if floorThisRegion >= 4 or (floorThisRegion == 3 and J.Random.Int(2) == 0) then
				return true
			end
		end
		return false
	end
	return D
end

-- Dungeon.LimitedDrops as a saved run holds them
local function limitedDrops(D: any, counts: { [string]: number })
	table.clear(D.LimitedDrops)
	for name, count in counts do
		D.LimitedDrops[name] = {
			count = count,
			dropped = function(self)
				return self.count ~= 0
			end,
			drop = function(self)
				self.count = 1
			end,
		}
	end
end

local DUNGEON = makeDungeon()

-- the painter: where the generator stands when it is made, and the builder's rooms in paint()
local STOP = setmetatable({}, {
	__tostring = function()
		return "the painter stopped the floor"
	end,
})
local painted: any = nil
local draws: { [any]: number } = {}
local SewerPainter = Class.new("fake.levels.painters.SewerPainter")
function SewerPainter:init()
	local g = J.Random._top()
	painted = { draws = draws[g] or 0, state = g.shi * TWO24 + g.slo }
end
function SewerPainter:setWater(_fill: number, _smoothness: number): any
	return self
end
function SewerPainter:setGrass(_fill: number, _smoothness: number): any
	return self
end
function SewerPainter:setTraps(_num: number, _classes: any, _chances: any): any
	return self
end
function SewerPainter:paint(_level: any, rooms: any): boolean
	painted.rooms = rooms
	error(STOP, 0)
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
	Generator = Generator,
	MossyClump = noOverride,
	TrapMechanism = noOverride,
	SewerPainter = SewerPainter,
	PotionOfStrength = itemClass("items.potions.PotionOfStrength"),
	ScrollOfUpgrade = itemClass("items.scrolls.ScrollOfUpgrade"),
	Stylus = itemClass("items.Stylus"),
	StoneOfEnchantment = itemClass("items.stones.StoneOfEnchantment"),
	StoneOfIntuition = itemClass("items.stones.StoneOfIntuition"),
	TrinketCatalyst = itemClass("items.trinkets.TrinketCatalyst"),
}

-- Runs fn while every call to next(bits) of a java.util.Random is counted per generator.
local function counting(fn: () -> ())
	local JRandom = J.Random.JRandom
	local next = JRandom.next
	table.clear(draws)
	JRandom.next = function(self, bits: number): number
		draws[self] = (draws[self] or 0) + 1
		return next(self, bits)
	end
	local ok, err = pcall(fn)
	JRandom.next = next
	if not ok then
		error(err, 0)
	end
end

-- ---------- the run's room queues ----------

-- the special and secret room queues of a saved run, as Dungeon.restoreGame gives them back
local function restoreQueues(run: any)
	local b = J.Bundle.read(serde.encode("json", {
		special_rooms = run.special_rooms,
		pit_needed = run.pit_needed,
		secret_rooms = run.secret_rooms,
		region_secrets = run.region_secrets,
	}))
	J.SpecialRoom.restoreRoomsFromBundle(b)
	J.SecretRoom.restoreRoomsFromBundle(b)
end

local function sameQueues(run: any, label: string)
	local b = Class.make(J.Bundle)
	J.SpecialRoom.storeRoomsInBundle(b)
	J.SecretRoom.storeRoomsInBundle(b)
	local specials = b:getClassArray("special_rooms")
	eq(specials.length, #run.special_rooms, label .. " special rooms")
	for i, name in run.special_rooms do
		eq(Class.name(specials[i - 1]), name, label .. " special room " .. i)
	end
	eq(b:getInt("pit_needed"), run.pit_needed, label .. " pit_needed")
	local secrets = b:getClassArray("secret_rooms")
	eq(secrets.length, #run.secret_rooms, label .. " secret rooms")
	for i, name in run.secret_rooms do
		eq(Class.name(secrets[i - 1]), name, label .. " secret room " .. i)
	end
	local regions = b:getIntArray("region_secrets")
	for i, n in run.region_secrets do
		eq(regions[i - 1], n, label .. " region_secrets " .. i)
	end
end

-- ---------- one floor ----------

-- Makes a floor with the port up to the builder's rooms: what the painter was handed, and the
-- input list after its shuffle.
local function buildFloor(floor: any, before: any): (any, any, any)
	DUNGEON.depth = floor.depth
	DUNGEON.branch = floor.branch
	DUNGEON.levelSeed = floor.levelSeed
	limitedDrops(DUNGEON, before.limited_drops)
	restoreQueues(before)

	local levelClass = J[string.match(floor.level, "([^%.]+)$")]
	local level = Class.make(levelClass)
	local input
	level.initRooms = function(self)
		input = levelClass.initRooms(self)
		return input
	end

	painted = nil
	local ok, err
	counting(function()
		ok, err = pcall(level.create, level)
	end)
	check(not ok and err == STOP, "the floor did not stop at the painter: " .. tostring(err))
	-- Level.create's generator is still pushed: the painter stopped it before its pop
	J.Random.popGenerator()
	return level, painted, input
end

local function indexOf(list: any, x: any): number
	for i = 0, list:size() - 1 do
		if rawequal(list:get(i), x) then
			return i
		end
	end
	return -1
end

local function compareFloor(level: any, got: any, input: any, want: any, label: string)
	eq(#want.builds, 1, label .. " builds in the dump (the painter never failed there)")
	local build = want.builds[1]
	eq(level.feeling:name(), want.feeling, label .. " feeling")

	local rooms = got.rooms
	eq(input:size(), #build.input, label .. " input rooms")
	for i, w in build.input do
		local r = input:get(i - 1)
		eq(nameOf(Class.of(r) :: any), w.class, label .. " input " .. i)
		eq(indexOf(rooms, r), w.out, label .. " input " .. i .. " in the rooms")
	end

	eq(rooms:size(), #build.rooms, label .. " rooms")
	for i, w in build.rooms do
		local r = rooms:get(i - 1)
		local at = label .. " room " .. (i - 1)
		eq(nameOf(Class.of(r) :: any), w.class, at .. " class")
		eq(r.left, w.left, at .. " left")
		eq(r.top, w.top, at .. " top")
		eq(r.right, w.right, at .. " right")
		eq(r.bottom, w.bottom, at .. " bottom")
		eq(if r.sizeCat then r.sizeCat:name() else nil, w.sizeCat, at .. " sizeCat")
		local n = 0
		for c, door in r.connected do
			n += 1
			local wc = w.connected[n]
			check(wc ~= nil, at .. " has more connections than the original's")
			eq(indexOf(rooms, c), wc[1], at .. " connection " .. n)
			eq(door, nil, at .. " door " .. n)
		end
		eq(n, #w.connected, at .. " connections")
		eq(r.neigbours:size(), #w.neighbours, at .. " neighbours")
		for k, wn in w.neighbours do
			eq(indexOf(rooms, r.neigbours:get(k - 1)), wn, at .. " neighbour " .. k)
		end
	end

	eq(got.draws, build.draws, label .. " draws of the floor's generator")
	eq(got.state, build.state, label .. " state of the floor's generator")
end

-- Every floor of a seed: the rooms dump and the run state of its full dump.
local function checkSeed(seed: string, rooms: any)
	local full = readJson(DIR .. "/seed-" .. seed .. ".json")
	eq(full.seed, rooms.seed, seed .. " full dump's seed")
	faking(FAKES, function()
		for d, floor in rooms.floors do
			local label = "seed " .. seed .. " floor " .. floor.depth
			local before = if d == 1 then full.init.run else full.floors[d - 1].run
			local level, got, input = buildFloor(floor, before)
			compareFloor(level, got, input, floor, label)
			local after = full.floors[d].run
			sameQueues(after, label)
			eq(DUNGEON.LimitedDrops.LAB_ROOM.count, after.limited_drops.LAB_ROOM, label .. " LAB_ROOM")
		end
	end)
end

local spec = {}

local ROOMS = roomsFixtures()

function spec.every_committed_seed_has_floors_1_to_5()
	local n = 0
	for seed, rooms in ROOMS do
		n += 1
		eq(#rooms.floors, 5, seed .. " floors")
		for d, floor in rooms.floors do
			eq(floor.depth, d, seed .. " floor " .. d)
		end
	end
	check(n >= 10, "fewer rooms dumps than committed: " .. n)
end

for seed, rooms in ROOMS do
	spec["the builder's rooms match the original, seed " .. seed] = function()
		checkSeed(seed, rooms)
	end
end

-- ---------- against RoomsOracle ----------

local UNIT = readJson("tests/fixtures/rooms.json")

-- a float the oracle printed as the double it widens to; Lune's JSON reader can land one ulp of
-- a double away from the digits, which rounding to float32 undoes
local function num(v: any): number
	if v == "NaN" then
		return 0 / 0
	elseif v == "Infinity" then
		return math.huge
	elseif v == "-Infinity" then
		return -math.huge
	end
	return J.Jm.f32(v)
end

local function sameNum(got: number, want: any, label: string)
	local w = num(want)
	if w ~= w then
		check(got ~= got, label .. ": got " .. tostring(got) .. ", want NaN")
	else
		eq(got, w, label)
	end
end

local function sameRect(r: any, want: { number }, label: string)
	check(
		r.left == want[1] and r.top == want[2] and r.right == want[3] and r.bottom == want[4],
		string.format(
			"%s: got [%d,%d,%d,%d], want [%d,%d,%d,%d]",
			label,
			r.left,
			r.top,
			r.right,
			r.bottom,
			want[1],
			want[2],
			want[3],
			want[4]
		)
	)
end

local function sameProbe(want: { number }, label: string)
	local Random = J.Random
	local a, b = Random.Int(), Random.Int()
	check(a == want[1] and b == want[2], label .. ": the generator is not where the original's is")
end

-- a room of a class the oracle names, made as `new X()` is
local function make(name: string): any
	return Class.make(J[string.match(name, "([^%.]+)$")])
end

-- under the case's seed, as the oracle runs each case
local function seeded(seed: number, fn: () -> ())
	local Random = J.Random
	Random.pushGenerator(seed)
	local ok, err = pcall(fn)
	Random.popGenerator()
	if not ok then
		error(err, 0)
	end
end

local function scattered(rects: { { number } }): any
	local rooms = Class.make(J.ArrayList)
	for _, rect in rects do
		local r = Class.make(J.EmptyRoom)
		r:set(rect[1], rect[2], rect[3], rect[4])
		rooms:add(r)
	end
	return rooms
end

function spec.angle_between_points_matches_the_original()
	local Builder, PointF = J.Builder, J.PointF
	for i, c in UNIT.angles do
		local from = Class.make(PointF, num(c[1]), num(c[2]))
		local to = Class.make(PointF, num(c[3]), num(c[4]))
		sameNum(Builder.angleBetweenPoints(from, to), c[5], "angles " .. i)
	end
end

function spec.loop_target_angles_match_the_original()
	for i, c in UNIT.targetAngles do
		local cls = if c[1] == "loop" then J.LoopBuilder else J.FigureEightBuilder
		local b = Class.make(cls):setLoopShape(c[2], num(c[3]), num(c[4]))
		local n = c[5]
		for k = 1, n - 1 do
			sameNum(b:targetAngle(J.Jm.f32(k / n)), c[6][k], "targetAngles " .. i .. " at " .. k)
		end
	end
end

function spec.find_free_space_matches_the_original()
	local Builder, Point = J.Builder, J.Point
	faking(FAKES, function()
		for i, c in UNIT.freeSpace do
			seeded(c[1], function()
				local rooms = scattered(c[2])
				local space = Builder.findFreeSpace(Class.make(Point, c[3], c[4]), rooms, c[5])
				sameRect(space, c[6], "freeSpace " .. i)
				sameProbe(c[7], "freeSpace " .. i)
			end)
		end
	end)
end

function spec.place_room_matches_the_original()
	local Builder = J.Builder
	faking(FAKES, function()
		for i, c in UNIT.placeRoom do
			local label = "placeRoom " .. i .. " (" .. c[6] .. " next to " .. c[2] .. ")"
			seeded(c[1], function()
				local prev = make(c[2])
				prev:set(c[3][1], c[3][2], c[3][3], c[3][4])
				local collision = scattered(c[4])
				collision:add(c[5], prev)
				local next = make(c[6])
				local result = Builder.placeRoom(collision, prev, next, num(c[7]))
				sameNum(result, c[8], label .. " angle")
				sameRect(next, c[9], label .. " rect")
				eq(next.connected:size(), c[10], label .. " connections")
				eq(if prev.connected:containsKey(next) then 1 else 0, c[11], label .. " connected")
				eq(next.neigbours:size(), c[12], label .. " neighbours of the next room")
				eq(prev.neigbours:size(), c[13], label .. " neighbours of the previous room")
				sameProbe(c[14], label)
			end)
		end
	end)
end

function spec.room_rules_match_the_original()
	local Room, StandardRoom = J.Room, J.StandardRoom
	faking(FAKES, function()
		for i, c in UNIT.rooms do
			local label = "rooms " .. i .. " " .. c[1]
			seeded(c[2], function()
				local r = make(c[1])
				eq(if Class.isA(r, StandardRoom) then r.sizeCat:name() else nil, c[3], label .. " sizeCat")
				eq(r:minWidth(), c[4], label .. " minWidth")
				eq(r:maxWidth(), c[5], label .. " maxWidth")
				eq(r:minHeight(), c[6], label .. " minHeight")
				eq(r:maxHeight(), c[7], label .. " maxHeight")
				eq(r:minConnections(Room.ALL), c[8], label .. " minConnections")
				eq(r:maxConnections(Room.ALL), c[9], label .. " maxConnections")
				eq(r:maxConnections(Room.LEFT), c[10], label .. " maxConnections(LEFT)")
				eq(if r:isEntrance() then 1 else 0, c[11], label .. " isEntrance")
				eq(if r:isExit() then 1 else 0, c[12], label .. " isExit")
				eq(if r:setSize() then 1 else 0, c[13], label .. " setSize")
				sameRect(r, c[14], label .. " rect")
				local at = 15
				if Class.isA(r, StandardRoom) then
					eq(r:sizeFactor(), c[15], label .. " sizeFactor")
					eq(r:connectionWeight(), c[16], label .. " connectionWeight")
					eq(r:mobSpawnWeight(), c[17], label .. " mobSpawnWeight")
					at = 18
				end
				sameProbe(c[at], label)
			end)
		end
	end)
end

function spec.room_tables_match_the_original()
	faking(FAKES, function()
		for _, c in UNIT.tables do
			local depth = c[1]
			local label = "tables depth " .. depth
			DUNGEON.depth = depth
			seeded(c[2], function()
				local got = c[3]
				local k = 0
				local function nextWant(): any
					k += 1
					return got[k]
				end
				if depth <= 5 then
					for _ = 1, 30 do
						local w = nextWant()
						local s = J.StandardRoom.createRoom()
						local set = s:setSizeCat(w[2])
						eq(nameOf(Class.of(s) :: any), w[1], label .. " standard " .. k)
						eq(if set then 1 else 0, w[3], label .. " setSizeCat " .. k)
						eq(s.sizeCat:name(), w[4], label .. " sizeCat " .. k)
					end
					for _ = 1, 15 do
						for _, create in { J.EntranceRoom.createEntrance, J.ExitRoom.createExit } do
							local w = nextWant()
							local r = create()
							eq(nameOf(Class.of(r) :: any), w[1], label .. " entrance/exit " .. k)
							eq(r.sizeCat:name(), w[2], label .. " entrance/exit sizeCat " .. k)
						end
					end
					for _ = 1, 6 do
						local w = nextWant()
						local g = J.GooBossRoom.randomGooRoom()
						eq(nameOf(Class.of(g) :: any), w[1], label .. " goo room " .. k)
						eq(g.sizeCat:name(), w[2], label .. " goo room sizeCat " .. k)
					end
				end
				for _ = 1, 15 do
					local w = nextWant()
					eq(nameOf(Class.of(J.ConnectionRoom.createRoom()) :: any), w[1], label .. " connection " .. k)
				end
				eq(k, #got, label .. " cases")
				sameProbe(c[4], label)
			end)
		end
	end)
end

local function sameNames(list: any, want: { string }, label: string)
	eq(list.length, #want, label .. " size")
	for i, name in want do
		eq(nameOf(list[i - 1]), name, label .. " " .. i)
	end
end

function spec.special_and_secret_queues_match_the_original()
	local SpecialRoom, SecretRoom = J.SpecialRoom, J.SecretRoom
	faking(FAKES, function()
		for _, run in UNIT.runs do
			local label = "run " .. run.seed
			seeded(run.seed, function()
				SpecialRoom.initForRun()
				SecretRoom.initForRun()
				local b = Class.make(J.Bundle)
				SpecialRoom.storeRoomsInBundle(b)
				SecretRoom.storeRoomsInBundle(b)
				sameNames(b:getClassArray("special_rooms"), run.specials, label .. " specials")
				sameNames(b:getClassArray("secret_rooms"), run.secrets, label .. " secrets")
				local regions = b:getIntArray("region_secrets")
				for i, n in run.regions do
					eq(regions[i - 1], n, label .. " region " .. i)
				end
				sameProbe(run.probe, label)

				limitedDrops(DUNGEON, { LAB_ROOM = 0 })
				for _, f in run.floors do
					local at = label .. " floor " .. f.depth
					DUNGEON.depth = f.depth
					local made = {}
					local specials = f.specials
					SpecialRoom.initForFloor()
					local k = 0
					while k < specials do
						local r = SpecialRoom.createRoom()
						if Class.isA(r, J.PitRoom) then
							specials += 1
						end
						table.insert(made, nameOf(Class.of(r) :: any))
						k += 1
					end
					local secrets = SecretRoom.secretsForFloor(f.depth)
					eq(secrets, f.secrets, at .. " secrets")
					for _ = 1, secrets do
						table.insert(made, nameOf(Class.of(SecretRoom.createRoom()) :: any))
					end
					eq(#made, #f.made, at .. " rooms made")
					for i, name in f.made do
						eq(made[i], name, at .. " room " .. i)
					end
					eq(DUNGEON.LimitedDrops.LAB_ROOM.count, f.lab, at .. " LAB_ROOM")
					local q = Class.make(J.Bundle)
					SpecialRoom.storeRoomsInBundle(q)
					SecretRoom.storeRoomsInBundle(q)
					eq(q:getInt("pit_needed"), f.pit, at .. " pit_needed")
					if f.queue then
						sameNames(q:getClassArray("special_rooms"), f.queue, at .. " special queue")
						sameNames(q:getClassArray("secret_rooms"), f.secretQueue, at .. " secret queue")
					end
					sameProbe(f.probe, at)
				end
			end)
		end
	end)
end

return spec
