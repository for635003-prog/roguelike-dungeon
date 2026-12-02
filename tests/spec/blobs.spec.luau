-- Blobs and plants against the original: every case in tests/fixtures/blobs.txt, printed by
-- tools/oracle/BlobsOracle.java from the original built headless (bash tools/oracle/run-blobs.sh),
-- is replayed on the port with the same seed, map, characters and seeds, and must give the same
-- volume, area, cur and off for every blob after every turn, the same map, flags, plants,
-- characters (HP, paralysis, roots, buffs in order with their times), bundles, texts and prices,
-- and the same next number from the generator, which shows the same random draws were made. The
-- blob and plant bundles of tests/fixtures/levels/seed-*.json are a second check: each one is
-- restored and stored again and must come out as the original wrote it. The "cells" cases run
-- Level.occupyCell, pressCell and beforeTransition on webs, the sacrificial fire, plants and test
-- traps, with Swiftthistle's time bubble on the hero or not, and compare the same state after each
-- step, plus the traps, the bubble's delayed presses and the number of actors.
--
-- The buffs blobs and plants put on characters come with the buffs packages. Until they are
-- ported this spec fakes them with the original's names and, where the cases depend on it, the
-- original's code: their durations and type, and what attaching does (Burning and Chill take each
-- other off, Frost takes both off and paralyses, Paralysis paralyses, Roots roots what is not
-- flying, the set() of Poison and Corrosion). A buff that is ported is used as it is.
--
-- What the oracle cannot run headless, and so is not compared: SacrificialFire's evolve (it pours
-- from the emitter a scene gives it), Rotberry's wither and BlandfruitBush's activate (they call
-- the dropped heap's sprite, which only a scene makes), triggers on the hero (Hero is not ported:
-- the hero here only stands walled in a corner), and the seeds' images until ItemSpriteSheet is
-- ported. Mageroyal on a character needs PotionOfHealing and runs once it is ported.
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local L = require("../lib/load")
local J = L.shared("J")
local Class = J.Class
local Jm = J.Jm

-- Messages' static initializer reads the language from SPDSettings: English while it loads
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

local Actor = J.Actor
local Buff = J.Buff
local FlavourBuff = J.FlavourBuff
local Char = J.Char
local Random = J.Random
local Dungeon = J.Dungeon
local Blob = J.Blob
local Terrain = J.Terrain

local P = "com.shatteredpixel.shatteredpixeldungeon."

local function check(cond: boolean, msg: string)
	if not cond then
		error(msg, 2)
	end
end

-- every class this spec makes, forgotten after it: several carry the original's names
local made: { any } = {}
local function newClass(full: string, super: any?): any
	local cls = Class.new(full, super)
	table.insert(made, cls)
	return cls
end

-- ---------------- the buffs, faked until they are ported ----------------

local installed: { [string]: any } = {} -- J key -> the value it had
local function install(key: string, cls: any)
	installed[key] = rawget(J, key)
	rawset(J, key, cls)
end

local function buffClass(simple: string, flavour: boolean, duration: number?, key: string?): any
	local jkey = key or simple
	if J.has(jkey) then
		-- ported: the real one
		return if key then J.get(key) else J[simple]
	end
	local super = if flavour then FlavourBuff else Buff
	local cls = newClass(P .. "actors.buffs." .. simple, super)
	cls.DURATION = duration
	install(jkey, cls)
	return cls
end

local Burning = buffClass("Burning", false, 8)
local Chill = buffClass("Chill", true, 10)
local Frost = buffClass("Frost", true, 10)
local Paralysis = buffClass("Paralysis", true, 10)
local Roots = buffClass("Roots", true, 5)
local Vertigo = buffClass("Vertigo", true, 10)
buffClass("Blindness", true, 10)
buffClass("Cripple", true, 10)
buffClass("Bless", true, 30)
local Poison = buffClass("Poison", false)
local Corrosion = buffClass("Corrosion", false, nil, "spd/actors/buffs/Corrosion")

local function isFake(cls: any): boolean
	return table.find(made, cls) ~= nil
end

if isFake(Burning) then
	function Burning:init()
		Buff.init(self)
		self.left = 0
	end
	function Burning:attachTo(target: any): boolean
		Buff.detach(target, Chill)
		return Buff.attachTo(self, target)
	end
	function Burning:reignite(ch: any, duration: number?)
		duration = duration or Burning.DURATION
		if self.left < duration then
			self.left = duration
			ch.needsIncomingDOTUpdate = true
		end
		self.acted = false
	end
end
if isFake(Chill) then
	function Chill:attachTo(target: any): boolean
		Buff.detach(target, Burning)
		return FlavourBuff.attachTo(self, target)
	end
end
if isFake(Frost) then
	function Frost:attachTo(target: any): boolean
		Buff.detach(target, Burning)
		if FlavourBuff.attachTo(self, target) then
			target.paralysed += 1
			Buff.detach(target, Chill)
			return true
		end
		return false
	end
	function Frost:detach(cl: any?)
		if cl ~= nil then
			return Buff.detach(self, cl)
		end
		FlavourBuff.detach(self)
		if self.target.paralysed > 0 then
			self.target.paralysed -= 1
		end
	end
