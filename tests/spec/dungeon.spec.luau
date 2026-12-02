-- Dungeon and the run's bookkeeping (Statistics, Challenges, QuickSlot, GamesInProgress,
-- SPDSettings over GameSettings, Badges' saves, Notes, Document) against the compiled original:
-- tests/fixtures/dungeon.txt, printed by tools/oracle/DungeonOracle.java
-- (bash tools/oracle/run-dungeon.sh), and the Dungeon.init blocks of the levelgen fixtures.
--
-- Classes other packages own are fakes installed in J for one test and put back after it. The
-- calls Dungeon.init makes under its seeded generator (Scroll.initLabels to Generator.fullReset)
-- are fakes that check the generator stands where the original's did when the call began and
-- move it to where the original's call left it; once one of those classes is ported, the real one
-- runs instead and must leave the same state and the labels, queues or decks the levelgen fixture
-- records. Saves are checked by loading the original's own game.dat, saving it again and
-- comparing value by value: the fakes keep the parts of other packages as they were read.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
-- Catalog and Bestiary list the real item and mob classes: they are loaded (and their lists made)
-- before any test fakes Generator or the hero (Document's pages ask Badges about the catalogs)
local _ = J.Catalog.MELEE_WEAPONS
local _ = J.Bestiary.REGIONAL

-- every class this spec makes, forgotten after it (tests/run.luau's __cleanup): many carry the
-- original's names, and the specs after this one must find the real classes
local madeClasses: { any } = {}
local function newClass(full: string, super: any?): any
	local cls = Class.new(full, super)
	table.insert(madeClasses, cls)
	return cls
end

-- actor.spec puts plain-table stand-ins for Dungeon and Statistics into J: take the real ones
for _, name in { "Dungeon", "Statistics" } do
	local v = rawget(J, name)
	if v ~= nil and rawget(v, "__fullName") == nil then
		rawset(J, name, nil)
	end
end

-- the level classes this spec fakes, loaded for real before any fake is installed (see install)
for _, name in { "Level", "RegularLevel", "SewerLevel", "SewerBossLevel" } do
	if J.has(name) then
		local _ = J[name]
	end
end

local TWO24 = 16777216
-- the items the Warrior's kit makes known (HeroClass.initWarrior)
local KIT_KNOWN = { ScrollOfIdentify_known = true, PotionOfHealing_known = true, ScrollOfRage_known = true }
local SPD = "com.shatteredpixel.shatteredpixeldungeon."

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- ---------- the fixture ----------

local FIXTURE = fs.readFile("tests/fixtures/dungeon.txt")
local lines: { string } = {}
for line in string.gmatch(FIXTURE, "[^\n]+") do
	table.insert(lines, line)
end

local function words(line: string): { string }
	local out = {}
	for w in string.gmatch(line, "%S+") do
		table.insert(out, w)
	end
	return out
end

-- every line starting with `tag`, as its words after the tag
local function tagged(tag: string): { { string } }
	local out = {}
	for _, line in lines do
		local w = words(line)
		if w[1] == tag then
			table.remove(w, 1)
			table.insert(out, w)
		end
	end
	return out
end

local function hex(s: string?): string
	if s == nil then
		return "null"
	elseif s == "" then
		return "-"
	end
	return (string.gsub(s, ".", function(c)
		return string.format("%02x", string.byte(c))
	end))
end

local function str(v: any): string
	if type(v) == "number" then
		if v == math.floor(v) and math.abs(v) < 2 ^ 53 then
			return string.format("%d", v)
		end
		return tostring(v)
	end
	return tostring(v)
end

-- ---------- JSON values compared as values ----------

local Json = J.Json
local Long = J.Long

-- a decoded JSON value as plain Luau: objects as tables, arrays as lists, longs as decimal text
local function plain(v: any): any
	if type(v) ~= "table" then
		return v
	elseif v == Json.NULL then
		return "<null>"
	elseif Long.isBox(v) then
		return Long.toString(v.hi, v.lo)
	elseif Class.isA(v, Json.Object) then
		local out = {}
		for _, k in v:keys() do
			out[k] = plain(v:get(k))
		end
		return out
	elseif Class.isA(v, Json.Array) then
		local out = {}
		for i = 0, v:length() - 1 do
			out[i + 1] = plain(v:get(i))
		end
		return out
	end
	return v
end

local function decode(text: string): any
	return plain(Json.decode(text))
end

local function diff(a: any, b: any, path: string, out: { string })
	if #out >= 10 then
		return
	end
	if type(a) == "number" and type(b) == "string" then
		a = str(a)
	elseif type(b) == "number" and type(a) == "string" then
		b = str(b)
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		if a ~= b then
			table.insert(out, `{path}: {tostring(a)} ~= {tostring(b)}`)
		end
		return
	end
	for k, x in a do
		diff(x, b[k], `{path}.{k}`, out)
	end
	for k, x in b do
		if a[k] == nil then
			diff(nil, x, `{path}.{k}`, out)
		end
	end
end

local function same(expected: any, actual: any, what: string)
	local out = {}
	diff(expected, actual, "", out)
	check(#out == 0, what .. ": " .. table.concat(out, "; "))
end

-- ---------- fakes ----------

-- puts values into J for the length of a test; returns the function that puts the old ones back
local function install(values: { [string]: any }): () -> ()
	local before = {}
	-- the real classes load first: a module first loaded while its superclass is faked would keep
	-- the fake as its superclass for every spec after this one
	for name in values do
		if J.has(name) then
			local _ = J[name]
		end
	end
	for name, v in values do
		before[name] = { rawget(J, name) }
		rawset(J, name, v)
	end
	return function()
		for name, b in before do
			rawset(J, name, b[1])
		end
	end
end

local function topState(): number
	local g = J.Random._top()
	return g.shi * TWO24 + g.slo
end

-- moves the generator on top of the stack to a 48-bit state, one draw at a time
local function stepTo(target: number, what: string)
	local g = J.Random._top()
	for _ = 1, 100000 do
		if g.shi * TWO24 + g.slo == target then
			return
		end
		g:next(32)
	end
	error(what .. ": the generator never reaches the original's state")
end

-- the keys of game.dat each other package writes
local OWNERS = {
	Scroll = function(k: string)
		return string.sub(k, 1, 8) == "ScrollOf"
	end,
	Potion = function(k: string)
		return string.sub(k, 1, 8) == "PotionOf"
	end,
	Ring = function(k: string)
		return string.sub(k, 1, 6) == "RingOf"
	end,
	SpecialRoom = function(k: string)
		return k == "special_rooms" or k == "pit_needed"
	end,
	SecretRoom = function(k: string)
		return k == "secret_rooms" or k == "region_secrets"
	end,
	Generator = function(k: string)
		return k == "first_deck"
			or k == "general_probs"
			or (k ~= "custom_seed" and k ~= "seed" and string.find(k, "_seed$") ~= nil)
			or string.find(k, "_probs$") ~= nil
			or string.find(k, "_using_probs2$") ~= nil
			or string.find(k, "_dropped$") ~= nil
	end,
}

-- what a fake keeps of what it was given to restore, and writes back when asked to save
local function stash(owns: (string) -> boolean): any
	local kept = {}
	local function restore(bundle: any)
		table.clear(kept)
		for _, k in bundle:getKeys() do
			if owns(k) then
				kept[k] = bundle.data:get(k)
			end
		end
	end
	local function save(bundle: any)
		for k, v in kept do
			bundle.data:put(k, v)
		end
	end
	return restore, save
end

-- a quest's statics: its node of the quests bundle, kept as it was read
local function quest(node: string): any
	local kept = nil
	return {
		Quest = {
			reset = function()
				kept = nil
			end,
			storeInBundle = function(bundle: any)
				if kept ~= nil then
					bundle.data:put(node, kept)
				end
			end,
			restoreFromBundle = function(bundle: any)
				kept = bundle.data:opt(node)
			end,
		},
	}
end

-- Char, Hero and a level, as much of them as Dungeon touches
local FakeChar = newClass("spec.dungeon.Char", J.Actor)
function FakeChar:init()
	J.Actor.init(self)
	self.pos = 0
	self.viewDistance = 8
	self.flying = false
	self.alignment = nil
	self.props = {}
	self.held = {}
end
function FakeChar:act(): boolean
	self:spend(1)
	return true
end
function FakeChar:buffs(cls: any?): any
	local s = Class.make(J.HashSet)
	for _, b in self.held do
		if cls == nil or Class.isA(b, cls) then
			s:add(b)
		end
	end
	return s
end
function FakeChar:buff(cls: any): any
	for _, b in self.held do
		if Class.of(b) == cls then
			return b
		end
	end
	return nil
end
function FakeChar:isAlive(): boolean
	return true
end
function FakeChar:modifyPassable(_p: any) end
function FakeChar:restoreEnemy() end
FakeChar.Property = { IMMOVABLE = "IMMOVABLE", OBJECT = "OBJECT", LARGE = "LARGE" }
FakeChar.Alignment = { NEUTRAL = "NEUTRAL", ENEMY = "ENEMY" }
function FakeChar.hasProp(ch: any, p: string): boolean
	return ch.props[p] == true
end

local HERO_NAME = "spec.dungeon.Hero"
local FakeHero = newClass(HERO_NAME, FakeChar)
-- the causes of death implement Hero.Doom, which they reach through J.Hero while it is faked
FakeHero.Doom = J.Hero.Doom
function FakeHero:init()
	FakeChar.init(self)
	self.lvl = 1
	self._STR = 10
	self.exp = 0
	self.HP = 20
	self.HT = 20
	self.heroClass = "WARRIOR"
	self.subClass = nil
	self.kept = nil
	self.lived = false
end
function FakeHero:live()
	self.lived = true
end
function FakeHero:pointsInTalent(_t: any): number
	return 0
end
function FakeHero:STR(): number
	return self._STR
end
function FakeHero:shielding(): number
	return 0
end
function FakeHero:tier(): number
	return 1
end
function FakeHero:storeInBundle(bundle: any)
	if self.kept ~= nil then
		for _, k in self.kept:getKeys() do
			if k ~= "__className" then
				bundle.data:put(k, self.kept.data:get(k))
			end
		end
	else
		J.Actor.storeInBundle(self, bundle)
		bundle:put("lvl", self.lvl)
	end
end
function FakeHero:restoreFromBundle(bundle: any)
	self.kept = bundle
	self.lvl = bundle:getInt("lvl")
end
function FakeHero.preview(info: any, bundle: any)
	info.level = bundle:getInt("lvl")
end

local FakeLevel = newClass("spec.dungeon.Level")
Class.implements(FakeLevel, J.Bundlable)
function FakeLevel:init(w: number?, h: number?)
	local JArray = J.JArray
	self.w = w or 7
	self.h = h or 7
	local n = self.w * self.h
	self.mobs = Class.make(J.HashSet)
	self.blobs = Class.make(J.HashMap)
	self.heaps = Class.make(J.SparseArray)
	self.passable = JArray.new(n, true)
	self.avoid = JArray.new(n, false)
	self.openSpace = JArray.new(n, true)
	self.heroFOV = JArray.new(n, false)
	self.visited = JArray.new(n, false)
	self.fov = JArray.new(n, true)
	self.viewDistance = 8
	self.locked = false
	self.entranceCell = 8
	self.exitCell = n - 9
	self.created = 0
	self.respawners = 0
	self.explored = 0.25
end
function FakeLevel:width(): number
	return self.w
end
function FakeLevel:height(): number
	return self.h
end
function FakeLevel:length(): number
	return self.w * self.h
end
function FakeLevel:create()
	self.created += 1
end
function FakeLevel:getTransition(t: any): any
	local cell = if t == "REGULAR_EXIT" then self.exitCell else self.entranceCell
	return {
		cell = function()
			return cell
		end,
	}
end
function FakeLevel:invalidHeroPos(_pos: number): boolean
	return false
end
function FakeLevel:addRespawner()
	self.respawners += 1
end
function FakeLevel:adjacent(a: number, b: number): boolean
	local ax, ay, bx, by = a % self.w, a // self.w, b % self.w, b // self.w
	return math.abs(ax - bx) <= 1 and math.abs(ay - by) <= 1
end
function FakeLevel:updateFieldOfView(_ch: any, fov: any)
	for i = 0, fov.length - 1 do
		fov[i] = self.fov[i]
	end
end
function FakeLevel:levelExplorePercent(_depth: number): number
	return self.explored
end
function FakeLevel:storeInBundle(bundle: any)
	bundle:put("w", self.w)
	bundle:put("h", self.h)
end
function FakeLevel:restoreFromBundle(bundle: any)
	self:init(bundle:getInt("w"), bundle:getInt("h"))
end

local FakeDeadEnd = newClass("spec.dungeon.DeadEndLevel", FakeLevel)

-- a Bundlable item, for dropped items and quick slot placeholders
local FakeItem = newClass("spec.dungeon.Item")
Class.implements(FakeItem, J.Bundlable)
function FakeItem:init()
	self.n = 1
	self.name = "item"
end
function FakeItem:quantity(): number
	return self.n
end
function FakeItem:storeInBundle(bundle: any)
	bundle:put("quantity", self.n)
	bundle:put("name", self.name)
end
function FakeItem:restoreFromBundle(bundle: any)
	self.n = bundle:getInt("quantity")
	self.name = bundle:getString("name")
end

-- the environment every test runs in: an empty store and settings, version 932, the fakes.
-- `steps` (optional) are the generator states Dungeon.init's calls must find and leave.
local reports: { string } = {}
-- the cleanup of the environment in use, so a test that fails cannot leave its fakes to the next
local active: (() -> ())? = nil
local function env(steps: { number }?, real: boolean?): () -> ()
	if active then
		active()
	end
	local FileUtils = J.FileUtils
	FileUtils.setDefaultFileProperties(FileUtils.MemoryStore.new(), "")
	J.GameSettings.set(J.GameSettings.MemoryPreferences.new())
	local Game = J.Game
	local oldVersion, oldReport, oldRealTime = Game.versionCode, Game.reportException, Game.realTime
	Game.versionCode = 932
	Game.realTime = 0
	table.clear(reports)
	Game.reportException = function(e: any)
		table.insert(reports, tostring(e))
	end

	local order = { "Scroll", "Potion", "Ring", "SpecialRoom", "SecretRoom", "Generator" }
	local initCall = {
		Scroll = "initLabels",
		Potion = "initColors",
		Ring = "initGems",
		SpecialRoom = "initForRun",
		SecretRoom = "initForRun",
		Generator = "fullReset",
	}
	local fakes: { [string]: any } = {}
	for k, name in order do
		local restore, save = stash(OWNERS[name])
		local f: any = {}
		f[initCall[name]] = function()
			if steps then
				check(topState() == steps[k], `{name}.{initCall[name]} starts where the original's does`)
				stepTo(steps[k + 1], name)
			end
		end
		if name == "Scroll" or name == "Potion" or name == "Ring" then
			f.save, f.restore = save, restore
			-- Badges.validateCatalogBadges asks it (a page found): no labels or colours set, as in the
			-- original, whose handler is null here
			f.allKnown = function(): boolean
				return false
			end
		elseif name == "Generator" then
			f.storeInBundle, f.restoreFromBundle = save, restore
		else
			f.storeRoomsInBundle, f.restoreRoomsFromBundle = save, restore
		end
		if real and J.has(name) then
			-- the ported class, made to show where it leaves the generator
			local cls = J[name]
			f = setmetatable({
				[initCall[name]] = function()
					check(topState() == (steps :: any)[k], `{name}.{initCall[name]} starts where the original's does`)
					cls[initCall[name]]()
					check(topState() == (steps :: any)[k + 1], `{name}.{initCall[name]} draws what the original's does`)
				end,
			}, { __index = cls })
		end
		fakes[name] = f
	end

	local undo = install({
		ShatteredPixelDungeon = {
			v3_1_1 = 850,
			reportException = function(e: any)
				table.insert(reports, tostring(e))
			end,
		},
		Scroll = fakes.Scroll,
		Potion = fakes.Potion,
		Ring = fakes.Ring,
		SpecialRoom = fakes.SpecialRoom,
		SecretRoom = fakes.SecretRoom,
		Generator = fakes.Generator,
		Ghost = quest("sadGhost"),
		Wandmaker = quest("wandmaker"),
		Blacksmith = quest("blacksmith"),
		Imp = quest("demon"),
		Hero = FakeHero,
		Char = FakeChar,
		Talent = { FARSIGHT = "FARSIGHT" },
		-- the real Mob with no allies to restore: Level loads the mob classes (Mimic) through J.opt,
		-- and they extend it
		Mob = setmetatable({ restoreAllies = function() end }, { __index = J.Mob }),
		LevelTransition = { Type = { REGULAR_EXIT = "REGULAR_EXIT" } },
		GameScene = {
			updateFog = function() end,
			afterObserve = function() end,
			updateMap = function() end,
		},
		Rankings = nil,
	})
	J.GamesInProgress.selectedClass = { initHero = function() end }
	J.GamesInProgress.curSlot = 1
	local function cleanup()
		if active ~= cleanup then
			return
		end
		active = nil
		undo()
		Game.versionCode, Game.reportException, Game.realTime = oldVersion, oldReport, oldRealTime
		J.GamesInProgress.selectedClass = nil
		J.Random.resetGenerators()
	end
	active = cleanup
	return cleanup
end

-- the levelgen fixtures, by seed (first installs)
local levelgenCache: { [string]: any }? = nil
local function levelgen(): { [string]: any }
	if levelgenCache then
		return levelgenCache
	end
	local out = {}
	for _, name in fs.readDir("tests/fixtures/levels") do
		if string.sub(name, 1, 5) == "seed-" then
			local d = serde.decode("json", fs.readFile("tests/fixtures/levels/" .. name))
			if d.profile == "first-install" then
				out[d.seed] = d
			end
		end
	end
	levelgenCache = out
	return out
end

-- a Bundle as plain values
local function bundleValues(b: any): any
	return decode(b:toString())
end

-- the original's game.dat of a floor, with the hero named as the fake hero
local function originalGame(tag: string): string
	for _, line in lines do
		local t, text = string.match(line, "^GAMEDAT (%S+) (.*)$")
		if t == tag then
			return (string.gsub(text :: string, '"' .. SPD .. 'actors%.hero%.Hero"', '"' .. HERO_NAME .. '"'))
		end
	end
	error("no GAMEDAT " .. tag)
end

-- the original's item classes a save names that are not ported, as bare classes, so the save's
-- class arrays read back whole
local function standIns(text: string)
	for name in string.gmatch(text, '"(com%.shatteredpixel%.shatteredpixeldungeon%.[%w%.%$]+)"') do
		if Class.byName(name) == nil then
			newClass(name)
		end
	end
end

local tests = {}

-- ---------- settings ----------

tests["SPDSettings: every default on an empty profile is the original's"] = function()
	local done = env()
	local SPDSettings = J.SPDSettings
	local hexed = { gamesInProgressSort = true, customSeed = true }
	local n = 0
	for _, w in tagged("SET") do
		local name = w[1]
		local got
		if name == "windowResolution" then
			local p = SPDSettings.windowResolution()
			got = str(p.x) .. " " .. str(p.y)
			check(got == w[2] .. " " .. w[3], `{name}: {got}`)
		else
			local v = SPDSettings[name]()
			got = if hexed[name] then hex(v) else str(v)
			check(got == w[2], `{name}: {got}, the original {w[2]}`)
		end
		n += 1
	end
	check(n == 37, "every setting the oracle read: " .. n)
	done()
end

tests["GameSettings: clamping, bad text and long keys as the original"] = function()
	local done = env()
	local SPDSettings, GameSettings = J.SPDSettings, J.GameSettings
	local expect = {}
	for _, w in tagged("CLAMP") do
		expect["CLAMP " .. w[1]] = table.concat(w, " ", 2)
	end
	for _, w in tagged("BAD") do
		expect["BAD " .. w[1]] = table.concat(w, " ", 2)
	end
	local function is(key: string, ...: any)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = str((select(i, ...)))
		end
		local got = table.concat(parts, " ")
		check(expect[key] == got, `{key}: {got}, the original {tostring(expect[key])}`)
	end

	SPDSettings.brightness(5)
	is("CLAMP brightness", SPDSettings.brightness(), GameSettings.getInt(SPDSettings.KEY_BRIGHTNESS, 99))
	SPDSettings.challenges(1000)
	is("CLAMP challenges", SPDSettings.challenges(), GameSettings.getInt(SPDSettings.KEY_CHALLENGES, 99))
	SPDSettings.lastClass(-4)
	is("CLAMP lastClass", SPDSettings.lastClass(), GameSettings.getInt(SPDSettings.KEY_LAST_CLASS, 99))
	GameSettings.put(SPDSettings.KEY_WINDOW_WIDTH, 100)
	is("CLAMP windowWidth", SPDSettings.windowResolution().x, GameSettings.getInt(SPDSettings.KEY_WINDOW_WIDTH, 99))
	SPDSettings.customSeed("abcdefghijklmnopqrstuvwxyz")
	is(
		"CLAMP customSeed",
		hex(SPDSettings.customSeed()),
		hex(GameSettings.getString(SPDSettings.KEY_CUSTOM_SEED, "unset"))
	)
	SPDSettings.customSeed("12345678901234567890")
	is("CLAMP customSeed20", hex(SPDSettings.customSeed()))

	local before = #reports
	GameSettings.put(SPDSettings.KEY_ZOOM, "abc")
	is("BAD zoom", SPDSettings.zoom(), hex(GameSettings.getString(SPDSettings.KEY_ZOOM, "unset")))
	GameSettings.put(SPDSettings.KEY_LAST_DAILY, "12x")
	is("BAD lastDaily", SPDSettings.lastDaily(), hex(GameSettings.getString(SPDSettings.KEY_LAST_DAILY, "unset")))
	GameSettings.put(SPDSettings.KEY_INTRO, "yes")
	is("BAD intro", SPDSettings.intro(), hex(GameSettings.getString(SPDSettings.KEY_INTRO, "unset")))
	GameSettings.put(SPDSettings.KEY_INTRO, "TRUE")
	is("BAD introUpper", SPDSettings.intro())
	GameSettings.put("spec_long", 5000000000)
	is("BAD longAsInt", GameSettings.getInt("spec_long", 7), GameSettings.getLong("spec_long", 7))
	GameSettings.put("spec_int", -12)
	is(
		"BAD intAsLong",
		GameSettings.getLong("spec_int", 7),
		GameSettings.contains("spec_int"),
		GameSettings.contains("spec_none")
	)
	-- the original reported three NumberFormatExceptions: "abc", "12x" and 5000000000
	check(#reports - before == 3, "three reports, got " .. (#reports - before))
	for i = before + 1, #reports do
		check(string.find(reports[i], "NumberFormatException", 1, true) ~= nil, "reported: " .. reports[i])
	end
	done()
end

tests["SPDSettings: the language follows the setting, English without one"] = function()
	local done = env()
	local SPDSettings, Languages = J.SPDSettings, J.Languages
	check(SPDSettings.language() == Languages.ENGLISH, "no setting, no platform: English")
	SPDSettings.language(Languages.RUSSIAN)
	check(J.GameSettings.getString(SPDSettings.KEY_LANG, nil) == "ru", "stored by its code")
	check(SPDSettings.language() == Languages.RUSSIAN, "read back")
	done()
end

-- ---------- Challenges and file names ----------

tests["Challenges: masks and names"] = function()
	local done = env()
	local Challenges = J.Challenges
	for _, w in tagged("CHAL") do
		if w[1] == "max" then
			check(str(Challenges.MAX_VALUE) == w[2] and str(Challenges.MAX_CHALS) == w[3], "MAX_VALUE, MAX_CHALS")
			local names = {}
			for _, n in Challenges.NAME_IDS do
				table.insert(names, n)
			end
			check(table.concat(names, ",") == w[4], "NAME_IDS")
		else
			local got = Challenges.activeChallenges(tonumber(w[1]) :: number)
			check(str(got) == w[2], `activeChallenges({w[1]}): {got}, the original {w[2]}`)
		end
	end
	J.Dungeon.challenges = Challenges.NO_FOOD + Challenges.DARKNESS
	check(Challenges.activeChallenges() == 2, "the run's challenges")
	check(J.Dungeon.isChallenged(Challenges.DARKNESS) and not J.Dungeon.isChallenged(Challenges.NO_ARMOR), "mask")
	J.Dungeon.challenges = 0
	done()
end

tests["GamesInProgress: slots and file names"] = function()
	local done = env()
	local G = J.GamesInProgress
	local w = tagged("FILES")[1]
	local got = {
		str(G.MAX_SLOTS),
		G.gameFolder(1),
		G.gameFile(3),
		G.depthFile(1, 4, 0),
		G.depthFile(2, 12, 1),
		G.depthFile(6, 17, 2),
	}
	same(w, got, "file names")
	done()
end

-- ---------- seeds and quotas ----------

tests["seedForDepth: every depth and branch of four run seeds"] = function()
	local done = env()
	local Dungeon = J.Dungeon
	local n = 0
	for _, w in tagged("SFD") do
		Dungeon.seed = tonumber(w[1]) :: number
		local box = Dungeon.seedForDepth(tonumber(w[2]) :: number, tonumber(w[3]) :: number)
		local got = Long.toString(box.hi, box.lo)
		check(got == w[4], `seed {w[1]} depth {w[2]} branch {w[3]}: {got}, the original {w[4]}`)
		n += 1
	end
	check(n == 372, "every case: " .. n)
	Dungeon.seed = 1
	Dungeon.depth, Dungeon.branch = 3, 0
	local cur = Dungeon.seedCurDepth()
	local at = Dungeon.seedForDepth(3, 0)
	check(Long.equals(cur, at), "seedCurDepth is the current depth's")
	done()
end

tests["seedForDepth: each levelgen floor's seed"] = function()
	local done = env()
	local Dungeon = J.Dungeon
	for seed, d in levelgen() do
		Dungeon.seed = tonumber(seed) :: number
		for i, f in d.floors do
			local box = Dungeon.seedForDepth(f.depth, f.branch)
			check(Long.toString(box.hi, box.lo) == f.levelSeed, `seed {seed} floor {i}`)
		end
	end
	done()
end

tests["initSeed: a custom seed, a daily seed, or a random one"] = function()
	local done = env()
	local Dungeon, SPDSettings, DungeonSeed = J.Dungeon, J.SPDSettings, J.DungeonSeed
	Dungeon.daily = false
	SPDSettings.customSeed("AAA-AAA-AAB")
	Dungeon.initSeed()
	check(Dungeon.seed == 1 and Dungeon.customSeedText == "AAA-AAA-AAB", "a seed code")
	SPDSettings.customSeed("hello")
	Dungeon.initSeed()
	check(Dungeon.seed == DungeonSeed.convertFromText("hello"), "seed text")
	SPDSettings.customSeed("")
	Dungeon.initSeed()
	check(Dungeon.customSeedText == "" and Dungeon.seed >= 0 and Dungeon.seed < DungeonSeed.TOTAL_SEEDS, "random")
	-- 1700000000000 ms after the epoch is 2023-11-14 22:13:20 UTC
	Dungeon.daily = true
	SPDSettings.lastDaily(1700000000000)
	Dungeon.initSeed()
	check(Dungeon.seed == 1700000000000 + DungeonSeed.TOTAL_SEEDS, "a daily seed lies past the codes")
	check(Dungeon.customSeedText == "2023-11-14", "the day in UTC: " .. tostring(Dungeon.customSeedText))
	Dungeon.daily = false
	done()
end

tests["the item quotas draw and decide as the original's"] = function()
	local done = env()
	local Dungeon = J.Dungeon
	local Random = J.Random
	local LimitedDrops = Dungeon.LimitedDrops
	local cases = {
		pos = { Dungeon.posNeeded, LimitedDrops.STRENGTH_POTIONS },
		sou = { Dungeon.souNeeded, LimitedDrops.UPGRADE_SCROLLS },
		as = { Dungeon.asNeeded, LimitedDrops.ARCANE_STYLI },
		ench = { Dungeon.enchStoneNeeded, LimitedDrops.ENCH_STONE },
		int = { Dungeon.intStoneNeeded, LimitedDrops.INT_STONE },
		trinket = { Dungeon.trinketCataNeeded, LimitedDrops.TRINKET_CATA },
		lab = { Dungeon.labRoomNeeded, LimitedDrops.LAB_ROOM },
	}
	local n, yes = 0, 0
	for _, w in tagged("NEED") do
		local c = cases[w[1]]
		LimitedDrops.reset()
		Dungeon.depth = tonumber(w[2]) :: number
		c[2].count = tonumber(w[3]) :: number
		Random.pushGenerator(tonumber(w[4]) :: number)
		local r = c[1]()
		local state = topState()
		Random.popGenerator()
		local where = `{w[1]}Needed depth {w[2]} count {w[3]}`
		check(tostring(r) == w[5], `{where}: {tostring(r)}, the original {w[5]}`)
		check(str(state) == w[6], `{where}: the generator is left where the original's is`)
		n += 1
		if r then
			yes += 1
		end
	end
	check(n == 7 * 26 * 13 and yes > 100, `every case: {n}, {yes} true`)
	LimitedDrops.reset()
	done()
end

-- ---------- Dungeon.init ----------

tests["Dungeon.init: its seeded calls run on seed + 1, in the original's order"] = function()
	local fixtures = levelgen()
	local checked, matched = 0, 0
	for _, w in tagged("INIT") do
		local seed = w[1]
		local steps = {}
		for i = 2, 8 do
			table.insert(steps, tonumber(w[i]) :: number)
		end
		local done = env(steps, true)
		local Dungeon = J.Dungeon
		Dungeon.seed = tonumber(seed) :: number
		Dungeon.init()
		checked += 1
		-- the oracle repeated init's lines; the levelgen dump ran the original's Dungeon.init
		local d = fixtures[seed]
		if d then
			local block = d.init.rng[1]
			check(block.start == steps[1], `seed {seed}: the block starts at seed + 1`)
			check(block["end"] == steps[7], `seed {seed}: the repeated lines end where init's block does`)
			-- the parts of the run state that classes ported since then have made
			local run = d.init.run
			local b = Class.make(J.Bundle)
			for _, name in { "Scroll", "Potion", "Ring" } do
				if J.has(name) then
					J[name].save(b)
				end
			end
			for _, name in { "SpecialRoom", "SecretRoom" } do
				if J.has(name) then
					J[name].storeRoomsInBundle(b)
				end
			end
			if J.has("Generator") then
				J.Generator.storeInBundle(b)
			end
			for k, v in bundleValues(b) do
				-- the dump ran the Warrior's HeroClass.initHero, which knows these three; this spec's
				-- hero is a fake and its initHero a no-op (hero.spec.luau runs the real kit)
				if KIT_KNOWN[k] then
					continue
				end
				same(run[k], v, `seed {seed}: {k}`)
			end
			matched += 1
		end
		check(J.Random._top() ~= nil and topState() ~= steps[7], "the stack is reset after the block")
		done()
	end
	check(checked == 8 and matched >= 5, `seeds {checked}, with a levelgen fixture {matched}`)
end

tests["Dungeon.init: the run state it leaves is the original's"] = function()
	local runs = {}
	for _, w in tagged("RUN") do
		runs[w[1]] = w
	end
	local stats, bundles = {}, {}
	for _, w in tagged("RUNSTATS") do
		stats[w[1]] = decode(w[2])
	end
	for _, w in tagged("RUNBUNDLES") do
		bundles[w[1]] = w
	end
	for seed, w in runs do
		local done = env()
		local Dungeon = J.Dungeon
		local Statistics = J.Statistics
		Dungeon.seed = tonumber(seed) :: number
		-- what the last run left behind is cleared by init
		Dungeon.gold, Dungeon.depth, Dungeon.energy = 50, 7, 3
		Dungeon.generatedLevels:add(4)
		Statistics.enemiesSlain = 9
		Dungeon.LimitedDrops.LAB_ROOM.count = 2
		Dungeon.init()
		local got = {
			str(Dungeon.initialVersion),
			str(Dungeon.version),
			str(Dungeon.challenges),
			str(Dungeon.mobsToChampion) .. ".0",
			str(Dungeon.depth),
			str(Dungeon.branch),
			str(Dungeon.gold),
			str(Dungeon.energy),
			str(Dungeon.generatedLevels:size()),
			str(Dungeon.droppedItems:keyArray().length),
			str(Dungeon.chapters:size()),
			tostring(Dungeon.level == nil),
			"1",
			tostring(Dungeon.hero ~= nil),
		}
		same({ table.unpack(w, 2) }, got, `seed {seed}: Dungeon's fields`)
		check(Dungeon.hero.lived, "hero.live() was called")

		-- Statistics: everything but the item types the hero's kit adds (HeroClass.initHero)
		local b = Class.make(J.Bundle)
		Statistics.storeInBundle(b)
		local s = bundleValues(b)
		local expected = stats[seed]
		check(#expected.item_types_discovered > 0 and #s.item_types_discovered == 0, "item types come with the kit")
		expected.item_types_discovered = nil
		s.item_types_discovered = nil
		same(expected, s, `seed {seed}: Statistics`)

		-- limited drops (the velvet pouch is the kit's), notes, quick slots, local badges, next id
		local bw = bundles[seed]
		local lim = Class.make(J.Bundle)
		Dungeon.LimitedDrops.store(lim)
		local limExpected = decode(bw[2])
		check(limExpected.VELVET_POUCH == 1, "the kit drops the velvet pouch")
		limExpected.VELVET_POUCH = 0
		same(limExpected, bundleValues(lim), `seed {seed}: limited drops`)
		local notes = Class.make(J.Bundle)
		J.Notes.storeInBundle(notes)
		same(decode(bw[3]), bundleValues(notes), `seed {seed}: notes`)
		local quick = Class.make(J.Bundle)
		Dungeon.quickslot:storePlaceholders(quick)
		same(decode(bw[4]), bundleValues(quick), `seed {seed}: quick slots`)
		-- the velvet pouch the kit collects counts as a bag bought (Badges.validateAllBagsBought)
		local badges = Class.make(J.Bundle)
		J.Badges.saveLocal(badges)
		local badgesExpected = decode(bw[5])
		check(badgesExpected.badges[1] == "BAG_BOUGHT_VELVET_POUCH", "the kit's badge")
		table.remove(badgesExpected.badges, 1)
		same(badgesExpected, bundleValues(badges), `seed {seed}: local badges`)
		local ids = Class.make(J.Bundle)
		J.Actor.storeNextID(ids)
		same(decode(bw[6]), bundleValues(ids), `seed {seed}: next id`)
		done()
	end
end

-- ---------- saves ----------

-- loads the original's game.dat for a floor into an empty store, then into the port
local function loadOriginal(tag: string): string
	local text = originalGame(tag)
	standIns(text)
	J.FileUtils.getFileHandle("game1/game.dat"):write(text)
	J.Dungeon.loadGame(1)
	return text
end

tests["loadGame reads the original's game.dat"] = function()
	for _, tag in { "floor1", "floor2" } do
		local done = env()
		local Dungeon, Statistics = J.Dungeon, J.Statistics
		local text = loadOriginal(tag)
		local o = decode(text)
		check(Dungeon.seed == 1 and Dungeon.customSeedText == "" and not Dungeon.daily, tag .. ": seed")
		check(Dungeon.depth == o.depth and Dungeon.branch == 0, tag .. ": depth")
		check(Dungeon.initialVersion == 932 and Dungeon.version == 932, tag .. ": versions")
		check(Dungeon.mobsToChampion == o.mobs_to_champion, tag .. ": mobs to champion")
		check(Dungeon.generatedLevels:size() == #o.generated_levels, tag .. ": generated levels")
		for i, d in o.generated_levels do
			check(
				Dungeon.levelHasBeenGenerated(d, 0) and Dungeon.generatedLevels:get(i - 1) == d,
				tag .. ": level " .. d
			)
		end
		check(Dungeon.LimitedDrops.VELVET_POUCH.count == 1, tag .. ": limited drops")
		check(Statistics.deepestFloor == o.maxDepth and Statistics.floorsExplored:containsKey(1), tag .. ": statistics")
		check(Statistics.itemTypesDiscovered:size() == #o.item_types_discovered, tag .. ": item types")
		check(Class.of(Dungeon.hero) == FakeHero and Dungeon.hero.lvl == o.hero.lvl, tag .. ": the hero")
		check(J.Badges.totalUnlocked(false) == #o.badges.badges, tag .. ": local badges")
		check(#reports == 0, tag .. ": nothing reported: " .. tostring(reports[1]))
		done()
	end
end

tests["saveGame writes back the original's game.dat value for value"] = function()
	for _, tag in { "floor1", "floor2" } do
		local done = env()
		local text = loadOriginal(tag)
		J.Dungeon.saveGame(1)
		local written = J.FileUtils.getFileHandle("game1/game.dat"):read()
		same(decode(text), decode(written), tag)
		check(#reports == 0, tag .. ": nothing reported: " .. tostring(reports[1]))
		done()
	end
end

tests["GamesInProgress reads the original's save as the original does"] = function()
	for _, w in tagged("INFO") do
		local done = env()
		local tag = w[1]
		local G = J.GamesInProgress
		local text = originalGame(tag)
		standIns(text)
		J.FileUtils.getFileHandle("game1/game.dat"):write(text)
		G.setUnknown(1)
		local i = G.check(1)
		check(i ~= nil, tag .. ": a game in slot 1")
		local got = {
			str(i.slot),
			str(i.depth),
			str(i.version),
			str(i.challenges),
			str(i.seed),
			hex(i.customSeed),
			tostring(i.daily),
			tostring(i.dailyReplay),
			str(i.lastPlayed),
			str(i.goldCollected),
			str(i.maxDepth),
		}
		same({ table.unpack(w, 3, 13) }, got, tag .. ": Info")
		check(str(G.firstEmpty()) == w[17] and str(G.checkAll():size()) == w[18], tag .. ": slots")
		check(G.check(1) == i, tag .. ": the Info is kept")
		done()
	end
end

tests["deleteGame leaves what the original leaves"] = function()
	local done = env()
	local w = tagged("DELETED")[1]
	local G, FileUtils = J.GamesInProgress, J.FileUtils
	local text = originalGame("floor2")
	standIns(text)
	FileUtils.getFileHandle("game1/game.dat"):write(text)
	FileUtils.getFileHandle("game1/depth1.dat"):write("{}")
	FileUtils.getFileHandle("game1/depth2.dat"):write("{}")
	G.setUnknown(1)
	check(G.check(1) ~= nil, "a game before")
	J.Dungeon.deleteGame(1, true)
	local names = ""
	for _, f in FileUtils.filesInDir(G.gameFolder(1)) do
		names ..= f .. ","
	end
	local got = {
		names,
		str(FileUtils.fileLength(G.gameFile(1))),
		tostring(G.check(1) == nil),
		tostring(G.gameExists(1)),
		str(G.firstEmpty()),
	}
	same(w, got, "after deleteGame")
	done()
end

tests["a game the port saves loads back the same"] = function()
	local done = env()
	local Dungeon, Statistics, Notes = J.Dungeon, J.Statistics, J.Notes
	Dungeon.seed = 42
	Dungeon.customSeedText = "AAA-BBB-CCC"
	Dungeon.init()
	Dungeon.depth, Dungeon.branch = 3, 0
	Dungeon.gold, Dungeon.energy = 123, 7
	Dungeon.challenges = 3
	Dungeon.mobsToChampion = J.Jm.f32(0.5)
	Dungeon.generatedLevels:add(1)
	Dungeon.generatedLevels:add(2)
	Dungeon.generatedLevels:add(1003)
	Dungeon.chapters:add(2)
	Dungeon.chapters:add(5)
	local dropped = Class.make(FakeItem)
	dropped.name = "dropped"
	Dungeon.depth = 3
	Dungeon.dropToChasm(dropped)
	local placeholder = Class.make(FakeItem)
	placeholder.n = 0
	Dungeon.quickslot:setSlot(2, placeholder)
	Dungeon.quickslot:setSlot(4, Class.make(FakeItem))
	Dungeon.LimitedDrops.STRENGTH_POTIONS.count = 2
	Dungeon.LimitedDrops.LORE_SEWERS:drop()
	Statistics.goldCollected = 400
	Statistics.deepestFloor = 3
	Statistics.duration = J.Jm.f32(123.25)
	Statistics.floorsExplored:put(2, J.Jm.f32(0.75))
	Statistics.bossScores[0] = 1000
	Statistics.qualifiedForNoKilling = true
	Notes.add(Notes.Landmark.WELL_OF_HEALTH, 2)
	Notes.add(Notes.Landmark.SHOP, 3)
	J.Dungeon.saveGame(1)
	local saved = J.FileUtils.getFileHandle("game1/game.dat"):read()

	-- a new run in between, then the save
	Dungeon.seed = 7
	Dungeon.customSeedText = ""
	Dungeon.init()
	Dungeon.loadGame(1)
	check(Dungeon.seed == 42 and Dungeon.customSeedText == "AAA-BBB-CCC", "seed")
	check(Dungeon.depth == 3 and Dungeon.gold == 123 and Dungeon.energy == 7 and Dungeon.challenges == 3, "fields")
	check(Dungeon.mobsToChampion == 0.5, "mobs to champion")
	check(Dungeon.levelHasBeenGenerated(3, 1) and Dungeon.generatedLevels:size() == 3, "generated levels")
	check(Dungeon.chapters:contains(5) and Dungeon.chapters:size() == 2, "chapters")
	local items = Dungeon.droppedItems:get(4)
	check(items ~= nil and items:size() == 1 and items:get(0).name == "dropped", "dropped items")
	check(Dungeon.quickslot:isPlaceholder(2) and Dungeon.quickslot:getItem(4) == nil, "placeholders come back")
	check(Dungeon.LimitedDrops.STRENGTH_POTIONS.count == 2 and Dungeon.LimitedDrops.LORE_SEWERS:dropped(), "drops")
	check(Statistics.goldCollected == 400 and Statistics.duration == J.Jm.f32(123.25), "statistics")
	check(Statistics.floorsExplored:get(2) == J.Jm.f32(0.75) and Statistics.bossScores[0] == 1000, "scores")
	check(Notes.contains(Notes.Landmark.SHOP, 3) and Notes.contains(Notes.Landmark.WELL_OF_HEALTH, 2), "notes")
	check(Class.of(Dungeon.hero) == FakeHero, "the hero")

	-- and saving again gives the same file
	Dungeon.saveGame(1)
	same(decode(saved), decode(J.FileUtils.getFileHandle("game1/game.dat"):read()), "saved twice")

	-- a partial load keeps the run-wide parts as they are
	Dungeon.LimitedDrops.STRENGTH_POTIONS.count = 0
	Dungeon.loadGame(1, false)
	check(Dungeon.LimitedDrops.STRENGTH_POTIONS.count == 0 and Dungeon.depth == 3, "fullLoad false")
	check(#reports == 0, "nothing reported: " .. tostring(reports[1]))
	done()
end

-- ---------- levels ----------

tests["newLevel makes the depth's level and keeps count of the generated ones"] = function()
	local made = {}
	local function kind(name: string): any
		local cls = newClass("spec.dungeon." .. name, FakeLevel)
		function cls:create()
			table.insert(made, name)
		end
		return cls
	end
	local done = env()
	local undo = install({
		SewerLevel = kind("SewerLevel"),
		SewerBossLevel = kind("SewerBossLevel"),
		PrisonLevel = kind("PrisonLevel"),
		MiningLevel = kind("MiningLevel"),
		DeadEndLevel = FakeDeadEnd,
	})
	function FakeDeadEnd:create()
		table.insert(made, "DeadEndLevel")
	end
	local Dungeon, Statistics = J.Dungeon, J.Statistics
	Dungeon.seed = 1
	Dungeon.init()
	Statistics.qualifiedForNoKilling = true
	Dungeon.newLevel()
	check(made[1] == "SewerLevel" and Dungeon.levelHasBeenGenerated(1, 0), "depth 1 is a sewer level")
	check(Statistics.deepestFloor == 1 and Statistics.completedWithNoKilling, "deepest floor, no killing")
	check(Statistics.qualifiedForNoKilling, "a regular floor qualifies again")
	Dungeon.depth = 5
	Dungeon.newLevel()
	check(made[2] == "SewerBossLevel" and not Statistics.qualifiedForNoKilling, "depth 5 is the boss")
	Dungeon.depth = 4
	Dungeon.newLevel()
	check(Statistics.deepestFloor == 5, "a shallower floor keeps the deepest")
	check(Statistics.qualifiedForNoKilling, "floor 4 qualifies")
	Statistics.qualifiedForNoKilling = false
	Dungeon.depth = 7
	Dungeon.newLevel()
	check(made[4] == "PrisonLevel" and not Statistics.completedWithNoKilling, "depth 7 after a kill")
	Dungeon.depth, Dungeon.branch = 12, 1
	Dungeon.newLevel()
	check(made[5] == "MiningLevel" and Dungeon.levelHasBeenGenerated(12, 1), "branch 1 depth 12")
	check(Statistics.deepestFloor == 7, "branches do not count as deepest")
	Dungeon.depth, Dungeon.branch = 27, 0
	local n = Dungeon.generatedLevels:size()
	Dungeon.newLevel()
	check(made[6] == "DeadEndLevel" and Dungeon.generatedLevels:size() == n, "a dead end is not generated")
	check(Dungeon.shopOnLevel() == false and Dungeon.bossLevel(10) and not Dungeon.bossLevel(), "boss and shop")
	FakeDeadEnd.create = nil
	undo()
	done()
end

tests["switchLevel places the hero, observes and saves the floor"] = function()
	local done = env()
	local undo = install({ RegularLevel = FakeLevel })
	local Dungeon, Statistics, G = J.Dungeon, J.Statistics, J.GamesInProgress
	Dungeon.seed = 1
	Dungeon.init()
	local level = Class.make(FakeLevel, 9, 9)
	level.entranceCell, level.exitCell = 40, 50
	local mob = Class.make(FakeChar)
	mob.pos = level.entranceCell
	level.mobs:add(mob)
	Dungeon.switchLevel(level, -1)
	check(Dungeon.level == level and Dungeon.hero.pos == 40, "the hero on the entrance")
	check(mob.pos == 40 - 9 - 1, "the mob on the hero is moved to the first free neighbour")
	check(level.respawners == 1 and J.Actor.findChar(Dungeon.hero.pos) == Dungeon.hero, "actors added")
	check(Dungeon.hero.viewDistance == level.viewDistance, "view distance")
	check(level.visited[0] and level.visited[80], "observed: the whole small level is in view")
	check(J.FileUtils.fileExists("game1/game.dat") and J.FileUtils.fileExists("game1/depth1.dat"), "saved")
	check(Statistics.floorsExplored:get(1) == 0.25, "explored share of a regular floor")
	local info = G.check(1)
	check(info ~= nil and info.depth == 1 and info.level == 1 and info.heroClass == "WARRIOR", "slot info")

	Dungeon.switchLevel(level, -2)
	check(Dungeon.hero.pos == level.exitCell, "-2 is the exit")
	Dungeon.switchLevel(level, 9 * 9 + 5)
	check(Dungeon.hero.pos == level.entranceCell, "out of the map is the entrance")

	local loaded = Dungeon.loadLevel(1)
	check(Class.of(loaded) == FakeLevel and loaded.w == 9 and Dungeon.level == nil, "loadLevel")
	Dungeon.depth = 4
	local ok, err = pcall(Dungeon.loadLevel, 1)
	check(not ok and J.Jm.catches(err, "IOException"), "no file is an IOException")
	undo()
	done()
end

tests["observe marks what the hero sees, inside the view window"] = function()
	local done = env()
	local Dungeon = J.Dungeon
	local MindVision = newClass("spec.dungeon.MindVision")
	local undo = install({ MindVision = MindVision })
	Dungeon.seed = 1
	Dungeon.init()
	local level = Class.make(FakeLevel, 12, 12)
	J.PathFinder.setMapSize(12, 12)
	Dungeon.level = level
	Dungeon.hero.pos = 1 + 1 * 12
	Dungeon.observe(2)
	for y = 0, 11 do
		for x = 0, 11 do
			local inside = x <= 3 and y <= 3
			check(level.visited[x + y * 12] == inside, `cell {x},{y} visited {tostring(inside)}`)
		end
	end

	-- unseen cells are not visited, except the hero's neighbours
	level.visited = J.JArray.new(144, false)
	level.fov = J.JArray.new(144, false)
	level.fov[3 + 3 * 12] = true
	Dungeon.hero.pos = 5 + 5 * 12
	Dungeon.observe(2)
	local count = 0
	for i = 0, 143 do
		if level.visited[i] then
			count += 1
		end
	end
	check(count == 10 and level.visited[3 + 3 * 12] and level.visited[4 + 4 * 12], "the seen cell and 3x3")

	-- mind vision reveals the seen cells around every mob, wherever it is
	local big = Class.make(FakeLevel, 30, 30)
	J.PathFinder.setMapSize(30, 30)
	Dungeon.level = big
	Dungeon.hero.pos = 2 + 2 * 30
	local mob = Class.make(FakeChar)
	mob.pos = 20 + 20 * 30
	big.mobs:add(mob)
	local hidden = Class.make(FakeChar)
	hidden.pos = 25 + 5 * 30
	hidden.props.OBJECT = true
	big.mobs:add(hidden)
	Dungeon.hero.viewDistance = 1
	Dungeon.observe()
	-- observe(): max(viewDistance, 8) + 1, so (2,2) sees nine cells each way
	check(big.visited[11 + 11 * 30] and not big.visited[12 + 0 * 30], "the default distance")
	check(not big.visited[21 + 21 * 30], "no mind vision, no mobs seen")
	table.insert(Dungeon.hero.held, Class.make(MindVision))
	Dungeon.observe()
	check(big.visited[21 + 21 * 30] and big.visited[19 + 19 * 30] and not big.visited[22 + 22 * 30], "around the mob")
	check(not big.visited[25 + 5 * 30], "objects are not revealed")
	undo()
	done()
end

tests["findStep, findPath and flee walk the level's passable cells"] = function()
	local done = env()
	local Dungeon, Actor = J.Dungeon, J.Actor
	Dungeon.seed = 1
	Dungeon.init()
	-- a corridor along row 1 of a 7x3 level
	local level = Class.make(FakeLevel, 7, 3)
	for i = 0, 20 do
		level.passable[i] = i >= 7 and i < 14 and i % 7 ~= 0 and i % 7 ~= 6
	end
	J.PathFinder.setMapSize(7, 3)
	Dungeon.level = level
	local ch = Class.make(FakeChar)
	ch.pos = 8
	local vis = J.JArray.new(21, true)
	check(Dungeon.findStep(ch, 9, level.passable, vis, true) == 9, "an adjacent free cell")
	check(Dungeon.findStep(ch, 1, level.passable, vis, true) == -1, "an adjacent wall")
	check(Dungeon.findStep(ch, 12, level.passable, vis, true) == 9, "along the corridor")
	local path = Dungeon.findPath(ch, 12, level.passable, vis, true)
	check(path ~= nil and path:size() == 4 and path:getLast() == 12, "the path")
	local blocker = Class.make(FakeChar)
	blocker.pos = 10
	Actor.add(blocker)
	check(Dungeon.findStep(ch, 12, level.passable, vis, true) == -1, "a seen char blocks")
	check(Dungeon.findStep(ch, 12, level.passable, vis, false) == 9, "unless chars are ignored")
	ch.pos = 11
	check(Dungeon.flee(ch, 12, level.passable, vis, false) == 10, "flee away from the threat")
	check(Dungeon.flee(ch, 12, level.passable, vis, true) == -1, "a char in the way stops the retreat")
	ch.flying = true
	level.avoid[9] = true
	level.passable[9] = false
	local p = Dungeon.findPassable(ch, level.passable, vis, false)
	check(p[9] and p == Dungeon.findPassable(ch, level.passable, vis, false), "flyers cross avoided cells")
	ch.flying = false
	ch.props.LARGE = true
	level.openSpace[12] = false
	check(not Dungeon.findPassable(ch, level.passable, vis, false, true)[12], "large chars need open space")
	check(Dungeon.findPassable(ch, level.passable, vis, false)[12], "considerLarge follows chars")
	done()
end

tests["fail submits the death to the rankings"] = function()
	local done = env()
	local submitted = {}
	local undo = install({
		Rankings = {
			INSTANCE = {
				submit = function(_self: any, win: boolean, cause: any)
					table.insert(submitted, { win, cause })
				end,
			},
		},
		RegularLevel = FakeLevel,
	})
	local Dungeon, Statistics = J.Dungeon, J.Statistics
	Dungeon.seed = 1
	Dungeon.init()
	Dungeon.level = Class.make(FakeLevel)
	Statistics.gameWon = true
	Dungeon.fail("hunger")
	check(#submitted == 1 and submitted[1][1] == false and submitted[1][2] == "hunger", "submitted")
	check(not Statistics.gameWon and Statistics.floorsExplored:get(1) == 0.25, "explored and lost")
	undo()
	done()
end

-- ---------- the journal ----------

tests["Document: pages, their states and their save as the original's"] = function()
	local done = env()
	local Document = J.Document
	-- the profile as a first install starts it
	Document.unload()
	Document.INTROS.pagesStates:put("Dungeon", Document.READ)
	for _, w in tagged("DOC") do
		local doc = Document.valueOf(w[1])
		local pages, states = {}, {}
		for _, p in doc:pageNames() do
			table.insert(pages, p)
			table.insert(states, if doc:isPageRead(p) then 2 elseif doc:isPageFound(p) then 1 else 0)
		end
		local got = {
			tostring(doc:isLoreDoc()),
			tostring(doc:anyPagesFound()),
			tostring(doc:allPagesFound()),
			table.concat(pages, ","),
			table.concat(states),
		}
		same({ table.unpack(w, 2) }, got, w[1])
	end
	local g = Document.ADVENTURERS_GUIDE
	local function line(tag: string, ...: any)
		local parts = {}
		for i = 1, select("#", ...) do
			parts[i] = tostring((select(i, ...)))
		end
		for _, l in lines do
			if string.sub(l, 1, #tag + 7) == "DOCOP " .. tag .. " " then
				check(string.sub(l, #tag + 8) == table.concat(parts, " "), tag .. ": " .. table.concat(parts, " "))
				return
			end
		end
		error("no DOCOP " .. tag)
	end
	line(
		"findPage",
		g:findPage("Intro"),
		g:findPage("Intro"),
		g:findPage("Nope"),
		g:findPage(3),
		g:isPageFound("Intro"),
		g:isPageRead("Intro"),
		g:isPageFound(3),
		g:anyPagesFound(),
		g:allPagesFound()
	)
	line(
		"readPage",
		g:readPage("Examining"),
		g:readPage("Nope"),
		g:readPage(0),
		g:isPageRead(0),
		g:isPageRead("Examining"),
		g:isPageFound("Examining")
	)
	line(
		"unreadPage",
		g:unreadPage("Examining"),
		g:unreadPage("Examining"),
		g:isPageRead("Examining"),
		g:isPageFound("Examining"),
		g:unreadPage(3),
		g:isPageFound(3)
	)
	line(
		"deletePage",
		g:deletePage("Intro"),
		g:deletePage("Intro"),
		g:deletePage(1),
		g:isPageFound(1),
		g:pageIdx("Searching"),
		g:pageIdx("Nope")
	)
	check(J.Journal.saveNeeded, "a change asks for the journal to be saved")
	Document.INTROS:findPage("Sewers")
	Document.HALLS_KING:readPage("thing")
	local b = Class.make(J.Bundle)
	Document.store(b)
	local w = tagged("DOCSTORE")[1]
	same(decode(w[1]), bundleValues(b), "store")
	Document.unload()
	local empty = Class.make(J.Bundle)
	Document.store(empty)
	local u = tagged("DOCUNLOAD")[1]
	same(decode(u[1]), bundleValues(empty), "unload")
	check(tostring(Document.INTROS:isPageRead("Dungeon")) == u[2], "unload clears the default page too")
	Document.restore(b)
	local again = Class.make(J.Bundle)
	Document.store(again)
	same(decode(tagged("DOCRESTORE")[1][1]), bundleValues(again), "restore")
	check(
		Document.ADVENTURERS_GUIDE:title() == "Tome of Dungeon Mastery",
		"text: " .. Document.ADVENTURERS_GUIDE:title()
	)

	-- journal.dat: written, read back after unloading
	J.Journal.saveGlobal(true)
	J.Journal.unload()
	check(not Document.HALLS_KING:isPageRead("thing"), "unloaded")
	J.Journal.loadGlobal()
	check(Document.HALLS_KING:isPageRead("thing") and Document.INTROS:isPageFound("Sewers"), "loaded")
	J.Journal.unload()
	Document.INTROS.pagesStates:put("Dungeon", Document.READ)
	done()
end

tests["Notes: landmarks sort, save and read back as the original's"] = function()
	local done = env()
	local Notes = J.Notes
	Notes.reset()
	Notes.add(Notes.Landmark.WELL_OF_HEALTH, 3)
	Notes.add(Notes.Landmark.SHOP, 6)
	Notes.add(Notes.Landmark.CHASM_FLOOR, 2)
	local again = Notes.add(Notes.Landmark.SHOP, 6)
	Notes.add(Notes.Landmark.GHOST, 2)
	local removed = Notes.remove(Notes.Landmark.CHASM_FLOOR, 2)
	local removedNone = Notes.remove(Notes.Landmark.CHASM_FLOOR, 2)
	Notes.add(Notes.Landmark.ALCHEMY, 2)
	local nb = Class.make(J.Bundle)
	Notes.storeInBundle(nb)
	local byDepth = ""
	for _, r in Notes.getRecords(2) do
		byDepth ..= r:depth() .. ":" .. r:title() .. ";"
	end
	local w = tagged("NOTES")[1]
	local got = {
		tostring(again),
		tostring(removed),
		tostring(removedNone),
		tostring(Notes.contains(Notes.Landmark.SHOP, 6)),
		tostring(Notes.contains(Notes.Landmark.SHOP, 5)),
		str(Notes.getRecords(Notes.LandmarkRecord):size()),
		hex(byDepth),
	}
	same({ table.unpack(w, 1, 7) }, got, "notes")
	same(decode(w[8]), bundleValues(nb), "records")
	Notes.restoreFromBundle(nb)
	local back = Class.make(J.Bundle)
	Notes.storeInBundle(back)
	same(bundleValues(nb), bundleValues(back), "restored")

	-- keys live in the notes
	local Key = newClass("spec.dungeon.Key")
	function Key:init(depth: number?, n: number?)
		self.depth = depth or 1
		self.n = n or 1
	end
	function Key:quantity(n: number?): number?
		if n == nil then
			return self.n
		end
		self.n = n
		return nil
	end
	function Key:isSimilar(o: any): boolean
		return Class.of(o) == Key and o.depth == self.depth
	end
	local counted = {}
	local undo = install({
		Generator = {
			Category = {
				order = function()
					return 0
				end,
			},
		},
		Catalog = {
			countUses = function(cls: any, n: number)
				table.insert(counted, { cls, n })
			end,
		},
	})
	Notes.reset()
	Notes.add(Class.make(Key, 2))
	Notes.add(Class.make(Key, 2, 2))
	Notes.add(Class.make(Key, 3))
	check(Notes.keyCount(Class.make(Key, 2)) == 3 and Notes.keyCount(Class.make(Key, 3)) == 1, "counted by depth")
	check(Notes.remove(Class.make(Key, 2, 3)) and Notes.keyCount(Class.make(Key, 2)) == 0, "used up")
	check(not Notes.remove(Class.make(Key, 2)) and #counted == 1 and counted[1][2] == 3, "and counted once")
	check(Notes.getRecords(Notes.KeyRecord):size() == 1, "the empty record goes")
	local custom = Class.make(Notes.CustomRecord, 4, "title", "body")
	check(Notes.add(custom) and custom:ID() == 0 and custom:depth() == 4, "a custom note gets an id")
	check(Notes.findCustomRecord(0) == custom and Notes.getRecords(4):size() == 0, "found by id, not by depth")
	undo()
	Notes.reset()
	done()
end

tests["Badges: the run's badges save with their lower tiers, the profile's in badges.dat"] = function()
	local done = env()
	local Badges = J.Badges
	local Badge = Badges.Badge
	check(Badge.UNLOCK_MAGE.image == 1 and Badge.UNLOCK_MAGE.type == Badges.BadgeType.LOCAL, "UNLOCK_MAGE")
	check(Badge.MASTERY_WARRIOR.image == -1 and Badge.MASTERY_WARRIOR.type == Badges.BadgeType.HIDDEN, "hidden")
	check(Badge.RESEARCHER_1.type == Badges.BadgeType.JOURNAL and Badge.CHAMPION_3.image == 127, "journal, last")
	check(Badge.values().length == 133, "every badge: " .. Badge.values().length)
	local b = Class.make(J.Bundle)
	b:put("badges", J.JArray.of("MONSTERS_SLAIN_3", "ALL_ITEMS_IDENTIFIED", "DEATH_FROM_ALL"))
	Badges.loadLocal(b)
	-- the lower tiers and the parts of a summary badge come with it; removed badges are dropped
	-- (MONSTERS_SLAIN_1 to 3, then DEATH_FROM_ALL and the nine deaths it sums up)
	check(Badges.totalUnlocked(false) == 3 + 10, "with replaced badges: " .. Badges.totalUnlocked(false))
	local out = Class.make(J.Bundle)
	Badges.saveLocal(out)
	check(out:getStringArray("badges").length == 13, "saved")
	local list = Badges.filterReplacedBadges(false)
	-- a run's list shows local badges only, in badge order, the highest of each tier
	check(list:size() == 10 and list:get(0) == Badge.DEATH_FROM_FIRE, "shown: " .. list:size())
	check(list:get(5) == Badge.MONSTERS_SLAIN_3 and not list:contains(Badge.MONSTERS_SLAIN_1), "the best tier")
	check(not list:contains(Badge.DEATH_FROM_ALL), "a global badge is not the run's")

	Badges.unload()
	Badges.loadGlobal()
	check(Badges.totalUnlocked(true) == 0 and not Badges.isUnlocked(Badge.VICTORY), "a new profile")
	J.Dungeon.customSeedText = "seeded"
	Badges.unlock(Badge.VICTORY)
	Badges.unlock(Badge.RODNEY)
	check(not Badges.isUnlocked(Badge.VICTORY) and Badges.isUnlocked(Badge.RODNEY), "seeded runs unlock journal ones")
	J.Dungeon.customSeedText = ""
	Badges.unlock(Badge.VICTORY)
	Badges.saveGlobal()
	Badges.unload()
	Badges.loadGlobal()
	check(Badges.isUnlocked(Badge.VICTORY) and Badges.allUnlocked():size() == 2, "badges.dat read back")
	Badges.disown(Badge.VICTORY)
	check(not Badges.isUnlocked(Badge.VICTORY), "disowned")
	Badges.unload()
	done()
end

tests["QuickSlot: slots, placeholders and the original's placements"] = function()
	local done = env()
	local q = Class.make(J.QuickSlot)
	local a, b, c = Class.make(FakeItem), Class.make(FakeItem), Class.make(FakeItem)
	b.n = 0
	q:setSlot(0, a)
	q:setSlot(3, b)
	q:setSlot(5, c)
	q:setSlot(1, a)
	check(q:getItem(0) == nil and q:getSlot(a) == 1, "an item is in one slot only")
	check(q:isPlaceholder(3) and q:isNonePlaceholder(5) and not q:isPlaceholder(0), "placeholders")
	local bundle = Class.make(J.Bundle)
	q:storePlaceholders(bundle)
	local v = bundleValues(bundle)
	same({ false, false, false, true, false, false }, v.placements, "placements")
	check(#v.placeholders == 1, "one placeholder")
	local r = Class.make(J.QuickSlot)
	r:restorePlaceholders(bundle)
	check(r:isPlaceholder(3) and r:getItem(1) == nil, "restored at its slot")
	J.Random.pushGenerator(5)
	local pick = q:randomNonePlaceholder()
	J.Random.popGenerator()
	check(pick == a or pick == c, "a random item that is not a placeholder")
	q:reset()
	check(q:getItem(1) == nil and q:getSlot(a) == -1, "reset")
	done()
end

tests.__cleanup = function()
	for _, cls in madeClasses do
		Class.forget(cls)
	end
end

return tests
