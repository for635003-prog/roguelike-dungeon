-- The original's bare java.util.Collections.shuffle(list) in the ported code (issue #74), against the
-- original's own output (tests/fixtures/shuffle.txt, printed by tools/oracle/ShuffleOracle.java:
-- bash tools/oracle/run-shuffle.sh).
--
-- Mob.restoreAllies (Mob.java:1776) and Hero.reallyDie (Hero.java:2289) shuffle with Collections'
-- own static generator, never with watabou's Random (docs/PORTING.md section 4). Each case sets
-- that generator to new java.util.Random(31 * seed) on both sides (J.Collections.r here, by
-- reflection in the oracle), runs under Random.pushGenerator(seed), and compares where the allies
-- or the dropped items land, Collections' next nextInt(1000) and the game generator's next
-- Random.Int(1000). A shuffle that draws from the game generator moves all three.
--
-- The game is set up as hero.spec sets it up (Dungeon.init for a Warrior on an empty store), on
-- HeroOracle's 7x7 level with one more wall beside the hero, and with a Game instance and no scene.
-- The allies are compared in the order restoreAllies puts them back, which is the order holdAllies
-- took them from level.mobs: the original's HashSet of mobs walks in identity-hash order, so the
-- oracle prints them in the order it held them, and the port's walks in insertion order.
-- What the oracle cannot reach headless: a dropped heap's sprite. No scene is up to make one, so
-- reallyDie stops at the first `.sprite.drop(pos)` on both sides when the backpack holds
-- anything (the "kit" cases, after the first item has dropped); the "empty" cases empty the
-- backpack first and run reallyDie to its end.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

local lines: { { string } } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/shuffle.txt"), "[^\r\n]+") do
	if string.sub(line, 1, 1) ~= "#" then
		local w = {}
		for x in string.gmatch(line, "%S+") do
			table.insert(w, x)
		end
		table.insert(lines, w)
	end
end

local function tagged(tag: string): { { string } }
	local out = {}
	for _, w in lines do
		if w[1] == tag then
			table.insert(out, { table.unpack(w, 2) })
		end
	end
	return out
end

-- a new game, as hero.spec's setup() starts one
local function setup(seed: number): any
	local FileUtils = J.FileUtils
	FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	J.Game.versionCode = 932
	J.Game.realTime = 0
	local GamesInProgress = J.GamesInProgress
	GamesInProgress.curSlot = 1
	J.Badges.loadGlobal()
	J.Journal.loadGlobal()
	GamesInProgress.selectedClass = J.HeroClass.WARRIOR
	-- not ported: Ring.initGems and the quests' resets (as in hero.spec)
	local quest = { Quest = { reset = function() end } }
	local stand = { Ring = { initGems = function() end }, Ghost = quest, Wandmaker = quest, Blacksmith = quest }
	stand.Imp = quest
	for name, v in stand do
		if not J.has(name) then
			rawset(J, name, v)
		end
	end
	local Dungeon = J.Dungeon
	Dungeon.hero = nil
	Dungeon.daily, Dungeon.dailyReplay = false, false
	Dungeon.customSeedText = ""
	Dungeon.seed = seed
	J.Actor.fixTime()
	J.Mob.clearHeldAllies()
	Dungeon.init()
	return Dungeon.hero
end

local W, H, HERO, BLOCKED = 7, 7, 24, 25

-- the oracle's level(): walls around an empty 5x5 floor and on BLOCKED, no rooms
local function levelOf(): any
	local lv = Class.make(J.SewerLevel)
	lv.mobs = Class.make(J.HashSet)
	lv.heaps = Class.make(J.SparseArray)
	lv.blobs = Class.make(J.HashMap)
	lv.plants = Class.make(J.SparseArray)
	lv.traps = Class.make(J.SparseArray)
	lv.transitions = Class.make(J.ArrayList)
	lv:setSize(W, H)
	for i = 0, lv:length() - 1 do
		local x, y = i % W, i // W
		local wall = x == 0 or y == 0 or x == W - 1 or y == H - 1 or i == BLOCKED
		lv.map[i] = if wall then J.Terrain.WALL else J.Terrain.EMPTY
	end
	lv:buildFlagMaps()
	lv:cleanWalls()
	lv._rooms = Class.make(J.ArrayList)
	return lv
