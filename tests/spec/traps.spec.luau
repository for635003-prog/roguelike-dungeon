-- Every trap of levels/traps against the original's own output: tests/fixtures/traps.txt, printed by
-- tools/oracle/TrapsOracle.java (the original compiled unchanged, run headless:
-- bash tools/oracle/run-traps.sh), is replayed on the port.
-- - info: each trap's fields (color, shape, the flags), name, desc (active and inactive) and its
--   storeInBundle at pos 37, visible;
-- - guardian: GuardianTrap.Guardian's constructor fields at five depths, and beckon from each state;
-- - pit: PitfallTrap.DelayedPit's storeInBundle, empty and with positions, and a restore round trip;
-- - act: the trap set on a 24 x 24 test level (walls around, one EmptyRoom over it) and triggered
--   with Trap.trigger under three seeds, at two depths (three sewer depths for SummoningTrap, and
--   depth 4 too for the poison dart traps, where 2*4/3 rounds up), on four layouts: the hero on the
--   trap, a Rat on it, nobody on it, and the hero far off. The hero is a Warrior with 100 HP and a
--   WornShortsword in hand, the two Rats have 100 HP, and there are heaps of a WornShortsword, a
--   ClothArmor and gold. CursingTrap also runs with the hero wearing a ClothArmor, both items plain
--   and both enchanted (Blazing, Stone), so its shuffle of two items runs both ways; GrimTrap with
--   a Rat of 15 HT and 30 HP on it (HT/2 + HP/2 is 22.5). java.util.Collections' own generator,
--   which Collections.shuffle(list) draws from, is new Random(31 * seed) in each case, on both
--   sides. The actor a dart or grim trap queues is acted, and a pitfall's DelayedPit too. Compared
--   after: every character (class, cell, HP, alive, on the level and in the actor list, AI state,
--   target, alignment, and each buff's class, cooldown and storeInBundle), every blob (volume, the
--   cells it holds, a corrosive gas's strength), every heap and its items (cursed, level,
--   enchantment or glyph), the cells whose terrain changed, the traps and their bundles, the GLog
--   lines, the hero's weapon and armour, the visited and mapped cells, what fell to the next depth,
--   the actors still queued, and the generator's next Int(1000), which shows the draws were the
--   same.
--
-- The dart and grim traps also run on "...Seen" layouts (heroOn, mobOn, and oddOn for GrimTrap,
-- with the hero seeing every cell and a bare Scene up): their visual branch, where the oracle's stub
-- MissileSprite and MagicMissile land at once. The port's MagicMissile does too while it is not
-- ported; its MissileSprite flies over frames, so this spec puts the oracle's stub in its place.
--
-- What the oracle cannot run headless, and is left out: the other visual branches that need a
-- scene (the hero sees nothing, so rays are not shown flying); a hero falling down a pit
-- (Chasm.heroFall switches scenes); the guardians a GuardianTrap makes from depth 10 (their beckon
-- needs a sprite, which only a scene gives a new mob); DistortionTrap's mobs (the teleport's
-- fade-in needs the sprite a scene gives them). ExplosiveTrap needs Bomb and GeyserTrap's
-- knockback needs WandOfBlastWave, which are not ported: ExplosiveTrap's activate is not compared,
-- and GeyserTrap's only where no one stands by it. Weapon curses and armour glyphs that are not
-- ported are drawn but cannot be made, so a curse the original names for an item is compared only
-- when its class is ported. CellEmitter and Wound are stubs in the oracle that do nothing, as the
-- port's J.view stand-ins do with no scene.
local fs = require("@lune/fs")
local L = require("../lib/load")
local J = L.shared("J")
-- the armor abilities Char, Mob and Hero reach through J.opt, loaded before any fake below goes in,
-- so their superclasses and static tables are the real classes, not the fakes
for _, n in { "PowerOfMany", "Challenge", "Feint", "ElementalStrike", "AscendedForm", "NaturesPower", "SpiritHawk" } do
	local _ = J[n]