end
if isFake(Paralysis) then
	function Paralysis:attachTo(target: any): boolean
		if FlavourBuff.attachTo(self, target) then
			target.paralysed += 1
			return true
		end
		return false
	end
	function Paralysis:detach(cl: any?)
		if cl ~= nil then
			return Buff.detach(self, cl)
		end
		FlavourBuff.detach(self)
		if self.target.paralysed > 0 then
			self.target.paralysed -= 1
		end
	end
end
if isFake(Roots) then
	function Roots:attachTo(target: any): boolean
		if not target.flying and FlavourBuff.attachTo(self, target) then
			target.rooted = true
			return true
		end
		return false
	end
end
if isFake(Poison) then
	function Poison:init()
		Buff.init(self)
		self.left = 0
	end
	function Poison:set(duration: number)
		self.left = math.max(duration, self.left)
	end
end
if isFake(Corrosion) then
	function Corrosion:init()
		Buff.init(self)
		self.left = 0
		self.damage = 1
		self.source = nil
	end
	function Corrosion:set(duration: number, damage: number, source: any?)
		self.left = math.max(duration, self.left)
		if self.damage < damage then
			self.damage = damage
		end
		self.source = source
	end
end

-- ---------------- the characters ----------------

local TestChar = newClass("BlobsOracle$TestChar", Char)
function TestChar:init(tag: string)
	Char.init(self)
	self.tag = tag
	self.alignment = Char.Alignment.ENEMY
	self.HT = 20
	self.HP = 20
end
function TestChar:name(): string
	return self.tag
end

-- the hero, walled in a pocket where it sees none of the cases: what blobs and plants ask of it
local TestHero = newClass("BlobsOracle$TestHero", TestChar)
function TestHero:hasTalent(_t: any): boolean
	return false
end
function TestHero:pointsInTalent(_t: any): number
	return 0
end
function TestHero:interrupt() end

-- Dungeon.observe needs the hero package; here the hero sees nothing the cases use
local observed = 0
local savedObserve = Dungeon.observe
Dungeon.observe = function()
	observed += 1
end

-- ---------------- the level ----------------

local W, H = 12, 10
local HERO_CELL = (W - 2) + (H - 2) * W

local function c(x: number, y: number): number
	return x + y * W
end

local function room(cells: { any }): any
	local l = Class.make(J.SewerLevel)
	l.transitions = Class.make(J.ArrayList)
	l.mobs = Class.make(J.HashSet)
	l.heaps = Class.make(J.SparseArray)
	l.blobs = Class.make(J.HashMap)
	l.plants = Class.make(J.SparseArray)
	l.traps = Class.make(J.SparseArray)
	l.customTiles = Class.make(J.ArrayList)
	l.customTerrain = Class.make(J.ArrayList)
	l.customWalls = Class.make(J.ArrayList)
	l:setSize(W, H)
	for i = 0, l:length() - 1 do
		local x, y = i % W, i // W
		l.map[i] = if x == 0 or y == 0 or x == W - 1 or y == H - 1 then Terrain.WALL else Terrain.EMPTY
	end
	l.map[HERO_CELL - 1] = Terrain.WALL
	l.map[HERO_CELL - W] = Terrain.WALL
	l.map[HERO_CELL - W - 1] = Terrain.WALL
	for _, cell in cells do
		l.map[cell[1]] = cell[2]
	end
	l:buildFlagMaps()
	l:cleanWalls()
	Dungeon.level = l
	local hero = Class.make(TestHero, "hero")
	hero.pos = HERO_CELL
	Dungeon.hero = hero
	Actor.clear()
	return l
end

-- ---------------- what is compared ----------------

local function arr(a: any): { any }
	local out = {}
	if a ~= nil then
		for i = 0, a.length - 1 do
			out[i + 1] = a[i]
		end
	end
	return out
end

local function bools(a: any): { number }
	local out = {}
	for i = 0, a.length - 1 do
		out[i + 1] = if a[i] then 1 else 0
	end
	return out
end

local function blobState(b: any): any
	return {
		class = Class.simpleName(Class.of(b) :: any),
		volume = b.volume,
		area = { b.area.left, b.area.top, b.area.right, b.area.bottom },
		cur = arr(b.cur),
		off = arr(b.off),
		time = Jm.fstr(b.time),
	}
end

local function buffList(ch: any): { string }
	local out = {}
	for _, b in ch:buffs() do
		table.insert(out, Class.simpleName(Class.of(b) :: any) .. ":" .. Jm.fstr(b:cooldown()))
	end
	return out
end

local function charList(chars: { any }): { any }
	local out = {}
	for _, ch in chars do
		table.insert(
			out,
			{ tag = ch.tag, HP = ch.HP, paralysed = ch.paralysed, rooted = ch.rooted, buffs = buffList(ch) }
		)
	end
	return out