end

local function onLevel(): any
	local h = setup(1)
	J.Dungeon.level = levelOf()
	h.pos = HERO
	h.fieldOfView = J.JArray.new(J.Dungeon.level:length(), true)
	return h
end

local ALLY_CELLS = { 8, 12, 38 }

local game: any = nil

local tests = {}

tests["Mob.restoreAllies shuffles the cells with Collections' generator"] = function()
	game = J.Game.instance
	J.Game.instance = {}
	local Random = J.Random
	local cases = tagged("ALLIES")
	check(#cases == 24, "the fixture's ALLIES cases")
	for _, w in cases do
		local seed, n = tonumber(w[1]) :: number, tonumber(w[2]) :: number
		onLevel()
		local mobs = {}
		for i = 1, n do
			local r = Class.make(J.Rat)
			r.alignment = J.Char.Alignment.ALLY
			r.intelligentAlly = true
			r.pos = ALLY_CELLS[i]
			J.Dungeon.level.mobs:add(r)
			table.insert(mobs, r)
		end
		J.Mob.holdAllies(J.Dungeon.level)
		J.Collections.r = Random.JRandom.fromLong(J.Long.fromNumber(31 * seed))
		Random.pushGenerator(seed)
		local ok, err = pcall(function()
			J.Mob.restoreAllies(J.Dungeon.level, HERO)
		end)
		local next = if ok then Random.Int(1000) else -1
		Random.popGenerator()
		check(ok, `ALLIES {seed} {n}: {err}`)
		local pos = {}
		for _, m in mobs do
			table.insert(pos, `{m.pos}:{m.state == m.WANDERING}:{J.Dungeon.level.mobs:contains(m)}`)
		end
		local got = { table.concat(pos, ","), tostring(J.Collections.r:nextInt(1000)), tostring(next) }
		local want = { w[3], w[4], w[5] }
		check(
			table.concat(got, " ") == table.concat(want, " "),
			`ALLIES {seed} {n}: got {table.concat(got, " ")}, want {table.concat(want, " ")}`
		)
	end
end

tests["Hero.reallyDie drops the backpack on cells shuffled with Collections' generator"] = function()
	game = J.Game.instance
	J.Game.instance = {}
	local Random = J.Random
	local cases = tagged("DEATH")
	check(#cases == 16, "the fixture's DEATH cases")
	for _, w in cases do
		local seed, kind = tonumber(w[1]) :: number, w[2]
		local h = onLevel()
		if kind == "empty" then
			h.belongings.backpack.items:clear()
		end
		J.Collections.r = Random.JRandom.fromLong(J.Long.fromNumber(31 * seed))
		Random.pushGenerator(seed)
		local stop = "end"
		local ok, err = pcall(J.Hero.reallyDie, nil)
		if not ok and string.find(tostring(err), "attempt to index nil with 'drop'", 1, true) then
			-- the first dropped heap's missing sprite (see the header)
			ok, stop = true, "sprite"
		end
		local next = if ok then Random.Int(1000) else -1
		Random.popGenerator()
		check(ok, `DEATH {seed} {kind}: {err}`)
		local heaps = {}
		for cell = 0, J.Dungeon.level:length() - 1 do
			local heap = J.Dungeon.level.heaps:get(cell)
			if heap ~= nil then
				for _, i in heap.items do
					table.insert(heaps, `{cell}:{Class.simpleName(Class.of(i) :: any)}:{i:quantity()}`)
				end
			end
		end
		local got = {
			stop,
			if #heaps == 0 then "-" else table.concat(heaps, ","),
			tostring(h.belongings.backpack.items:size()),
			tostring(J.Collections.r:nextInt(1000)),
			tostring(next),
		}
		local want = { w[3], w[4], w[5], w[6], w[7] }
		check(
			table.concat(got, " ") == table.concat(want, " "),
			`DEATH {seed} {kind}: got {table.concat(got, " ")}, want {table.concat(want, " ")}`
		)
	end
end

tests.__cleanup = function()
	J.Game.instance = game
	J.Collections.r = nil
	J.Mob.clearHeldAllies()
	J.Random.resetGenerators()
end

return tests