end
local noScene = require("../lib/no_scene")
-- the oracle's stubs-* CellEmitter (an emitter that starts nothing) and its GameScene cell selector
-- (made without its constructor), for the whole run
noScene.quietCellEmitter(J)
noScene.cellSelector(J)
local Class = J.Class
local Jm = J.Jm

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- Messages' static initializer asks SPDSettings for the language
do
	local before = rawget(J, "SPDSettings")
	rawset(J, "SPDSettings", {
		language = function()
			return J.Languages.ENGLISH
		end,
	})
	local _ = J.Messages
	rawset(J, "SPDSettings", before)
end

-- ---------------- the fixture ----------------

local lines: { string } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/traps.txt"), "[^\r\n]+") do
	table.insert(lines, line)
end

local function tagged(tag: string): { string }
	local out = {}
	for _, line in lines do
		if string.match(line, "^(%S+)") == tag then
			table.insert(out, line)
		end
	end
	check(#out > 0, "no " .. tag .. " lines in the fixture")
	return out
end

local function words(line: string): { string }
	local out = {}
	for w in string.gmatch(line, "%S+") do
		table.insert(out, w)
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

-- ---------------- JSON values compared as values ----------------

local Json = J.Json
local Long = J.Long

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
	if #out >= 8 then
		return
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

-- the class's name after its package, with $ for a nested class, as the oracle prints it
local function name(o: any): string
	local c = if rawget(o, "__fullName") ~= nil then o else Class.of(o)
	local n = c.__fullName
	return string.match(n, "([^%.]+)$") or n
end

-- ---------------- sprites that take the calls and show nothing ----------------

local function noop() end

-- the oracle's view stubs (tools/oracle/stubs-traps), ahead of the effects the port has: Wound
-- shows nothing and a MagicMissile lands at once, whether or not the effects are ported
local WoundStub = { hit = noop }
local MagicMissileStub = Class.new("tests.traps.MagicMissileStub")
function MagicMissileStub:reset(_type: number, _from: any, _to: any, callback: () -> ())
	callback()
end
MagicMissileStub.SHADOW = 7
local unstub = {}
for stubName, stub in { Wound = WoundStub, MagicMissile = MagicMissileStub } do
	local before = rawget(J, stubName)
	rawset(J, stubName, stub)
	table.insert(unstub, function()
		rawset(J, stubName, before)
	end)
end

-- the oracle's RecSprite (a MobSprite with a Group for a parent, not visible)
local function fakeSprite(): any
	local s: any = { visible = false }
	s.parent = {
		add = noop,
		addToFront = noop,
		bringToFront = noop,
		recycle = function(_self: any, c: any): any
			return Class.make(c)
		end,
	}
	for _, m in
		{
			"showStatusWithIcon",
			"showStatus",
			"showAlert",
			"hideAlert",
			"place",
			"move",
			"turnTo",
			"idle",
			"add",
			"remove",
			"die",
			"fall",
			"flash",
			"bloodBurstA",
			"interruptMotion",
			"showSleep",
			"hideSleep",
			"operate",
			"attack",
			"jump",
			"kill",
			"link",
			"resetColor",
			"processStateRemoval",
		}
	do
		s[m] = noop
	end
	s.emitter = function()
		return Class.make(J.Emitter)
	end
	s.centerEmitter = s.emitter
	s.bottomEmitter = s.emitter
	s.center = function()
		return Class.make(J.PointF)
	end
	-- Visual.alpha(): read with no argument, set with one
	function s:alpha(a: number?): number?
		if a == nil then
			return self._alpha or 1
		end
		self._alpha = a
		return nil
	end
	s.looping = function()
		return false
	end
	return s
end

-- the oracle's RecItemSprite: a heap's sprite
local function fakeItemSprite(): any
	local s: any = { visible = false }
	s.drop = noop
	s.kill = noop
	s.place = noop
	function s:view(_x: any): any
		return self
	end
	return s
end

-- ---------------- the test level ----------------

local made: { any } = {}
local function newClass(full: string, super: any?): any
	local cls = Class.new(full, super)
	table.insert(made, cls)
	return cls
end

-- the oracle's MissileSprite (tools/oracle/stubs-traps): each reset calls its listener at once
local realMissileSprite = J.MissileSprite
local MissileStub = newClass("test.traps.MissileSprite", J.Gizmo)
function MissileStub:reset(_from: any, _to: any, _item: any, listener: () -> ())
	listener()
end
rawset(J, "MissileSprite", MissileStub)

local Dungeon = J.Dungeon
local Actor = J.Actor
local Terrain = J.Terrain

local W, H = 24, 24
local function cell(x: number, y: number): number
	return x + y * W
end
local T = cell(6, 6)

-- the oracle's TestLevel: a SewerLevel whose summoned mobs get a sprite
local TestLevel = newClass("fake.traps.TestLevel", J.SewerLevel)
function TestLevel:createMob(): any
	local m = J.SewerLevel.createMob(self)
	if m ~= nil then
		m.sprite = fakeSprite()
	end
	return m
end

local hero: any
local tracked: { any } = {}

local function makeLevel(): any
	local l = Class.make(TestLevel)
	l.mobs = Class.make(J.HashSet)
	l.heaps = Class.make(J.SparseArray)
	l.blobs = Class.make(J.HashMap)
	l.plants = Class.make(J.SparseArray)
	l.traps = Class.make(J.SparseArray)
	l.transitions = Class.make(J.ArrayList)
	l.customTiles = Class.make(J.ArrayList)
	l.customTerrain = Class.make(J.ArrayList)
	l.customWalls = Class.make(J.ArrayList)
	l:setSize(W, H)
	for i = 0, l:length() - 1 do
		local x, y = i % W, i // W
		l.map[i] = if x == 0 or y == 0 or x == W - 1 or y == H - 1 then Terrain.WALL else Terrain.EMPTY
	end
	l.map[T] = Terrain.TRAP
	l:buildFlagMaps()
	l:cleanWalls()
	local room = Class.make(J.EmptyRoom)
	room:set(0, 0, W - 1, H - 1)
	local rooms = Class.make(J.ArrayList)
	rooms:add(room)
	l._rooms = rooms
	Dungeon.level = l
	return l
end

local function addHero(l: any, pos: number)
	local h = Class.make(J.Hero)
	h.heroClass = J.HeroClass.WARRIOR
	h.HT = 100
	h.HP = 100
	h.pos = pos
	h.sprite = fakeSprite()
	h.fieldOfView = J.JArray.new(l:length(), false)
	h.belongings._weapon = Class.make(J.WornShortsword)
	Dungeon.hero = h
	hero = h
	Actor.add(h)
	table.insert(tracked, h)
end

local function addRat(l: any, pos: number)
	local r = Class.make(J.Rat)
	r.HT = 100
	r.HP = 100
	r.pos = pos
	r.sprite = fakeSprite()
	r.fieldOfView = J.JArray.new(l:length(), false)
	l.mobs:add(r)
	Actor.add(r)
	table.insert(tracked, r)
end

local function addHeap(l: any, pos: number, ...: any)
	for _, i in { ... } do
		l:drop(i, pos)
	end
	l.heaps:get(pos).sprite = fakeItemSprite()
end

local function gold(n: number): any
	return Class.make(J.Gold, n)
end

local layoutBase

-- A layout named with "Seen" after it is that layout with the hero seeing every cell, so the dart
-- and grim traps take their visual branch: the oracle's stub MissileSprite and MagicMissile land
-- at once, as the port's do while those classes are not ported.
local function layout(which: string): any
	local base = string.match(which, "^(.*)Seen$")
	local l = layoutBase(base or which)
	if base ~= nil then
		for i = 0, l:length() - 1 do
			l.heroFOV[i] = true
		end
	end
	-- a bare Scene up for the visual branch, as the oracle's (ShatteredPixelDungeon.scene() is
	-- where the dart traps' missile goes), none otherwise
	J.Game.instance._scene = if base ~= nil then Class.make(J.Scene) else nil
	return l
end

function layoutBase(which: string): any
	Actor.clear()
	table.clear(tracked)
	local l = makeLevel()
	if which == "heroOn" then
		addHero(l, T)
		addRat(l, cell(7, 6))
		addRat(l, cell(6, 8))
		addHeap(l, cell(5, 6), Class.make(J.WornShortsword), gold(15))
		addHeap(l, T, Class.make(J.ClothArmor))
	elseif which == "mobOn" then
		addHero(l, cell(9, 6))
		addRat(l, T)
		addRat(l, cell(6, 5))
		addHeap(l, cell(6, 7), Class.make(J.WornShortsword), Class.make(J.ClothArmor))
	elseif which == "none" then
		addHero(l, cell(6, 10))
		addRat(l, cell(8, 6))
		addHeap(l, T, Class.make(J.WornShortsword), gold(15))
	elseif which == "armored" then
		addHero(l, T)
		hero.belongings._armor = Class.make(J.ClothArmor)
		addRat(l, cell(7, 6))
	elseif which == "enchanted" then
		addHero(l, T)
		hero.belongings._weapon:enchant(Class.make(J.Blazing))
		hero.belongings._armor = Class.make(J.ClothArmor)
		hero.belongings._armor:inscribe(Class.make(J.Stone))
		addRat(l, cell(7, 6))
	elseif which == "oddOn" then
		addHero(l, cell(9, 6))
		addRat(l, T)
		-- HT/2 + HP/2 is 22.5, under its HP: the rat lives and shows what the hit rounded to
		tracked[2].HT = 15
		tracked[2].HP = 30
	else
		addHero(l, cell(20, 20))
		addHeap(l, T, Class.make(J.ClothArmor))
	end
	return l
end

-- ---------------- what the level holds ----------------

local function stateTag(m: any): string
	if m.state == m.SLEEPING then
		return "SLEEPING"
	elseif m.state == m.HUNTING then
		return "HUNTING"
	elseif m.state == m.INVESTIGATING then
		return "INVESTIGATING"
	elseif m.state == m.WANDERING then
		return "WANDERING"
	elseif m.state == m.FLEEING then
		return "FLEEING"
	elseif m.state == m.PASSIVE then
		return "PASSIVE"
	end
	return "?"
end

local function itemDesc(i: any): string
	local ench = "-"
	if Class.isA(i, J.Weapon) and i.enchantment ~= nil then
		ench = name(i.enchantment)
	end
	if Class.isA(i, J.Armor) and i.glyph ~= nil then
		ench = name(i.glyph)
	end
	return table.concat(
		{ name(i), tostring(i:quantity()), tostring(i.cursed), tostring(i.cursedKnown), tostring(i:level()), ench },
		":"
	)
end

local function bundleOf(b: any): any
	local bb = Class.make(J.Bundle)
	b:storeInBundle(bb)
	local data = decode(bb:toString())
	data.id = nil
	return data
end

local function byPos(a: any, b: any): boolean
	if a.pos ~= b.pos then
		return a.pos < b.pos
	end
	return name(a) < name(b)
end

local LOG: { string } = {}
local listener = function(text: string): boolean
	table.insert(LOG, text)
	return false
end

local function snapshot(l: any, map0: { number }, nextInt: number): any
	local o: any = {}

	local seen, list = {}, {}
	local function add(c: any)
		if not seen[c] then
			seen[c] = true
			table.insert(list, c)
		end
	end
	for _, c in tracked do
		add(c)
	end
	for _, c in l.mobs do
		add(c)
	end
	local acting = Actor.chars()
	for _, c in acting do
		add(c)
	end
	table.sort(list, byPos)
	o.chars = {}
	for _, c in list do
		local j: any = {
			cls = name(c),
			pos = c.pos,
			HP = c.HP,
			HT = c.HT,
			alive = c:isAlive(),
			acting = acting:contains(c),
		}
		if Class.isA(c, J.Mob) then
			j.onLevel = l.mobs:contains(c)
			j.state = stateTag(c)
			j.target = c.target
			j.alignment = c.alignment:name()
		end
		j.buffs = {}
		for _, b in c:buffs() do
			table.insert(j.buffs, { cls = name(b), cd = Jm.f32(b:cooldown()), b = bundleOf(b) })
		end
		table.insert(o.chars, j)
	end

	local blobs = {}
	for _, b in l.blobs:values() do
		table.insert(blobs, b)
	end
	table.sort(blobs, function(a, b)
		return name(a) < name(b)
	end)
	o.blobs = {}
	for _, b in blobs do
		local cells = {}
		for i = 0, b.cur.length - 1 do
			if b.cur[i] ~= 0 then
				table.insert(cells, i .. ":" .. b.cur[i])
			end
		end
		local j: any = { cls = name(b), vol = b.volume, cells = table.concat(cells, ",") }
		if Class.isA(b, J.CorrosiveGas) then
			j.strength = b.strength
		end
		table.insert(o.blobs, j)
	end

	local heaps = {}
	for _, h in l.heaps:valueList() do
		table.insert(heaps, h)
	end
	table.sort(heaps, function(a, b)
		return a.pos < b.pos
	end)
	o.heaps = {}
	for _, h in heaps do
		local items = {}
		for _, i in h.items do
			table.insert(items, itemDesc(i))
		end
		table.insert(o.heaps, { pos = h.pos, type = h.type:name(), seen = h.seen, items = table.concat(items, ",") })
	end

	local map = {}
	for i = 0, l:length() - 1 do
		if l.map[i] ~= map0[i + 1] then
			table.insert(map, i .. ":" .. l.map[i])
		end
	end
	o.map = table.concat(map, ",")

	local traps = {}
	for _, t in l.traps:valueList() do
		table.insert(traps, t)
	end
	table.sort(traps, function(a, b)
		return a.pos < b.pos
	end)
	o.traps = {}
	for _, t in traps do
		table.insert(o.traps, { cls = name(t), b = bundleOf(t) })
	end

	o.log = {}
	for _, s in LOG do
		table.insert(o.log, hex(s))
	end

	local w = hero.belongings._weapon
	o.weapon = if w == nil then "null" else itemDesc(w)
	local armor = hero.belongings._armor
	o.armor = if armor == nil then "null" else itemDesc(armor)
	local visited, mapped = 0, 0
	for i = 0, l:length() - 1 do
		if l.visited[i] then
			visited += 1
		end
		if l.mapped[i] then
			mapped += 1
		end
	end
	o.visited = visited
	o.mapped = mapped
	local dropped = Dungeon.droppedItems:get(Dungeon.depth + 1)
	o.chasm = if dropped == nil then 0 else dropped:size()
	local pending = 0
	for _, a in Actor.all() do
		if not Class.isA(a, J.Char) and not Class.isA(a, J.Blob) and not Class.isA(a, J.Buff) then
			pending += 1
		end
	end
	o.pending = pending
	o.next = nextInt
	return o
end

-- ---------------- the environment of a case ----------------

local function world(test: () -> ()): () -> ()
	return function()
		local saved = {
			hero = Dungeon.hero,
			level = Dungeon.level,
			depth = Dungeon.depth,
			branch = Dungeon.branch,
			challenges = Dungeon.challenges,
			droppedItems = Dungeon.droppedItems,
			camera = J.Camera.main,
		}
		-- a game with no scene up, as the oracle's (Level.drop asks Game.scene())
		local game = J.Game.instance
		J.Game.instance = {}
		-- a curse or glyph that is not ported is reported when it cannot be made; quietly here
		local report = J.Game.reportException
		J.Game.reportException = function() end
		Dungeon.challenges = 0
		J.Camera.main = Class.make(J.Camera, 0, 0, 100, 100, 1)
		J.GLog.update:add(listener)
		local ok, err = xpcall(test, debug.traceback)
		J.GLog.update:remove(listener)
		J.Game.instance = game
		J.Game.reportException = report
		for k, v in saved do
			if k == "camera" then
				J.Camera.main = v
			else
				Dungeon[k] = v
			end
		end
		Actor.clear()
		J.Random.resetGenerators()
		J.Collections.r = nil
		if not ok then
			error(err, 0)
		end
	end
end

-- a curse or glyph the original names that the port cannot make yet reads as none
local function portedItems(list: string): string
	if list == "" then
		return list
	end
	local out = {}
	for entry in string.gmatch(list, "[^,]+") do
		local parts = string.split(entry, ":")
		if parts[6] ~= "-" and not J.has(parts[6]) then
			parts[6] = "-"
		end
		table.insert(out, table.concat(parts, ":"))
	end
	return table.concat(out, ",")
end

local function expected(text: string): any
	local e = decode(text)
	for _, c in e.chars do
		for _, b in c.buffs do
			b.cd = Jm.f32(tonumber(b.cd) :: number)
		end
	end
	for _, h in e.heaps do
		h.items = portedItems(h.items)
	end
	if e.weapon ~= "null" then
		e.weapon = portedItems(e.weapon)
	end
	if e.armor ~= "null" then
		e.armor = portedItems(e.armor)
	end
	return e
end

local function runAct(line: string): string?
	local w = words(line)
	local trapName, lay = w[2], w[3]
	local depth, seed = tonumber(w[4]) :: number, tonumber(w[5]) :: number
	local json = string.match(line, "^act %S+ %S+ %S+ %S+ (.*)$") :: string
	local what = `{trapName} {lay} depth {depth} seed {seed}`

	Dungeon.depth = depth
	Dungeon.branch = 0
	Dungeon.droppedItems = Class.make(J.SparseArray)
	-- kills and hazard kills count towards badges: each case starts from none, as the oracle's
	J.Statistics.reset()
	local l = layout(lay)
	local trap = Class.make(J[trapName])
	l:setTrap(trap, T)
	local map0 = {}
	for i = 0, l:length() - 1 do
		map0[i + 1] = l.map[i]
	end
	table.clear(LOG)

	local Random = J.Random
	local nextInt = -1
	-- java.util.Collections.shuffle(list) draws from Collections' own static generator, which the
	-- oracle fixes to new java.util.Random(31 * seed) for each case
	J.Collections.r = Random.JRandom.fromLong(0, 31 * seed)
	Random.pushGenerator(seed)
	local ok, err = xpcall(function()
		trap:trigger()
		-- the actor a dart or grim trap queues to show its effect
		local pending = {}
		for _, a in Actor.all() do
			if not Class.isA(a, J.Char) and not Class.isA(a, J.Blob) and not Class.isA(a, J.Buff) then
				table.insert(pending, a)
			end
		end
		for _, a in pending do
			a:act()
		end
		local pit = hero:buff(J.PitfallTrap.DelayedPit)
		if pit ~= nil then
			pit:act()
		end
		nextInt = Random.Int(1000)
	end, debug.traceback)
	Random.popGenerator()
	if not ok then
		return what .. ": " .. tostring(err)
	end

	local out = {}
	diff(expected(json), snapshot(l, map0, nextInt), "", out)
	if #out > 0 then
		return what .. ": " .. table.concat(out, "; ")
	end
	return nil
end

local tests = {}

local function acts(filter: (string) -> boolean): () -> ()
	return world(function()
		local fails, n = {}, 0
		for _, line in tagged("act") do
			if filter(words(line)[2]) then
				n += 1
				local bad = runAct(line)
				if bad ~= nil then
					table.insert(fails, bad)
				end
			end
		end
		check(n > 0, "no cases")
		check(#fails == 0, `{#fails} of {n} cases differ:\n` .. table.concat(fails, "\n", 1, math.min(#fails, 4)))
	end)
end

local SEWER = {
	AlarmTrap = true,
	ChillingTrap = true,
	ConfusionTrap = true,
	FlockTrap = true,
	GatewayTrap = true,
	OozeTrap = true,
	ShockingTrap = true,
	SummoningTrap = true,
	TeleportationTrap = true,
	ToxicTrap = true,
	WornDartTrap = true,
}

tests["the eleven sewer traps do what the original's do"] = acts(function(n)
	return SEWER[n] == true
end)

tests["every other trap does what the original's does"] = acts(function(n)
	return SEWER[n] == nil
end)

tests["each trap's fields, name, desc and bundle are the original's"] = function()
	local n = 0
	for _, line in tagged("info") do
		local w = words(line)
		local t = Class.make(J[w[2]])
		local got = {
			"color=" .. t.color,
			"shape=" .. t.shape,
			"canBeHidden=" .. tostring(t.canBeHidden),
			"canBeSearched=" .. tostring(t.canBeSearched),
			"avoidsClosedSpaces=" .. tostring(t.avoidsClosedSpaces),
			"disarmedByActivation=" .. tostring(t.disarmedByActivation),
			"active=" .. tostring(t.active),
			"visible=" .. tostring(t.visible),
			"reclaimed=" .. tostring(t.reclaimed),
			"pos=" .. t.pos,
			"name=" .. hex(t:name()),
			"desc=" .. hex(t:desc()),
		}
		t.active = false
		table.insert(got, "inactive=" .. hex(t:desc()))
		t.active = true
		t:set(37)
		t.visible = true
		for i, g in got do
			check(w[i + 2] == g, `{w[2]}: {g} ~= {w[i + 2]}`)
		end
		local b = string.match(w[#got + 3], "^bundle=(.*)$") :: string
		same(decode(b), bundleOf(t), w[2] .. " bundle")
		-- and back
		local bb = Class.make(J.Bundle)
		t:storeInBundle(bb)
		local back = Class.make(J[w[2]])
		back:restoreFromBundle(bb)
		same(decode(b), bundleOf(back), w[2] .. " restored")
		n += 1
	end
	check(n == 33, "33 traps, got " .. n)
end

tests["GuardianTrap.Guardian is the original's at each depth"] = world(function()
	for _, line in tagged("guardian") do
		local w = words(line)
		Dungeon.depth = tonumber(w[2]) :: number
		local g = Class.make(J.GuardianTrap.Guardian)
		local props = {}
		for _, p in g._properties do
			table.insert(props, p:name())
		end
		table.sort(props)
		local got = {
			"guardian",
			w[2],
			"HP=" .. g.HP,
			"HT=" .. g.HT,
			"def=" .. g._defenseSkill,
			"EXP=" .. g.EXP,
			"maxLvl=" .. g.maxLvl,
			"levelGenStatue=" .. tostring(g.levelGenStatue),
			"state=" .. stateTag(g),
			"alignment=" .. g.alignment:name(),
			"props=" .. table.concat(props, ","),
		}
		g.sprite = fakeSprite()
		for _, st in { g.SLEEPING, g.WANDERING, g.HUNTING, g.FLEEING, g.PASSIVE } do
			g.state = st
			g:beckon(50 + Dungeon.depth)
			table.insert(got, "beckon=" .. stateTag(g) .. ":" .. g.target)
		end
		check(table.concat(got, " ") == line, "\n" .. table.concat(got, " ") .. "\n" .. line)
	end
end)

tests["PitfallTrap.DelayedPit stores and restores as the original's"] = function()
	local pits = tagged("pit")
	local DelayedPit = J.PitfallTrap.DelayedPit
	local p = Class.make(DelayedPit)
	same(decode(string.sub(pits[1], 5)), bundleOf(p), "empty")
	local positions = Class.make(J.ArrayList)
	for _, c in { 30, 31, 55 } do
		positions:add(c)
	end
	p:setPositions(positions)
	p.depth = 4
	p.branch = 0
	p.ignoreAllies = true
	same(decode(string.sub(pits[2], 5)), bundleOf(p), "with positions")
	local bb = Class.make(J.Bundle)
	p:storeInBundle(bb)
	local back = Class.make(DelayedPit)
	back:restoreFromBundle(bb)
	same(decode(string.sub(pits[2], 5)), bundleOf(back), "restored")
end

tests.__cleanup = function()
	for _, f in unstub do
		f()
	end
	Class.forget(MagicMissileStub)
	for _, cls in made do
		Class.forget(cls)
	end
	rawset(J, "MissileSprite", realMissileSprite)
end

return tests