end

local function plantList(l: any): { string }
	local out = {}
	for _, p in l.plants:valueList() do
		table.insert(out, Class.simpleName(Class.of(p) :: any) .. ":" .. p.pos)
	end
	return out
end

local function blobList(l: any, order: { any }): { any }
	local out = {}
	for _, cls in order do
		local b = l.blobs:get(cls)
		if b ~= nil then
			table.insert(out, blobState(b))
		end
	end
	return out
end

-- deep equality, numbers as floats (Java prints a float's double)
local function same(a: any, b: any): boolean
	if type(a) == "number" and type(b) == "number" then
		return a == b or Jm.f32(a) == Jm.f32(b)
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not same(v, b[k]) then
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

local function show(v: any): string
	return serde.encode("json", v)
end

local function eq(got: any, want: any, what: string)
	if not same(got, want) then
		error(string.format("%s:\n  got  %s\n  want %s", what, show(got), show(want)), 2)
	end
end

-- ---------------- the fixture ----------------

local lines: { any } = {}
for line in string.gmatch(fs.readFile("tests/fixtures/blobs.txt"), "[^\r\n]+") do
	table.insert(lines, serde.decode("json", line))
end
local function ofKind(kind: string): { any }
	local out = {}
	for _, l in lines do
		if l.kind == kind then
			table.insert(out, l)
		end
	end
	return out
end

-- ---------------- the evolve cases, as BlobsOracle sets them up ----------------

local function cls(name: string): any
	return J[name]
end

local setups: { [string]: (any) -> () } = {
	smoke = function(l)
		Blob.seed(c(3, 4), 40, J.SmokeScreen, l)
	end,
	confusion = function(l)
		Blob.seed(c(4, 4), 30, J.ConfusionGas, l)
	end,
	toxic = function(l)
		Blob.seed(c(3, 3), 60, J.ToxicGas, l)
	end,
	paralytic = function(l)
		Blob.seed(c(4, 5), 25, J.ParalyticGas, l)
	end,
	stench = function(l)
		Blob.seed(c(5, 5), 20, J.StenchGas, l)
	end,
	corrosive = function(l)
		Blob.seed(c(3, 2), 30, J.CorrosiveGas, l):setStrength(3, J.ToxicGas)
	end,
	fire = function(l)
		l:plant(Class.make(J.Sungrass.Seed), c(7, 4))
		Blob.seed(c(2, 2), 4, J.Fire, l)
	end,
	fire_freezing = function(l)
		Blob.seed(c(2, 2), 4, J.Fire, l)
		for dx = -1, 1 do
			for dy = -1, 1 do
				Blob.seed(c(4 + dx, 3 + dy), 4, J.Freezing, l)
			end
		end
	end,
	freezing = function(l)
		for dx = -1, 2 do
			for dy = -1, 1 do
				Blob.seed(c(5 + dx, 5 + dy), 8, J.Freezing, l)
			end
		end
	end,
	electricity = function(l)
		Blob.seed(c(2, 2), 5, J.Electricity, l)
		Blob.seed(c(3, 6), 3, J.Electricity, l)
	end,
	web = function(l)
		Blob.seed(c(3, 3), 3, J.Web, l)
		Blob.seed(c(4, 3), 5, J.Web, l)
		Blob.seed(c(5, 6), 2, J.Web, l)
	end,
	regrowth = function(l)
		Blob.seed(c(4, 4), 60, J.Regrowth, l)
	end,
	foliage = function(l)
		for x = 3, 6 do
			for y = 3, 4 do
				Blob.seed(c(x, y), 1, J.Foliage, l)
			end
		end
		Blob.seed(c(6, 5), 3, J.Fire, l)
	end,
	stormcloud = function(l)
		Blob.seed(c(4, 4), 30, J.StormCloud, l)
		Blob.seed(c(3, 3), 2, J.Fire, l)
	end,
	inferno_blizzard = function(l)
		Blob.seed(c(3, 3), 20, J.Inferno, l)
		Blob.seed(c(7, 4), 20, J.Blizzard, l)
	end,
	goowarn = function(l)
		Blob.seed(c(4, 4), 3, J.GooWarn, l)
		Blob.seed(c(4, 4), 5, J.GooWarn, l)
		Blob.seed(c(4, 4), 2, J.GooWarn, l)
		Blob.seed(c(5, 4), 2, J.GooWarn, l)
	end,
	still = function(l)
		Blob.seed(c(2, 2), 1, J.Alchemy, l)
		Blob.seed(c(5, 5), 3, J.WaterOfHealth, l)
		Blob.seed(c(1, 1), 2, J.WaterOfAwareness, l)
		Blob.seed(c(8, 6), 2, J.WaterOfAwareness, l)
	end,
	vaultflametraps = function(l)
		local v = Blob.seed(c(3, 3), 2, J.VaultFlameTraps, l)
		v.afterTriggerCooldowns[c(3, 3)] = 3
		v.triggersAfterCooldown[c(3, 3)] = 2
		v.afterTriggerCooldowns[c(6, 6)] = 2
		v.triggersAfterCooldown[c(6, 6)] = 1
	end,
	-- fire burning along webs: Level.destroy clears each web it burns, Web.clear updates the flags
	web_fire = function(l)
		Blob.seed(c(3, 3), 20, J.Web, l)
		Blob.seed(c(4, 3), 20, J.Web, l)
		Blob.seed(c(5, 3), 20, J.Web, l)
		Blob.seed(c(2, 3), 3, J.Fire, l)
	end,
}

local function runEvolve(case: any)
	Random.pushGenerator(case.seed)
	local ok, err = pcall(function()
		local cells = {}
		for _, cell in case.cells do
			table.insert(cells, { cell[1], cell[2] })
		end
		local l = room(cells)
		local chars = {}
		for i, at in case.chars do
			local ch = Class.make(TestChar, "C" .. (i - 1))
			ch.pos = at[1]
			ch.flying = at[2] == 1
			Actor.add(ch)
			table.insert(chars, ch)
		end
		setups[case.case](l)
		local order = {}
		for _, name in case.order do
			table.insert(order, cls(name))
		end
		eq(blobList(l, order), case.start, case.case .. " start")
		for t, step in case.steps do
			for _, k in order do
				local b = l.blobs:get(k)
				if b ~= nil then
					b:act()
				end
			end
			local where = case.case .. " turn " .. t
			eq(blobList(l, order), step.blobs, where .. " blobs")
			eq(arr(l.map), step.map, where .. " map")
			eq(bools(l.solid), step.solid, where .. " solid")
			eq(bools(l.flamable), step.flamable, where .. " flamable")
			eq(plantList(l), step.plants, where .. " plants")
			eq(charList(chars), step.chars, where .. " chars")
		end
		eq(Random.Int(), case.next, case.case .. " next")
	end)
	Random.popGenerator()
	if not ok then
		error(err, 0)
	end
end

local tests: { [string]: any } = {}

for _, case in ofKind("evolve") do
	tests["evolve: " .. case.case .. " turn by turn as the original"] = function()
		runEvolve(case)
	end
end

-- ---------------- cells occupied and pressed, as BlobsOracle runs them ----------------

local Trap = J.Trap
local TestTrap = newClass("BlobsOracle$TestTrap", Trap)
function TestTrap:init()
	Trap.init(self)
	self.fired = 0
end
function TestTrap:activate()
	self.fired += 1
end

local function trapList(l: any): { string }
	local out = {}
	for _, t in l.traps:valueList() do
		table.insert(out, string.format("%d:%s:%s:%d", t.pos, tostring(t.active), tostring(t.visible), t.fired))
	end
	return out
end

-- the delayed presses of the hero's time bubble, "none" when it has none
local function pressList(): any
	local b = Dungeon.hero:buff(J.Swiftthistle.TimeBubble)
	if b == nil then
		return "none"
	end
	local out = {}
	for _, cell in b.presses do
		table.insert(out, cell)
	end
	return out
end

local function bubbleSteps(l: any, chars: { any }, snap: (string) -> (), leave: boolean)
	l:plant(Class.make(J.Sungrass.Seed), c(3, 3))
	l:plant(Class.make(J.Firebloom.Seed), c(5, 3))
	l:plant(Class.make(J.Icecap.Seed), c(7, 5))
	-- Rotberry's wither drops an item through the heap's sprite: only where it is not triggered
	if leave then
		l:plant(Class.make(J.Rotberry.Seed), c(7, 3))
	end
	l:setTrap(Class.make(TestTrap), c(3, 6))
	local stays = Class.make(TestTrap)
	stays.disarmedByActivation = false
	l:setTrap(stays, c(5, 6))
	Buff.affect(Dungeon.hero, J.Swiftthistle.TimeBubble):reset()
	snap("planted")
	l:occupyCell(chars[1])
	l:pressCell(c(5, 3))
	if leave then
		l:pressCell(c(7, 3))
	end
	l:pressCell(c(3, 6))
	l:pressCell(c(5, 6))
	l:pressCell(c(3, 3))
	snap("pressed")
	if leave then
		J.Level.beforeTransition()
		snap("left the floor")
	else
		Dungeon.hero:buff(J.Swiftthistle.TimeBubble):processTime(8)
		snap("ran out")
		-- the actor triggerPresses adds (a plain Actor with its own act), acted as the loop would
		local plain = {}
		for _, a in Actor.all() do
			if Class.of(a) == Actor then
				table.insert(plain, a)
			end
		end
		for _, a in plain do
			a:act()
		end
		snap("presses triggered")
	end
end

local cellSteps: { [string]: (any, { any }, (string) -> ()) -> () } = {
	occupy = function(l, chars, snap)
		Blob.seed(c(3, 3), 5, J.Web, l)
		Blob.seed(c(4, 3), 5, J.Web, l)
		Blob.seed(c(6, 6), 4, J.Web, l)
		Blob.seed(c(5, 5), 10, J.SacrificialFire, l)
		snap("seeded")
		l:occupyCell(chars[1])
		snap("C0 onto a web")
		l:occupyCell(chars[2])
		snap("C1 flying onto a web")
		l:occupyCell(chars[3])
		snap("C2 onto the sacrificial fire")
		l:occupyCell(chars[3])
		snap("C2 again")
		l:occupyCell(chars[4])
		snap("C3 onto nothing")
		l:pressCell(c(6, 6))
		snap("web pressed hard")
		Blob.seed(c(7, 3), 3, J.Web, l)
		snap("web seeded again")
		l.blobs:get(J.Web):clear(c(7, 3))
		snap("web cleared")
		Blob.seed(c(7, 4), 3, J.Web, l)
		l.blobs:get(J.Web):fullyClear()
		snap("web fully cleared")
	end,
	bubble_expire = function(l, chars, snap)
		bubbleSteps(l, chars, snap, false)
	end,
	bubble_leave = function(l, chars, snap)
		bubbleSteps(l, chars, snap, true)
	end,
}

local function runCells(case: any)
	Random.pushGenerator(case.seed)
	local ok, err = pcall(function()
		local cells = {}
		for _, cell in case.cells do
			table.insert(cells, { cell[1], cell[2] })
		end
		local l = room(cells)
		local chars = {}
		for i, at in case.chars do
			local ch = Class.make(TestChar, "C" .. (i - 1))
			ch.pos = at[1]
			ch.flying = at[2] == 1
			Actor.add(ch)
			table.insert(chars, ch)
		end
		local order = {}
		for _, name in case.order do
			table.insert(order, cls(name))
		end
		local n = 0
		local function snap(label: string)
			n += 1
			local want = case.snaps[n]
			check(want ~= nil, case.case .. ": more steps than the original's: " .. label)
			local where = case.case .. ": " .. label
			eq(label, want.label, where .. " label")
			eq(blobList(l, order), want.blobs, where .. " blobs")
			eq(arr(l.map), want.map, where .. " map")
			eq(bools(l.solid), want.solid, where .. " solid")
			eq(bools(l.flamable), want.flamable, where .. " flamable")
			eq(plantList(l), want.plants, where .. " plants")
			eq(trapList(l), want.traps, where .. " traps")
			eq(charList(chars), want.chars, where .. " chars")
			eq(pressList(), want.presses, where .. " presses")
			eq(Actor.all():size(), want.actors, where .. " actors")
		end
		local steps = cellSteps[case.case]
		check(steps ~= nil, "no steps for cells case " .. case.case)
		steps(l, chars, snap)
		eq(n, #case.snaps, case.case .. " steps")
		eq(Random.Int(), case.next, case.case .. " next")
	end)
	Random.popGenerator()
	if not ok then
		error(err, 0)
	end
end

for _, case in ofKind("cells") do
	tests["cells: " .. case.case .. " step by step as the original"] = function()
		runCells(case)
	end
end

-- ---------------- plants triggered ----------------

local function seedOf(name: string): any
	return Class.make(J[name].Seed)
end

tests["plants: planted and triggered, on a character or no one, as the original"] = function()
	local ran = 0
	for _, case in ofKind("plant") do
		if case.plant == "Mageroyal" and case.onChar and not J.has("PotionOfHealing") then
			continue
		end
		Random.pushGenerator(case.seed)
		local ok, err = pcall(function()
			local p = c(4, 4)
			local cells = if case.water
				then { { p, Terrain.WATER }, { c(5, 4), Terrain.HIGH_GRASS } }
				else { { p, Terrain.HIGH_GRASS }, { c(3, 4), Terrain.WATER } }
			local l = room(cells)
			local chars = {}
			if case.onChar then
				local ch = Class.make(TestChar, "C0")
				ch.pos = p
				Actor.add(ch)
				table.insert(chars, ch)
				Buff.affect(ch, Vertigo, 3)
			end
			local near = Class.make(TestChar, "C1")
			near.pos = c(5, 4)
			Actor.add(near)
			table.insert(chars, near)
			local where =
				string.format("%s onChar=%s water=%s", case.plant, tostring(case.onChar), tostring(case.water))
			local plant = l:plant(seedOf(case.plant), p)
			eq(Class.simpleName(Class.of(plant) :: any) .. ":" .. plant.pos, case.planted, where .. " planted")
			eq(arr(l.map), case.mapPlanted, where .. " map when planted")
			plant:trigger()
			eq(arr(l.map), case.map, where .. " map")
			eq(plantList(l), case.plants, where .. " plants")
			eq(charList(chars), case.chars, where .. " chars")
			local classes = {}
			for k in l.blobs do
				table.insert(classes, k)
			end
			table.sort(classes, function(a, b)
				return Class.simpleName(a) < Class.simpleName(b)
			end)
			eq(blobList(l, classes), case.blobs, where .. " blobs")
			eq(Actor.all():size(), case.actors, where .. " actors")
			local extra = {}
			for _, ch in chars do
				local a = ch:buff(J.Earthroot.Armor)
				if a ~= nil then
					extra[ch.tag .. ".armor"] = a._level .. ":" .. a.pos
				end
				local h = ch:buff(J.Sungrass.Health)
				if h ~= nil then
					extra[ch.tag .. ".health"] = h.level .. ":" .. h.pos
				end
				local t = ch:buff(J.Swiftthistle.TimeBubble)
				if t ~= nil then
					extra[ch.tag .. ".bubble"] = Jm.fstr(t.left)
				end
			end
			eq(extra, case.extra, where .. " plant buffs")
			eq(Random.Int(), case.next, where .. " next")
		end)
		Random.popGenerator()
		if not ok then
			error(err, 0)
		end
		ran += 1
	end
	check(ran >= 40, "plant cases ran: " .. ran)
end

tests["Rotberry.activate seeds toxic gas as the original"] = function()
	for _, case in ofKind("rotberry") do
		Random.pushGenerator(200 + (if case.onChar then 1 else 0))
		local ok, err = pcall(function()
			local l = room({})
			if case.onChar then
				local ch = Class.make(TestChar, "C0")
				ch.pos = c(4, 4)
				Actor.add(ch)
			end
			local r = Class.make(J.Rotberry)
			r.pos = c(4, 4)
			r:activate(Actor.findChar(r.pos))
			eq(blobList(l, { J.ToxicGas }), case.blobs, "rotberry blobs")
			eq(Actor.all():size(), case.actors, "rotberry actors")
			eq(Random.Int(), case.next, "rotberry next")
		end)
		Random.popGenerator()
		if not ok then
			error(err, 0)
		end
	end
end

-- ---------------- bundles ----------------

local BLOBS = {
	"Alchemy",
	"Blizzard",
	"ConfusionGas",
	"CorrosiveGas",
	"Electricity",
	"Fire",
	"Foliage",
	"Freezing",
	"GooWarn",
	"Inferno",
	"ParalyticGas",
	"Regrowth",
	"SacrificialFire",
	"SmokeScreen",
	"StenchGas",
	"StormCloud",
	"ToxicGas",
	"VaultFlameTraps",
	"WaterOfAwareness",
	"WaterOfHealth",
	"Web",
}
local PLANTS = {
	"Blindweed",
	"Earthroot",
	"Fadeleaf",
	"Firebloom",
	"Icecap",
	"Mageroyal",
	"Sorrowmoss",
	"Starflower",
	"Stormvine",
	"Sungrass",
	"Swiftthistle",
}

tests["storeInBundle: every blob, plant and plant buff as the original"] = function()
	local want = {}
	for _, l in ofKind("bundle") do
		want[l.case] = serde.decode("json", l.json)
	end
	local count = 0
	local function bundle(name: string, b: any)
		local out = Class.make(J.Bundle)
		b:storeInBundle(out)
		check(want[name] ~= nil, "no fixture for " .. name)
		eq(serde.decode("json", out:toString()), want[name], "bundle " .. name)
		count += 1
	end

	Random.pushGenerator(300)
	local ok, err = pcall(function()
		for _, name in BLOBS do
			local l = room({})
			local bc = J[name]
			bundle(name .. ":empty", Class.make(bc))
			local b = Blob.seed(c(3, 4), 9, bc, l)
			Blob.seed(c(6, 5), 4, bc, l)
			bundle(name .. ":seeded", b)
			if name ~= "SacrificialFire" then
				b:act()
				bundle(name .. ":acted", b)
			end
		end
		local l = room({})
		local g = Blob.seed(c(3, 3), 5, J.CorrosiveGas, l)
		g:setStrength(4, J.Electricity)
		g:setStrength(2)
		bundle("CorrosiveGas:strength", g)
		g:setStrength(6)
		bundle("CorrosiveGas:nosource", g)
		local v = Blob.seed(c(3, 3), 2, J.VaultFlameTraps, l)
		v.afterTriggerCooldowns[c(3, 3)] = 4
		v.curCooldowns[c(3, 3)] = 1
		v.triggersAfterCooldown[c(3, 3)] = 3
		bundle("VaultFlameTraps:cooldowns", v)
		local s = Blob.seed(c(4, 4), 14, J.SacrificialFire, l)
		bundle("SacrificialFire:noprize", s)

		for _, name in PLANTS do
			bundle(name, seedOf(name):couch(c(5, 6), l))
		end
		bundle("Rotberry", seedOf("Rotberry"):couch(c(2, 3), l))
		bundle("BlandfruitBush", seedOf("BlandfruitBush"):couch(c(3, 3), l))

		Actor.resetNextID()
		local ch = Class.make(TestChar, "C0")
		ch.pos = c(4, 4)
		Actor.add(ch)
		Buff.affect(ch, J.Earthroot.Armor):level(17)
		bundle("Earthroot$Armor", ch:buff(J.Earthroot.Armor))
		Buff.affect(ch, J.Sungrass.Health):boost(20)
		ch:buff(J.Sungrass.Health):act()
		bundle("Sungrass$Health", ch:buff(J.Sungrass.Health))
		local t = Buff.affect(ch, J.Swiftthistle.TimeBubble)
		t:reset()
		t:setDelayedPress(c(2, 2))
		t:setDelayedPress(c(3, 2))
		t:setDelayedPress(c(2, 2))
		t:processTime(1.5)
		bundle("Swiftthistle$TimeBubble", t)
		eq(Random.Int(), ofKind("bundlenext")[1].next, "bundles next")
	end)
	Random.popGenerator()
	if not ok then
		error(err, 0)
	end
	eq(count, #ofKind("bundle"), "bundles compared")
end

tests["restoreFromBundle then storeInBundle gives the original's bundle back"] = function()
	local Bundle = J.Bundle
	for _, l in ofKind("bundle") do
		local name = string.match(l.case, "^([^:]+)") :: string
		local simple = string.match(name, "%$(.+)$")
		local cl = if simple then J[string.match(name, "^[^%$]+") :: string][simple] else J[name]
		local data = serde.decode("json", l.json)
		-- Blob.storeInBundle measures the level it is on
		room({})
		local obj = Class.make(cl)
		obj:restoreFromBundle(Bundle.read(l.json))
		local out = Class.make(Bundle)
		obj:storeInBundle(out)
		eq(serde.decode("json", out:toString()), data, "round trip " .. l.case)
	end
end

-- ---------------- fields, names, texts, prices ----------------

tests["seeds and plants: fields, names, texts and prices as the original"] = function()
	local saved = Dungeon.hero
	Dungeon.hero = nil
	local ok, err = pcall(function()
		local sheet = J.has("ItemSpriteSheet")
		for _, w in ofKind("seed") do
			local s = seedOf(w.plant)
			local where = "seed " .. w.plant
			eq(s:name(), w.name, where .. " name")
			if sheet then
				eq(s:image(), w.image, where .. " image")
			end
			eq(Class.simpleName(s.plantClass), w.plantClass, where .. " plantClass")
			eq(s.stackable, w.stackable, where .. " stackable")
			eq(s.unique, w.unique, where .. " unique")
			eq(s.bones, w.bones, where .. " bones")
			eq(s:isUpgradable(), w.upgradable, where .. " upgradable")
			eq(s:isIdentified(), w.identified, where .. " identified")
			eq(s:defaultAction(), w.defaultAction, where .. " defaultAction")
			eq(s:value(), w.value1, where .. " value")
			eq(s:energyVal(), w.energy1, where .. " energy")
			s:quantity(3)
			eq(s:value(), w.value3, where .. " value x3")
			eq(s:energyVal(), w.energy3, where .. " energy x3")
			eq(s:title(), w.title3, where .. " title x3")
			eq(s:desc(), w.desc, where .. " desc")
			eq(s:info(), w.info, where .. " info")
		end
		for _, w in ofKind("plantinfo") do
			local p = Class.make(J[w.plant])
			local where = "plant " .. w.plant
			eq(p.image, w.image, where .. " image")
			local seedClass = if p.seedClass == nil then "null" else (string.gsub(Class.name(p.seedClass), "^.*%.", ""))
			eq(seedClass, w.seedClass, where .. " seedClass")
			eq(p:name(), w.name, where .. " name")
			eq(p:desc(), w.desc, where .. " desc")
		end
		local h = Class.make(J.Plant.Seed.PlaceHolder)
		local w = ofKind("placeholder")[1]
		eq(h:info(), w.info, "placeholder info")
		eq(h:isSimilar(seedOf("Sungrass")), w.similar, "placeholder similar")
		eq(h:isSimilar(Class.make(J.Plant.Seed.PlaceHolder)), w.similarSelf, "placeholder similar self")
		if sheet then
			eq(h:image(), w.image, "placeholder image")
		end
	end)
	Dungeon.hero = saved
	if not ok then
		error(err, 0)
	end
end

tests["blobs: texts, landmarks, priorities as the original"] = function()
	for _, w in ofKind("blobinfo") do
		local b = Class.make(J[w.class])
		local tileDesc = b:tileDesc()
		eq(if tileDesc == nil then "null" else tileDesc, w.tileDesc, w.class .. " tileDesc")
		local landmark = b:landmark()
		eq(if landmark == nil then "null" else landmark:name(), w.landmark, w.class .. " landmark")
		eq(b:actPriority(), w.priority, w.class .. " priority")
		eq(b.alwaysVisible, w.alwaysVisible, w.class .. " alwaysVisible")
	end
end

-- ---------------- the plant buffs ----------------

tests["Earthroot.Armor, Sungrass.Health and Swiftthistle.TimeBubble as the original"] = function()
	local savedDepth = Dungeon.depth
	for _, w in ofKind("armor") do
		Random.pushGenerator(400 + w.depth)
		Dungeon.depth = w.depth
		local ok, err = pcall(function()
			room({})
			local ch = Class.make(TestChar, "C0")
			ch.pos = c(4, 4)
			Actor.add(ch)
			local Armor = J.Earthroot.Armor
			local a = Buff.affect(ch, Armor)
			a:level(ch.HT)
			a:level(5)
			local seq = {}
			for _, dmg in { 1, 3, 7, 2, 9, 4, 6 } do
				local left = a:absorb(dmg)
				table.insert(seq, string.format("%d>%d:%d:%s", dmg, left, a._level, tostring(ch:buff(Armor) ~= nil)))
			end
			local where = "depth " .. w.depth
			eq(seq, w.seq, where .. " absorb")
			local b = Buff.affect(ch, Armor)
			b:level(10)
			eq(b:desc(), w.desc, where .. " armor desc")
			eq(Jm.fstr(b:iconFadePercent()), w.fade, where .. " armor fade")
			eq(b:iconTextDisplay(), w.text, where .. " armor text")
			ch.pos = c(5, 4)
			eq(b:absorb(4), w.moved, where .. " moved")
			eq(ch:buff(Armor) ~= nil, w.movedAttached, where .. " moved attached")

			local Health = J.Sungrass.Health
			local h = Buff.affect(ch, Health)
			h:boost(ch.HT + w.depth)
			local hs = {}
			for _ = 1, 30 do
				if ch:buff(Health) == nil then
					break
				end
				h:act()
				table.insert(hs, Jm.fstr(h.partialHeal) .. ":" .. h.level .. ":" .. Jm.fstr(h:cooldown()))
			end
			eq(hs, w.health, where .. " health")
			local h2 = Buff.affect(ch, Health)
			h2:boost(7)
			eq(h2:desc(), w.healthDesc, where .. " health desc")
			eq(Jm.fstr(h2:iconFadePercent()), w.healthFade, where .. " health fade")

			local TimeBubble = J.Swiftthistle.TimeBubble
			local t = Buff.affect(ch, TimeBubble)
			t:reset(w.depth)
			local ts = {}
			for _, step in { 0.5, 1, 1.25, 2, 3 } do
				t:processTime(step)
				table.insert(
					ts,
					table.concat({
						Jm.fstr(t.left),
						t:iconTextDisplay(),
						Jm.fstr(t:iconFadePercent()),
						tostring(ch:buff(TimeBubble) ~= nil),
						t:desc(),
					}, ":")
				)
			end
			eq(ts, w.bubble, where .. " bubble")
			eq(Random.Int(), w.next, where .. " next")
		end)
		Random.popGenerator()
		if not ok then
			Dungeon.depth = savedDepth
			error(err, 0)
		end
	end
	Dungeon.depth = savedDepth
end

-- ---------------- the level fixtures ----------------

tests["the blob and plant bundles of the level fixtures round-trip as the original wrote them"] = function()
	local Bundle = J.Bundle
	local checked = 0
	local function walk(node: any)
		if type(node) ~= "table" then
			return
		end
		for k, v in node do
			if (k == "blobs" or k == "plants") and type(v) == "table" then
				for _, entry in v do
					local cl = type(entry) == "table" and entry.bundle and Class.byName(entry.bundle.__className)
					local ours = type(entry) == "table"
						and type(entry.class) == "string"
						and (string.find(entry.class, "^actors%.blobs%.") or string.find(entry.class, "^plants%."))
					if ours and cl then
						local data = entry.bundle
						-- Blob.storeInBundle measures the level it is on
						local length = data.length or 1
						Dungeon.level = {
							length = function()
								return length
							end,
						}
						if data.prize ~= nil and Class.byName(data.prize.__className) == nil then
							-- a prize of a class not ported yet cannot be restored: compare the rest
							data = table.clone(data)
							data.prize = nil
						end
						local back = Bundle.read(serde.encode("json", { x = data })):get("x")
						local out = Class.make(Bundle)
						out:put("x", back)
						local got = serde.decode("json", out:toString()).x
						eq(got, data, "fixture bundle " .. entry.class)
						checked += 1
					end
				end
			else
				walk(v)
			end
		end
	end
	for _, file in fs.readDir("tests/fixtures/levels") do
		if string.match(file, "^seed%-.*%.json$") then
			walk(serde.decode("json", fs.readFile("tests/fixtures/levels/" .. file)))
		end
	end
	check(checked > 0, "no blob or plant bundles in the level fixtures")
end

tests.__cleanup = function()
	Dungeon.observe = savedObserve
	Dungeon.level = nil
	Dungeon.hero = nil
	for key, before in installed do
		rawset(J, key, before)
	end
	for _, cl in made do
		Class.forget(cl)
	end
	local _ = observed
end

return tests
